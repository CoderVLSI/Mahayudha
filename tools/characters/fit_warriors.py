"""Fit the Kurukshetra_Warriors bodies onto the game's 76-bone hero skeleton.

python3 tools/characters/fit_warriors.py --pack <unzipped pack> --donor <dir with the build_heroes.py GLBs> [--only karna]
Donor GLBs supply skeleton, animation clips and quiver: git show 1336ef4:godot/assets/models/<hero>.glb
"""
import argparse, io, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from glbio import Writer, acc, joints, load

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
HEROES = {"arjuna": "Arjuna", "karna": "Karna", "bhishmacharya": "Bhishmacharya", "dronacharya": "Dronacharya", "kripacharya": "Kripacharya", "ashwatthama": "Ashwadhama"}
DROP = ("cape", "limb_", "string")  # the new outfits have no cape; bows are separate props now
TURN = np.array([-1.0, 1.0, -1.0])  # +Z facing -> -Z facing
FINGERS = {"Thumb": ("Metacarpal", "Proximal", "Distal"), **{f: ("Proximal", "Intermediate", "Distal") for f in ("Index", "Middle", "Ring", "Little")}}


def unit(v): return v / np.linalg.norm(v)


def arc(a, b):
    """Smallest rotation taking direction a to b."""
    a, b = unit(a), unit(b); v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def axis_rot(ax, t):
    ax = unit(ax); K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); t = np.asarray(t)[..., None, None]
    return np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * (K @ K)


def frame(y, x): y = unit(y); x = unit(x - y * (x @ y)); return np.stack([x, y, np.cross(x, y)], 1)


def smooth(e0, e1, x): t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)


def vnormals(P, I):
    f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); n = np.zeros_like(P)
    for k in range(3): np.add.at(n, I[:, k], f)
    key = np.unique(P.round(5), axis=0, return_inverse=True)[1].ravel(); m = np.zeros((key.max() + 1, 3)); np.add.at(m, key, n); n = m[key]
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


class Fit:
    """Per-bone rigid/stretch maps from the pack's rest pose (already turned) to the game's rest pose."""
    def __init__(self, src, dst):
        self.S = S = {k: m[:3, 3] * TURN for k, m in src.items()}; self.D = D = {k: m[:3, 3] for k, m in dst.items()}; self.dst = dst; self.maps = {}
        for side, s in (("Left", "L"), ("Right", "R")):
            d = lambda n: D[f"{n}.{s}"]; q = lambda n: S[side + n]
            def stretch(R, a, b, a2, b2):  # rotate, then stretch along the limb only
                u = unit(b2 - a2); k = np.linalg.norm(b2 - a2) / np.linalg.norm(b - a); return (np.eye(3) + (k - 1) * np.outer(u, u)) @ R
            Ru = arc(q("LowerArm") - q("UpperArm"), d("forearm") - d("upperarm")); self.maps[side + "UpperArm"] = (stretch(Ru, q("UpperArm"), q("LowerArm"), d("upperarm"), d("forearm")), q("UpperArm"), d("upperarm"), Ru)
            fd = d("hand") - d("forearm"); Rf = arc(q("Hand") - q("LowerArm"), fd)
            Rh = frame(d("finger3_1") - d("hand"), d("finger2_1") - d("finger5_1")) @ frame(q("MiddleProximal") - q("Hand"), q("IndexProximal") - q("LittleProximal")).T
            # twist of the hand about the forearm, spread along the forearm
            x = Rf.T @ Rh; ax = unit(q("Hand") - q("LowerArm")); tw = 2 * np.arctan2(ax @ np.array([x[2, 1] - x[1, 2], x[0, 2] - x[2, 0], x[1, 0] - x[0, 1]]) / 2, (1 + np.trace(x)) / 2)
            tw = (tw + np.pi) % (2 * np.pi) - np.pi
            self.maps[side + "LowerArm"] = (stretch(Rf, q("LowerArm"), q("Hand"), d("forearm"), d("hand")), q("LowerArm"), d("forearm"), Rf, ax, tw, np.linalg.norm(q("Hand") - q("LowerArm")))
            self.maps[side + "Hand"] = (Rh, q("Hand"), d("hand"), Rh)
            for i, (f, seg) in enumerate(FINGERS.items()):
                for k, sg in enumerate(seg):
                    a = q(f + sg); a2 = d(f"finger{i+1}_{k+1}")
                    if k < 2: v = q(f + seg[k + 1]) - a; v2 = d(f"finger{i+1}_{k+2}") - a2
                    else: v = a - q(f + seg[1]); v2 = dst[f"finger{i+1}_3.{s}"][:3, 1]
                    R = arc(Rh @ v, v2) @ Rh; self.maps[side + f + sg] = (R, a, a2, R)
            h2 = d("thigh"); kn = d("shin"); an = d("foot").copy(); an[1] = q("Foot")[1]  # keep the boots' own sole height
            for n, a, b, a2, b2 in (("UpperLeg", q("UpperLeg"), q("LowerLeg"), h2, kn), ("LowerLeg", q("LowerLeg"), q("Foot"), kn, an)):
                R = arc(b - a, b2 - a2); self.maps[side + n] = (stretch(R, a, b, a2, b2), a, a2, R)
            for n in ("Foot", "Toes"): self.maps[side + n] = (np.eye(3), q("Foot"), an, np.eye(3))
        self.sh = abs(D["upperarm.L"][0] / S["LeftUpperArm"][0])

    def torso(self, p):
        """Height/depth remap: hip and shoulder joints land on the game's joints; the head keeps its proportions."""
        S, D = self.S, self.D; hy, sy, ny, ky = S["Hips"][1], S["LeftUpperArm"][1], S["Neck"][1], S["Head"][1]
        dh, ds = (D["thigh.L"][1] - hy) * .8, D["upperarm.L"][1] - sy; dk = ds + .35 * (D["head"][1] - ky - ds)
        ys = [0, hy - .12, hy, sy, ky, 3]; o = p.copy(); o[:, 1] += np.interp(p[:, 1], ys, [dh, dh, dh, ds, dk, dk])
        o[:, 2] += np.interp(p[:, 1], ys, [D["thigh.L"][2] * .5] * 3 + [D["upperarm.L"][2], D["head"][2] * .75, D["head"][2] * .75]); return o

    def bone(self, name, p):
        """-> positions, rotations (N,3,3)"""
        I = np.broadcast_to(np.eye(3), (len(p), 3, 3))
        if name.endswith("Shoulder"):
            o = self.torso(p); c = np.sign(self.D["upperarm.L" if name[0] == "L" else "upperarm.R"][0]); k = smooth(.06, abs(self.S["LeftUpperArm"][0]), p[:, 0] * c); o[:, 0] *= 1 + (self.sh - 1) * k; return o, I
        if name not in self.maps: return self.torso(p), I
        m = self.maps[name]; v = p - m[1]
        if len(m) > 4:
            T = axis_rot(m[4], m[5] * smooth(.1, 1.0, v @ m[4] / m[6])); v = np.einsum("nij,nj->ni", T, v); R = m[3] @ T
        else: R = np.broadcast_to(m[3], (len(p), 3, 3))
        return v @ m[0].T + m[2], R


def nose(P, I, N, log):
    """Rebuild the needle-like nose as a soft ridge. Works in the pack's own space (+Z forward)."""
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; y0, y1 = y.min(), y.max(); ys = np.arange(y0, y1, .003)
    def prof(lo, hi):
        r = np.array([z[(np.abs(y - t) < .008) & (x >= lo) & (x < hi) & (z > 0)].max(initial=-9) for t in ys]); ok = r > -5; return np.interp(ys, ys[ok], r[ok])
    ridge, cheek = prof(0, .006), prof(.030, .042); cheek = np.convolve(np.pad(cheek, 4, "edge"), np.ones(9) / 9, "valid"); mid = (ys > MID[0]) & (ys < MID[1]); pr = np.where(mid, ridge - cheek, -1)
    ti = int(np.argmax(pr)); ty = ys[ti]; top = ty + .052; want = .0235; log.append(f"nose tip y {ty:.3f} stuck out {pr[ti]*1000:.0f} mm")
    c = np.interp(y, ys, cheek); up = np.clip((y - ty) / (top - ty), 0, 1); h = np.where(y >= ty, want + (.006 - want) * up ** .85, want * np.clip(1 - (ty - y) / .014, 0, 1) ** .6); wd = .0125 - .005 * up
    tgt = c + h * np.exp(-(x / wd) ** 2 * .8); m = smooth(.030, .020, x) * smooth(ty - .018, ty - .010, y) * smooth(top + .012, top - .004, y) * (z > c - .02)
    Q = P.copy(); Q[:, 2] = z + (tgt - z) * m; n = vnormals(Q, I); k = np.clip(m * 3, 0, 1)[:, None]; n = N * (1 - k) + n * k
    return Q, n / np.linalg.norm(n, axis=1, keepdims=True)


MID = (0, 0)


def quiver(j, B, names):
    """Connected pieces of the donor's quiver: rigid on spine3, behind the back."""
    out = []
    for p in j["meshes"][0]["primitives"]:
        m = j["materials"][p["material"]]["name"].split(".")[0]
        if m not in ("leather", "gold_border", "gold_plain", "gold_filigree", "wood", "feather"): continue
        a = p["attributes"]; P, N, U, J, W = (acc(j, B, a[k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")); I = acc(j, B, p["indices"]).reshape(-1, 3).astype(int)
        e = np.vstack([I[:, :2], I[:, 1:], cKDTree(P).query_pairs(1e-5, output_type="ndarray")]); n, l = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(P),) * 2), False)
        rigid = (W * (J == names.index("spine3"))).sum(1) > .97; keep = np.zeros(len(P), bool)
        for c in range(n):
            k = l == c
            if rigid[k].all() and P[k, 2].mean() > .15 and P[k, 2].min() > .12: keep |= k
        if keep.any(): r = np.cumsum(keep) - 1; out.append((m, P[keep], N[keep], U[keep], r[I[keep[I].all(1)]]))
    return out


def strap(T, bind):
    """Belt loop from the right shoulder to the left hip, laid over the torso."""
    top, bot = bind["upperarm.R"][:3, 3] * [.62, 1, 0] + [0, .055, 0], np.array([-.15, bind["spine1"][1, 3] + .10, 0]); c = (top + bot) / 2; u = unit(top - bot); f = np.array([0, 0, 1.0]); n = np.cross(u, f); v = T - c; v = v[np.abs(v @ n) < .035]
    th = np.linspace(0, 2 * np.pi, 73)[:-1]; a = np.arctan2(v @ f, v @ u); r = np.hypot(v @ f, v @ u); R = np.array([(lambda q: q.max() if len(q) else 0)(r[np.abs((a - t + np.pi) % (2 * np.pi) - np.pi) < .09]) for t in th])
    ok = R > 0; R = np.interp(th, th[ok], R[ok], period=2 * np.pi); k = np.hanning(7)[1:-1]; k /= k.sum(); R = np.maximum(R, np.convolve(np.pad(R, 2, "wrap"), k, "valid")) + .005
    d = np.cos(th)[:, None] * u + np.sin(th)[:, None] * f; ring = c + d * R[:, None]; w = .019; P = np.stack([ring - n * w - d * .004, ring - n * w * .8, ring + n * w * .8, ring + n * w - d * .004], 1); m = len(th); P = np.concatenate([P, P[:1]]); L = np.linspace(0, 9, m + 1); U = np.stack(np.broadcast_arrays(L[:, None], np.array([0, .1, .4, .5])), 2)
    I = [q for i in range(m) for j in range(3) for q in ((i * 4 + j, i * 4 + j + 1, i * 4 + 4 + j), (i * 4 + j + 1, i * 4 + 5 + j, i * 4 + 4 + j))]; I = np.array(I); P = P.reshape(-1, 3); N = vnormals(P, I)
    if (N * np.repeat(np.concatenate([d, d[:1]]), 4, 0)).sum() < 0: I = I[:, ::-1]; N = -N
    return P, N, U.reshape(-1, 2), I, cKDTree(T).query(P)[1]


def scalp(hero, P, U, I):
    """Hair inside the crown was painted with stretched crown gold: point it at the side locks instead."""
    if hero not in SCALP: return U
    e = np.vstack([I[:, :2], I[:, 1:], cKDTree(P).query_pairs(1e-5, output_type="ndarray")]); _, l = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(P),) * 2), False); n = np.bincount(l); head = l == n.argmax()
    crown = next(c for c in np.argsort(-n) if c != n.argmax() and P[l == c, 1].min() > P[head, 1].mean()); k = head & (P[:, 1] > P[l == crown, 1].min() + .024); u0, v0, du, dv = SCALP[hero]; U = U.copy()
    U[k, 0] = u0 + du * np.clip((P[k, 2] + .01) / .13, 0, 1); U[k, 1] = v0 + dv * np.clip(np.abs(P[k, 0]) / .09, 0, 1); return U


SCALP = {"arjuna": (.205, .50, .07, .26), "karna": (.185, .47, .07, .28)}  # u, v, width, height of clean hair in the face texture


def textures(hero, j, B, out):
    def img(i): v = j["bufferViews"][j["images"][j["textures"][i]["source"]]["bufferView"]]; o = v.get("byteOffset", 0); return Image.open(io.BytesIO(B[o:o + v["byteLength"]])).convert("RGB")
    for m in j["materials"]:
        k = m["name"].split("|")[1].strip(); p = m["pbrMetallicRoughness"]
        if k == "body":
            b = img(p["baseColorTexture"]["index"])
            if hero == "ashwatthama": b = recolour(b)
            b.save(f"{out}/{hero}_body.jpg", quality=93); img(m["normalTexture"]["index"]).save(f"{out}/{hero}_body_n.png"); img(p["metallicRoughnessTexture"]["index"]).save(f"{out}/{hero}_body_orm.png")
        elif k == "face": img(p["baseColorTexture"]["index"]).resize((1024, 1024), Image.LANCZOS).save(f"{out}/{hero}_face.jpg", quality=93)


def recolour(im):
    """Purple dhoti -> the dark oxblood of the owner's Ashwatthama painting."""
    h, s, v = (np.asarray(c, np.float32) for c in im.convert("HSV").split()); d = np.abs((h - 205 + 128) % 256 - 128); k = smooth(42, 26, d) * smooth(38, 70, s)
    a = np.asarray(im, np.float32); L = a.max(2, keepdims=True); red = L * np.array([.92, .17, .13]); return Image.fromarray(np.clip(a + (red - a) * k[..., None], 0, 255).astype(np.uint8))


def build(hero, pack, donor, out, tex):
    global MID
    log = []; sj, sB = load(f"{pack}/GLB/{HEROES[hero]}.glb"); dj, dB = load(f"{donor}/{hero}.glb"); src, dst = joints(sj, sB), joints(dj, dB); fit = Fit(src, dst); ky = src["Head"][1, 3]; MID = (ky + .035, ky + .16)
    dn = [dj["nodes"][n]["name"] for n in dj["skins"][0]["joints"]]; bones = [n for n in dn if not n.startswith(DROP)]; bi = {n: i for i, n in enumerate(bones)}; sn = [sj["nodes"][n]["name"] for n in sj["skins"][0]["joints"]]
    w = Writer(); g = w.j; bind = {n: dst[n].copy() for n in bones}
    for i in range(3): bind[f"kacha_{i}"] = np.diag([-1.0, 1, -1, 1]) @ bind[f"kacha_{i}"]  # rear sash: swing the chain round to the back
    # --- nodes: same tree minus dropped bones
    keep = [i for i, n in enumerate(dj["nodes"]) if not n["name"].startswith(DROP)]; rm = {o: i for i, o in enumerate(keep)}; g["nodes"] = []
    for o in keep:
        n = {k: v for k, v in dj["nodes"][o].items() if k != "children"}; ch = [rm[c] for c in dj["nodes"][o].get("children", []) if c in rm]
        if ch: n["children"] = ch
        if n["name"] == "kacha_0":
            for k in ("translation", "rotation", "scale"): n.pop(k, None)
            n["matrix"] = (np.linalg.inv(bind["hips"]) @ bind["kacha_0"]).T.ravel().tolist()
        g["nodes"].append(n)
    g["scene"] = 0; g["scenes"] = [{"name": "Scene", "nodes": [rm[n] for n in dj["scenes"][0]["nodes"]]}]
    byname = {n["name"]: i for i, n in enumerate(g["nodes"])}; g["skins"] = [{"joints": [byname[b] for b in bones], "inverseBindMatrices": w.add(np.stack([np.linalg.inv(bind[b]).T for b in bones]).astype(np.float32).reshape(-1, 16), "MAT4")}]
    # --- animation: copied, without dropped bones and runtime-simulated cloth
    g["animations"] = []; cp = {}
    def copy(i):
        if i not in cp: a = dj["accessors"][i]; cp[i] = w.add(acc(dj, dB, i), a["type"], None, "min" in a)
        return cp[i]
    for a in dj["animations"]:
        b = {"name": a["name"], "channels": [], "samplers": []}
        for c in a["channels"]:
            nm = dj["nodes"][c["target"]["node"]]["name"]; s = a["samplers"][c["sampler"]]
            if nm.startswith(DROP + ("kacha", "sash", "bow")) or c["target"]["path"] == "scale": continue
            b["channels"].append({"sampler": len(b["samplers"]), "target": {"node": rm[c["target"]["node"]], "path": c["target"]["path"]}}); b["samplers"].append({**s, "input": copy(s["input"]), "output": copy(s["output"])})
        g["animations"].append(b)
    # --- body
    g["materials"] = []; prims = []; ly = [bind[n][1, 3] for n in ("spine1", "spine2", "spine3")]; tb = [bi[n] for n in ("hips", "spine1", "spine2", "spine3")]; tris = 0
    seam = []
    for p in sj["meshes"][0]["primitives"]:
        if sj["materials"][p["material"]]["name"].split("|")[1].strip() in ("body", "face"): seam.append([acc(sj, sB, p["attributes"][k]).astype(float) for k in ("POSITION", "NORMAL")])
    SP, SN = (np.vstack(x) for x in zip(*seam)); ST = cKDTree(SP)
    for p in sj["meshes"][0]["primitives"]:
        m = sj["materials"][p["material"]]; key = m["name"].split("|")[1].strip(); a = p["attributes"]; P, N, U, J, W = (acc(sj, sB, a[k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0")); I = acc(sj, sB, p["indices"]).reshape(-1, 3).astype(int); P, N, W = P.astype(float), N.astype(float), W.astype(float) / W.sum(1, keepdims=True)
        if key in ("body", "face"):  # one smooth surface across the cut between the face and body meshes
            for i in np.nonzero((np.abs(P[:, 2]) < .075) & (P[:, 1] > ky - .08))[0]:
                q = SN[ST.query_ball_point(P[i], 2e-4)]; q = q[q @ N[i] > .2].sum(0); N[i] = q / np.linalg.norm(q) if q @ q > 0 else N[i]
        if key == "face": P, N = nose(P, I, N, log); U = scalp(hero, P, U, I)
        P, N = P * TURN, N * TURN; D = np.zeros((len(P), len(sn))); np.add.at(D, (np.arange(len(P))[:, None], J), W); Q = np.zeros_like(P); M = np.zeros_like(N); X = np.zeros((len(P), len(bones)))
        for b in np.nonzero(D.max(0) > 0)[0]:
            r = np.nonzero(D[:, b] > 0)[0]; k = D[r, b]; o, R = fit.bone(sn[b], P[r]); Q[r] += k[:, None] * o; M[r] += k[:, None] * np.einsum("nij,nj->ni", R, N[r])
        for b in np.nonzero(D.max(0) > 0)[0]:
            k = D[:, b]; n = sn[b]; s = {"L": ".L", "R": ".R"}.get(n[0]) if n.startswith(("Left", "Right")) else None
            if n in ("Root", "Hips", "Spine", "Chest", "UpperChest"):
                t = [smooth(y - .055, y + .055, Q[:, 1]) for y in ly]; t = [1 - t[0], t[0] * (1 - t[1]), t[1] * (1 - t[2]), t[2]]
                for i, q in zip(tb, t): X[:, i] += k * q
            elif n.startswith("Sash"):
                ch = "sash" if n.endswith("Front") else "kacha"; y = [bind[f"{ch}_{i}"][1, 3] for i in range(3)]; t = [smooth(y[i] + .04, y[i] - .04, Q[:, 1]) for i in (1, 2)]
                for i, q in enumerate((1 - t[0], t[0] * (1 - t[1]), t[0] * t[1])): X[:, bi[f"{ch}_{i}"]] += k * q
            elif s is None: X[:, bi[n.lower()]] += k
            else:
                n = n[4:] if s == ".L" else n[5:]
                if n == "LowerArm":
                    v = bind["hand" + s][:3, 3] - bind["forearm" + s][:3, 3]; t = smooth(.25, .75, (Q - bind["forearm" + s][:3, 3]) @ v / (v @ v)); X[:, bi["forearm" + s]] += k * (1 - t); X[:, bi["forearm_twist" + s]] += k * t
                else:
                    t = {"Shoulder": "clavicle", "UpperArm": "upperarm", "Hand": "hand", "UpperLeg": "thigh", "LowerLeg": "shin", "Foot": "foot", "Toes": "toe"}.get(n)
                    if t is None: f = next(f for f in FINGERS if n.startswith(f)); t = f"finger{list(FINGERS).index(f)+1}_{FINGERS[f].index(n[len(f):])+1}"
                    X[:, bi[t + s]] += k
        J4 = np.argsort(-X, 1)[:, :4]; W4 = np.take_along_axis(X, J4, 1); W4 /= W4.sum(1, keepdims=True)
        r = m["pbrMetallicRoughness"]; g["materials"].append({"name": "w_" + key, "doubleSided": True, "pbrMetallicRoughness": {k: r[k] for k in ("baseColorFactor", "metallicFactor", "roughnessFactor") if k in r}})
        M /= np.linalg.norm(M, axis=1, keepdims=True); prims.append(w.prim(Q, M, I, len(g["materials"]) - 1, U, J4, W4)); tris += len(I)
        if key == "body": log.append("feet %.3f top %.3f" % (Q[:, 1].min(), Q[:, 1].max())); k = X[:, tb].sum(1) > .85; TORSO, TJ, TW = Q[k], J4[k], W4[k]
    # --- quiver (one shared design) seated against the back, plus its chest strap
    qj, qB = load(f"{donor}/ashwatthama.glb"); q0 = joints(qj, qB)["spine3"]; qn = [qj["nodes"][n]["name"] for n in qj["skins"][0]["joints"]]; mv = bind["spine3"][:3, 3] - q0[:3, 3]; qs = [(m, P + mv, N, U, I) for m, P, N, U, I in quiver(qj, qB, qn)]
    lv = next(q[1] for q in qs if q[0] == "leather"); d, near = cKDTree(TORSO[:, :2]).query(lv[:, :2], k=24, distance_upper_bound=.03); zz = np.append(np.where(TORSO[:, 2] > 0, TORSO[:, 2], -9), -9)[near].max(1); ok = zz > -5; dz = -(lv[ok, 2] - zz[ok]).min() - .012; log.append(f"quiver moved {dz*1000:.0f} mm")
    J = lambda n: np.tile([bi["spine3"], 0, 0, 0], (n, 1)); W1 = lambda n: np.tile([1.0, 0, 0, 0], (n, 1))
    for m, P, N, U, I in qs: g["materials"].append({"name": m}); prims.append(w.prim(P + [0, 0, dz], N, I, len(g["materials"]) - 1, U, J(len(P)), W1(len(P)))); tris += len(I)
    P, N, U, I, near = strap(TORSO, bind); g["materials"].append({"name": "leather"}); prims.append(w.prim(P, N, I, len(g["materials"]) - 1, U, TJ[near], TW[near])); tris += len(I)
    g["meshes"] = [{"name": hero, "primitives": prims}]; w.save(f"{out}/{hero}.glb"); textures(hero, sj, sB, tex)
    print(hero, tris, "tris", len(bones), "bones", os.path.getsize(f"{out}/{hero}.glb") // 1024, "KB;", "; ".join(log))


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("--pack", required=True); a.add_argument("--donor", required=True); a.add_argument("--only"); a.add_argument("--out", default=f"{ROOT}/godot/assets/models"); a.add_argument("--tex", default=f"{ROOT}/godot/assets/textures/heroes"); a = a.parse_args()
    for h in HEROES:
        if not a.only or h in a.only.split(","): build(h, a.pack, a.donor, a.out, a.tex)
