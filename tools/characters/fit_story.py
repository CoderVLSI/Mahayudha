"""Fit the owner's story people (those in PEOPLE) onto the game's hero skeleton.

python3 tools/characters/fit_story.py --pack <folder with the original GLBs> [--only krishna]
then, for all but Abhimanyu:  blender -b --factory-startup -P tools/characters/story_clips.py -- godot/assets/models/krishna.glb ...
Needs numpy, scipy, trimesh, embreex, meshoptimizer.

The originals are 220,000 to 360,000 triangles, painted by vertex colour, on MakeHuman bones, facing -Z like the game.
Here they lose what nobody can see, are thinned for phones and become two surfaces: w_face (skin) and w_body (all else).
Both keep their paint in COLOR_0 (sRGB) and metallic, roughness in UV; HeroMaterials.PAINTED reads that.
Skeleton, clips and quiver come from the game's own arjuna.glb.
"""
import argparse, copy, ctypes, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import meshoptimizer as mo
import trimesh
from fit_warriors import arc, smooth, strap
from glbio import Writer, acc, joints, load

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); MODELS = f"{ROOT}/godot/assets/models"
PEOPLE = {"krishna": {}, "abhimanyu": {"quiver": True}, "yudhishthira": {"beard": .93}, "nakula": {}, "sahadeva": {"beard": .42}, "iravan": {}, "uttara": {}, "yuyutsu": {"beard": .80}, "chekitana": {}, "dhritarashtra": {}, "sanjaya": {},
          **{k: {} for k in ("dhrishtadyumna", "dushasana", "jayadratha", "shalya", "bhima", "ghatotkacha", "satyaki", "shikhandi", "duryodhana", "shakuni", "vikarna", "bhagadatta", "drupada", "virata", "kritavarma",
                             "bhurishravas", "bahlika", "susharma", "alambusha", "prativindhya", "sutasoma", "shrutakarma", "shatanika", "shrutasena")}}
SKIN = ("skin", "Kshatriya", "Complexion")
CLOAK = ("Cape", "Uttariya", "Ocean mantle", "Angavastram", "Split mantle", "Kuru mantle", "Mantle")  # hang from the shoulders; below the waist they swing with the rear sash
LIPS = {"krishna": (.30, .085, .13), "abhimanyu": (.36, .105, .068), "yudhishthira": (.27, .075, .055), "nakula": (.37, .10, .068), "sahadeva": (.30, .085, .058), "iravan": (.36, .105, .070), "uttara": (.36, .105, .068), "yuyutsu": (.26, .075, .052), "chekitana": (.29, .082, .056), "dhritarashtra": (.23, .085, .075), "sanjaya": (.27, .085, .060)}  # linear RGB
TARGET = {"Body": 34000, "Gaze": 3600}  # triangles; anything else keeps SHARE of itself
SHARE = .30
ARMOUR = ("Cuirass", "Dharma", "Dhoti", "Pitambara", "Silk", "Ivory dhoti", "Pauldrons", "Kamarband", "Belt", "Rajata", "Sun guards", "Cape", "Kavacha", "Shoulder plates", "Ocean mantle", "Royal tunic", "Bell sleeve", "Ochre tunic", "Tunic sleeves", "Oxblood dhoti", "Scale armor", "Sindh scale", "Royal guard", "Pleated silk", "Greaves", "Sindhu boots", "Madra", "Winged pauldron", "Skandha", "Vambraces", "Sapphire armor", "Golden waist", "Sun belt", "Mantle", "Uttariya")  # skin right under these goes


PLATES = ("Shoulder plates", "Pauldrons", "Skandha", "Winged pauldron")
NOT_WORN = ("Vrikodara",)  # Bhima's mace is a model of its own: mace_standins.py


def bone_map():
    m = {"root": "torso", "head": "head", "jaw": "head", "eye.L": "head", "eye.R": "head", **{f"neck0{i}": "neck" for i in (1, 2, 3)}, **{f"spine0{i}": "torso" for i in range(1, 6)}}
    for s in "LR":
        m.update({f"pelvis.{s}": "torso", f"clavicle.{s}": f"clavicle.{s}", f"shoulder01.{s}": f"clavicle.{s}", f"upperarm01.{s}": f"upperarm.{s}", f"upperarm02.{s}": f"upperarm.{s}", f"lowerarm01.{s}": f"forearm.{s}", f"lowerarm02.{s}": f"forearm_twist.{s}", f"wrist.{s}": f"hand.{s}",
                  f"upperleg01.{s}": f"thigh.{s}", f"upperleg02.{s}": f"thigh.{s}", f"lowerleg01.{s}": f"shin.{s}", f"lowerleg02.{s}": f"shin.{s}", f"foot.{s}": f"foot.{s}"})
        m.update({f"metacarpal{i}.{s}": f"hand.{s}" for i in range(1, 5)}); m.update({f"finger{f}-{k}.{s}": f"finger{f}_{k}.{s}" for f in range(1, 6) for k in (1, 2, 3)})
    return m


def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)


WIDTH = {}  # who: what turns the person's breadth and depth into the shared body's


def repaint(who, P, N, C):
    """The originals have the lip colour a centimetre too high and hard-edged beards. Positions are metres on the shared face."""
    P = P * WIDTH[who]; x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; front = (z < -.02) & (y > 1.57) & (y < 1.80); C = C.copy()
    ref = front & (x < .022) & (y > 1.742) & (y < 1.758); skin = np.median(C[ref], 0); m = (smooth(.052, .040, x) * smooth(1.618, 1.630, y) * smooth(1.690, 1.680, y) * front)[:, None]
    beard = PEOPLE[who].get("beard", 0)
    if beard: m = np.maximum(m, (smooth(1.56, 1.585, y) * smooth(1.725, 1.70, y) * (y > 1.55) * (z < .03))[:, None])
    C = C * (1 - m) + skin * [.97, .92, .92] * m
    if beard:
        line = np.interp(x, [0, .018, .030, .045, .058, .070, .080], [1.6335, 1.6345, 1.646, 1.658, 1.676, 1.705, 1.725]); goatee = np.interp(x, [0, .006, .012], [1, .8, 0]) * smooth(1.641, 1.636, y) * smooth(1.572, 1.604, y)
        b = smooth(line + .006, line - .005, y) * smooth(1.572, 1.604, y - .25 * np.clip(-z - .06, 0, 1) * 0) * (z < .035); b = np.maximum(b, goatee) * beard
        lip = smooth(1.664, 1.661, y) * smooth(.030, .026, x) * smooth(1.6385, 1.6405, y) * (z < -.05); b = b * (1 - lip); C = C * (1 - b[:, None]) + np.array(PEOPLE[who].get("hair", [.022, .013, .010])) * b[:, None]
    w = .0245; up = 1.6487 + .0102 * np.sqrt(np.clip(1 - (x / w) ** 2, 0, 1)) - .0016 * np.exp(-(x / .004) ** 2); lo = 1.6487 - .0098 * np.sqrt(np.clip(1 - (x / (w * .92)) ** 2, 0, 1))
    k = smooth(up + .0016, up - .0010, y) * smooth(lo - .0018, lo + .0012, y) * smooth(w + .001, w - .003, x) * front; tint = np.array(LIPS.get(who, skin * [.88, .50, .46])) * (1 - .12 * smooth(1.6487, 1.652, y))[:, None]; k = (k * .85)[:, None]
    return C * (1 - k) + tint * k


def gather(j, B, who=""):
    """One entry per object: position, normal, linear colour, (metallic, roughness), joints, weights, triangles, is skin."""
    out = []
    for n in j["nodes"]:
        if "mesh" not in n or n["name"].startswith(NOT_WORN): continue
        parts = []; base = 0
        for p in j["meshes"][n["mesh"]]["primitives"]:
            m = j["materials"][p["material"]]; r = m["pbrMetallicRoughness"]; a = p["attributes"]; P, N = (acc(j, B, a[k]).astype(float) for k in ("POSITION", "NORMAL")); C = np.ones((len(P), 3))
            if "COLOR_0" in a: c = acc(j, B, a["COLOR_0"]); C = c[:, :3].astype(float) / (1 if c.dtype.kind == "f" else np.iinfo(c.dtype).max)
            C = C * np.array(r.get("baseColorFactor", [1, 1, 1, 1]))[:3]; W = acc(j, B, a["WEIGHTS_0"]); W = W.astype(float); W /= W.sum(1, keepdims=True); I = acc(j, B, p["indices"]).reshape(-1, 3).astype(int)
            parts.append((P, N, C, np.tile([r.get("metallicFactor", 1.0), r.get("roughnessFactor", 1.0)], (len(P), 1)), acc(j, B, a["JOINTS_0"]).astype(int), W, I + base, np.full(len(P), any(s in m["name"] for s in SKIN)))); base += len(P)
        out.append([n["name"]] + [np.concatenate(x) for x in zip(*parts)])
    return out


def seen(objs, rays=72):
    """Triangles from which some ray gets away, on either side."""
    V = np.concatenate([o[1] for o in objs]); off = np.cumsum([0] + [len(o[1]) for o in objs]); T = np.concatenate([o[7] + k for o, k in zip(objs, off)]); R = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(V, T, process=False), scale_to_box=False)
    c = V[T].mean(1); n = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12); i = np.arange(rays) + .5; ph = np.arccos(1 - 2 * i / rays); th = np.pi * (1 + 5 ** .5) * i; D = np.stack([np.cos(th) * np.sin(ph), np.cos(ph), np.sin(th) * np.sin(ph)], 1); vis = np.zeros(len(T), bool)
    for d in D:
        q = np.nonzero(~vis)[0]; s = np.sign(n[q] @ d); s[s == 0] = 1; hit = R.intersects_any(c[q] + n[q] * s[:, None] * 2e-4, np.tile(d, (len(q), 1))); vis[q[~hit]] = True
    # one ring more, so that nothing opens when the body bends
    key = np.unique(V.round(5), axis=0, return_inverse=True)[1].ravel(); k = np.zeros(key.max() + 1, bool)
    for _ in range(2): k[key[T[vis]].ravel()] = True; vis = k[key[T]].any(1)
    return np.split(vis, np.cumsum([len(o[7]) for o in objs])[:-1])


def covered(objs, o, names, able, rim=4, stay=False, sink=0.0):
    """What lies close under (or pokes through) the layers `names` sinks 8 mm below them; returns the triangles worth keeping."""
    over = [q for q in objs if q[0].startswith(names)]; P, N, I = o[1], o[2], o[7]
    if not over: return np.ones(len(I), bool)
    off = np.cumsum([0] + [len(q[1]) for q in over]); R = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(np.concatenate([q[1] for q in over]), np.concatenate([q[7] + k for q, k in zip(over, off)]), process=False), scale_to_box=False)
    q = np.nonzero(able)[0]; start = P[q] - N[q] * .045; hit, ray, _ = R.intersects_location(start, N[q], multiple_hits=False); d = np.full(len(q), 9.0); d[ray] = np.linalg.norm(hit - start[ray], axis=1) - .045; cov = np.zeros(len(P), bool); cov[q[d < .065]] = True; deep = np.zeros(len(P)); deep[q] = np.where(d < .065, np.clip(.010 - d, .004, .034) + sink, 0)
    key = np.unique(P.round(5), axis=0, return_inverse=True)[1].ravel(); n = key.max() + 1; k = np.zeros(n, bool); k[key[cov]] = True; cov = k[key]; T = key[I]; gone = (cov & ~(np.zeros(len(P), bool) | stay))[I].all(1); z = np.zeros(n); np.maximum.at(z, key, deep); m = np.zeros((n, 3)); np.add.at(m, key, N); m /= np.maximum(np.linalg.norm(m, axis=1, keepdims=True), 1e-9)
    e = np.vstack([T[:, :2], T[:, 1:], T[:, [2, 0]]]); e = np.vstack([e, e[:, ::-1]]); cnt = np.maximum(np.bincount(e[:, 0], minlength=n), 1); z0 = z.copy()
    for _ in range(30): z = np.maximum(z0, np.bincount(e[:, 0], z[e[:, 1]], n) / cnt)  # a slope, not a step, where the layer ends
    for _ in range(rim): b = np.zeros(n, bool); b[T[~gone]] = True; gone &= ~b[T].any(1)
    o[1] = P - (m * z[:, None])[key]; return ~gone


def thin(o, I, want, weigh=(.35, .35, .35, .1, .1)):
    """meshopt_simplifyWithAttributes, called directly: the Python wrapper does not declare its argument types."""
    if len(I) <= want: return I
    lib = mo._loader.lib if hasattr(mo, "_loader") else sys.modules["meshoptimizer.simplifier"].lib; fn = lib.meshopt_simplifyWithAttributes; V, Z, F = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_float
    fn.argtypes = [V, V, Z, V, Z, Z, V, Z, V, Z, V, Z, F, ctypes.c_uint, V]; fn.restype = Z; idx = np.ascontiguousarray(I.ravel(), np.uint32); dst = np.zeros(len(idx), np.uint32); pos = np.ascontiguousarray(o[1], np.float32)
    at = np.ascontiguousarray(np.concatenate([srgb(o[3]), o[4], o[2] * .3], 1), np.float32); wt = np.array(list(weigh) + [.5] * 3, np.float32); lock = mo.SIMPLIFY_LOCK_BORDER if o[0] == "Body" else 0
    n = fn(dst.ctypes.data, idx.ctypes.data, len(idx), pos.ctypes.data, len(pos), 12, at.ctypes.data, at.shape[1] * 4, wt.ctypes.data, len(wt), None, int(want) * 3, .05, lock, None)
    return dst[:n].reshape(-1, 3).astype(int)


def fit(P, N, X, bones, S, D):
    """Skin the mesh once from the source's joints to the game's."""
    kids = {**{f"upperarm.{s}": f"forearm.{s}" for s in "LR"}, **{f"forearm.{s}": f"hand.{s}" for s in "LR"}, **{f"hand.{s}": f"finger3_1.{s}" for s in "LR"}, **{f"thigh.{s}": f"shin.{s}" for s in "LR"}, **{f"shin.{s}": f"foot.{s}" for s in "LR"}, **{f"finger{f}_{k}.{s}": f"finger{f}_{k+1}.{s}" for s in "LR" for f in range(1, 6) for k in (1, 2)}}
    Q = np.zeros_like(P); M = np.zeros_like(N); rot = {}
    for i, b in enumerate(bones):
        w = X[:, i]; r = np.nonzero(w > 0)[0]
        ref = {"toe": "foot", "forearm_twist": "forearm", "spine1": "hips", "spine2": "hips", "sash_0": "hips", "sash_1": "hips", "sash_2": "hips", "kacha_0": "hips", "kacha_1": "hips", "kacha_2": "hips"}.get(b.split(".")[0], None); a = b if ref is None else ref + (b[-2:] if b[-2] == "." else "")
        c = kids.get(a); R = arc(S[c] - S[a], D[c] - D[a]) if c else rot.get(a[:-3] + str(int(a[-3]) - 1) + a[-2:], np.eye(3)) if a.startswith("finger") else np.eye(3); rot[a] = R
        if len(r): Q[r] += w[r, None] * ((P[r] - S[a]) @ R.T + D[a]); M[r] += w[r, None] * (N[r] @ R.T)
    return Q, M / np.maximum(np.linalg.norm(M, axis=1, keepdims=True), 1e-9)


def build(who, pack, out):
    j, B = load(f"{pack}/{PEOPLE[who].get('from', who)}.glb"); src = joints(j, B); sn = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]; dj, dB = load(f"{MODELS}/arjuna.glb"); bind = joints(dj, dB); rest = {b: m[0, 3] for b, m in bind.items()}; bones = [dj["nodes"][n]["name"] for n in dj["skins"][0]["joints"]]; bi = {b: i for i, b in enumerate(bones)}
    # one body, stretched for each person: bring all to one height, keep the breadth, and give the skeleton the same shoulders and hips
    tall = 1.724 / src["eye.L"][1, 3]; wide = abs(src["upperarm01.L"][0, 3]) * tall / .198; WIDTH[who] = np.array([1 / wide, 1, .116 / abs(src["eye.L"][2, 3] * tall)])
    for m in src.values(): m[:3, 3] *= tall
    par = {dj["nodes"][c]["name"]: n["name"] for n in dj["nodes"] for c in n.get("children", [])}
    for b, m in bind.items():
        up = b
        while up in par and not up.startswith(("upperarm", "thigh")): up = par[up]
        if up.startswith(("upperarm", "thigh")): m[0, 3] += rest[up] * (wide - 1)
    print(who, "height x", round(1 / tall, 3), "breadth x", round(wide, 3)); D = {b: m[:3, 3] for b, m in bind.items()}; mp = bone_map(); S = {}
    for s in sn:
        t = mp.get(s, "torso"); S.setdefault(t, src[s][:3, 3])
    S["hips"] = (src["upperleg01.L"][:3, 3] + src["upperleg01.R"][:3, 3]) / 2; S["spine3"] = src["spine01"][:3, 3]; DD = {**D, "hips": (D["thigh.L"] + D["thigh.R"]) / 2}
    for k in ("upperarm", "forearm", "thigh", "shin"):
        for s in "LR": S[f"{k}.{s}"] = src[{"upperarm": "upperarm01", "forearm": "lowerarm01", "thigh": "upperleg01", "shin": "lowerleg01"}[k] + "." + s][:3, 3]
    for s in "LR": S[f"hand.{s}"] = src[f"wrist.{s}"][:3, 3]; S[f"clavicle.{s}"] = src[f"clavicle.{s}"][:3, 3]
    S["neck"] = src["neck01"][:3, 3]; S["head"] = src["head"][:3, 3]
    objs = gather(j, B, who)
    for o in objs: o[1] = o[1] * tall
    full = sum(len(o[7]) for o in objs); body = next(o for o in objs if o[0] == "Body"); body[3] = repaint(who, body[1], body[2], body[3]) * PEOPLE[who].get("tint", 1)
    vis = seen(objs); groups = {True: [], False: []}; hidden = 0; TORSO = []
    for o, v in zip(objs, vis):
        name, P, N, C, MR, J, W, I, skin = o; hidden += int((~v).sum()); I = I[v]; X = np.zeros((len(P), len(bones))); tor = np.zeros(len(P))
        for k in range(4):
            for b in np.unique(J[:, k]):
                q = J[:, k] == b; t = mp.get(sn[b], "torso")
                if t == "torso": tor[q] += W[q, k]
                else: X[q, bi[t]] += W[q, k]
        y, x, z = P[:, 1], P[:, 0], P[:, 2]
        for s in "LR":  # toes
            f = X[:, bi[f"foot.{s}"]]; t = smooth(D[f"toe.{s}"][2] + .03, D[f"toe.{s}"][2] - .03, z); X[:, bi[f"toe.{s}"]] += f * t; X[:, bi[f"foot.{s}"]] = f * (1 - t)
        cloth = np.zeros(len(P))
        if name in CLOAK: cloth = smooth(1.18, .98, y) * (z > -.02); w = 1 - cloth; X *= w[:, None]; tor *= w; tor += cloth
        elif name != "Body": cloth = smooth(.87, .79, y) * smooth(.17, .13, np.abs(x)) * (tor > .6) * (z < 0)  # panels hanging at the waist
        if name.startswith(PLATES):  # hard: each turns as one piece, half with the arm, or lowered arms crush it
            for s in "LR": q = (np.sign(x) == np.sign(D[f"upperarm.{s}"][0])) & (y > 1.26); tor[q] = 0; X[q] = 0; X[q, bi[f"upperarm.{s}"]] = X[q, bi[f"clavicle.{s}"]] = .5
        ly = [D[b][1] for b in ("spine1", "spine2", "spine3")]; t = [smooth(q - .055, q + .055, y) for q in ly]; f = tor * (1 - cloth)
        for b, q in zip(("hips", "spine1", "spine2", "spine3"), (1 - t[0], t[0] * (1 - t[1]), t[1] * (1 - t[2]), t[2])): X[:, bi[b]] += f * q
        for ch, side in (("sash", z < 0), ("kacha", z >= 0)):
            h = [D[f"{ch}_{i}"][1] for i in range(3)]; t = [smooth(h[i] + .06, h[i] - .06, y) for i in (1, 2)]
            for i, q in enumerate((1 - t[0], t[0] * (1 - t[1]), t[0] * t[1])): X[:, bi[f"{ch}_{i}"]] += tor * cloth * side * q
        if name == "Body":
            far = X[:, [i for b, i in bi.items() if b.startswith(("hand", "finger", "foot", "toe", "head"))]].sum(1) < .5; I = I[covered(objs, o, ARMOUR, far & (y < 1.56), 4, X[:, [bi["upperarm.L"], bi["upperarm.R"]]].sum(1) > .3)[v]]; P = o[1]; o[4] = MR = np.tile([0, .54], (len(P), 1))  # the face keeps nearly everything; below the neck it is mostly under cloth
            c = P[I].mean(1); face = (c[:, 1] > 1.585) & (c[:, 2] < .0); hand = X[I][:, :, [i for b, i in bi.items() if b.startswith(("hand", "finger"))]].sum(2).mean(1) > .5; rest = ~face & ~hand; I = np.concatenate([thin(o, I[face], min(face.sum(), 17000)), thin(o, I[hand], 9000), thin(o, I[rest], TARGET["Body"] - 26000)])
        else:
            if name.startswith(("Pitambara", "Ivory dhoti", "Dhoti", "Oxblood dhoti")): I = I[covered(objs, o, ("Kamarband", "Ochre tunic", "Royal tunic", "Belt", "Sun belt", "Cuirass"), y > .5, 3, sink=.016)[v]]; P = o[1]
            I = thin(o, I, TARGET.get(name, max(1500, (.42 if name.startswith("Vana") else SHARE) * len(I))))
        u, r = np.unique(I, return_inverse=True); r = r.reshape(-1, 3); X = X[u]; J4 = np.argsort(-X, 1)[:, :4]; W4 = np.take_along_axis(X, J4, 1); W4 /= W4.sum(1, keepdims=True); X = np.zeros_like(X); np.put_along_axis(X, J4, W4, 1); Q, M = fit(P[u], N[u], X, bones, S, DD)
        groups[name == "Body"].append((Q, M, srgb(C[u]), MR[u], J4, W4, r)); k = X[:, [bi[b] for b in ("hips", "spine1", "spine2", "spine3")]].sum(1) > .85
        if name not in CLOAK and not name.startswith("Vana"): TORSO.append((Q[k], J4[k], W4[k]))
    w = Writer(); g = w.j; g["nodes"] = copy.deepcopy(dj["nodes"]); g["scene"] = dj["scene"]; g["scenes"] = dj["scenes"]; g["skins"] = copy.deepcopy(dj["skins"]); g["skins"][0]["inverseBindMatrices"] = w.add(np.stack([np.linalg.inv(bind[b]).T for b in bones]).reshape(-1, *acc(dj, dB, dj["skins"][0]["inverseBindMatrices"]).shape[1:]).astype(np.float32), "MAT4")
    for n in g["nodes"]:
        if n["name"] in bind and par.get(n["name"]) in bind: n["translation"] = [float(q) for q in (np.linalg.inv(bind[par[n["name"]]]) @ bind[n["name"]])[:3, 3] * 1]; cp = {}
    for n in g["nodes"]:
        if n["name"] == "arjuna": n["name"] = who
    def copy_acc(i):
        if i not in cp: a = dj["accessors"][i]; cp[i] = w.add(acc(dj, dB, i), a["type"], None, "min" in a)
        return cp[i]
    g["animations"] = [{"name": a["name"], "channels": a["channels"], "samplers": [{**s, "input": copy_acc(s["input"]), "output": copy_acc(s["output"])} for s in a["samplers"]]} for a in dj["animations"]]; g["materials"] = []; prims = []; tris = 0
    for skin, key in ((True, "w_face"), (False, "w_body")):
        q = groups[skin]; o = np.cumsum([0] + [len(x[0]) for x in q]); Q, M, C, MR, J4, W4 = (np.concatenate([x[i] for x in q]) for i in range(6)); I = np.concatenate([x[6] + k for x, k in zip(q, o)]); g["materials"].append({"name": key, "doubleSided": True, "pbrMetallicRoughness": {}}); p = w.prim(Q, M, I, len(g["materials"]) - 1, MR, J4, W4)
        p["attributes"]["COLOR_0"] = w.add(np.concatenate([C, np.ones((len(C), 1))], 1).astype(np.float32), "VEC4", 34962); prims.append(p); tris += len(I)
    if PEOPLE[who].get("quiver"):
        T, TJ, TW = (np.concatenate(x) for x in zip(*TORSO)); back = T[(T[:, 1] > 1.1) & (T[:, 1] < 1.5) & (np.abs(T[:, 0]) < .16), 2].max(); seat = None
        parts = [p for p in dj["meshes"][0]["primitives"] if not dj["materials"][p["material"]]["name"].startswith("w_")][:-1]; get = lambda p, k: acc(dj, dB, p["attributes"][k]); lz = min(get(p, "POSITION")[:, 2].min() for p in parts); dz = back + .012 - lz; print("  quiver moved", round(float(dz) * 1000), "mm")
        for p in parts: g["materials"].append({"name": dj["materials"][p["material"]]["name"]}); I = acc(dj, dB, p["indices"]); prims.append(w.prim(get(p, "POSITION") + [0, 0, dz], get(p, "NORMAL"), I, len(g["materials"]) - 1, get(p, "TEXCOORD_0"), get(p, "JOINTS_0"), get(p, "WEIGHTS_0"))); tris += len(I) // 3 if I.ndim == 1 else len(I)
        P, N, U, I, near = strap(T, bind); g["materials"].append({"name": "leather"}); prims.append(w.prim(P, N, I, len(g["materials"]) - 1, U, TJ[near], TW[near])); tris += len(I)
    g["meshes"] = [{"name": who, "primitives": prims}]; w.save(f"{out}/{who}.glb"); print(who, full, "->", tris, "triangles;", hidden, "never seen;", os.path.getsize(f"{out}/{who}.glb") // 1024, "KB")


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("--pack", required=True); a.add_argument("--only"); a.add_argument("--out", default=MODELS); a = a.parse_args()
    for h in PEOPLE:
        if not a.only or h in a.only.split(","): build(h, a.pack, a.out)
