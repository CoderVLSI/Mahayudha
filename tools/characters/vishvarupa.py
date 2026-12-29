"""The Vishvarupa of Gita chapter 11, built from the owner's Krishna: python3 tools/characters/vishvarupa.py <out.glb> [preview.npz]

One figure with fourteen faces and sixty-six arms, the first rows of them holding weapons; needs numpy, trimesh, meshoptimizer.
Everything is baked into still meshes; shaders/vishvarupa.gdshader opens the arms like a fan and lets them sway. It reads
  COLOR   paint (sRGB); alpha 1 near, less in the rows that dissolve into light
  UV      metallic, roughness
  UV2     x: what it belongs to (0 body, 1..2 right arm, -1..-2 left arm, 3.. a face), y: the angle of the arm in radians
Metres of a man, y up, facing -z: the game makes it tall.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import trimesh
from glbio import load, acc, Writer
import fit_story
MODELS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../godot/assets/models")
GOLD = (.96, .70, .30); STEEL = (.80, .84, .90); WHITE = (.97, .95, .90); ROSE = (.96, .45, .56); DARK = (.30, .12, .10)
rad = np.radians


def _tube(path, radius, sides=5):
    """A closed lock of hair or roll of cloth along `path`."""
    P = np.asarray(path, float); t = np.gradient(P, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); a = np.cross(t, [0, 0, 1.0]); bad = np.linalg.norm(a, axis=1) < .1; a[bad] = np.cross(t[bad], [1.0, 0, 0]); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(t, a)
    th = np.arange(sides) * 2 * np.pi / sides; V = (P[:, None] + (a[:, None] * np.cos(th)[None, :, None] + b[:, None] * np.sin(th)[None, :, None]) * np.asarray(radius)[:, None, None]).reshape(-1, 3); n = len(P); i, k = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing="ij"); q = (k + 1) % sides
    A, B, C, D = i * sides + k, i * sides + q, (i + 1) * sides + k, (i + 1) * sides + q; return V, np.concatenate([np.stack([A, C, B], -1).reshape(-1, 3), np.stack([B, C, D], -1).reshape(-1, 3)])


def rot(axis, a):
    a_ = np.asarray(axis, float) / np.linalg.norm(axis); K = np.array([[0, -a_[2], a_[1]], [a_[2], 0, -a_[0]], [-a_[1], a_[0], 0]]); return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def arc(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); c = np.cross(a, b); s = np.linalg.norm(c); return np.eye(3) if s < 1e-8 else rot(c, np.arctan2(s, a @ b))


def quat(q):
    x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


class Man:
    def __init__(self, path):
        j, B = load(path); self.j, self.B = j, B; sk = j["skins"][0]; self.nodes = sk["joints"]; self.names = [j["nodes"][n]["name"] for n in self.nodes]; self.i = {n: k for k, n in enumerate(self.names)}
        self.ib = acc(j, B, sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1); self.bind = np.linalg.inv(self.ib); self.parts = []
        mesh = next(m for m in j["meshes"] if len(m["primitives"]) >= 2); off = 0; cols = [[] for _ in range(8)]
        for p in mesh["primitives"]:
            a = p["attributes"]; P = acc(j, B, a["POSITION"]).astype(float); skin = j["materials"][p["material"]]["name"] == "w_face"
            for c, x in zip(cols, (P, acc(j, B, a["NORMAL"]).astype(float), acc(j, B, a["COLOR_0"])[:, :3].astype(float), acc(j, B, a["TEXCOORD_0"]).astype(float), acc(j, B, a["JOINTS_0"]).astype(int), acc(j, B, a["WEIGHTS_0"]).astype(float), acc(j, B, p["indices"]).reshape(-1, 3).astype(int) + off, np.full(len(P), skin))): c.append(x)
            off += len(P)
        self.P, self.N, self.C, self.M, self.J, self.W, self.I, self.skin = (np.concatenate(c) for c in cols)
        self.main = np.array([n.split(".")[0].rstrip("0123456789") for n in self.names])[self.J[np.arange(len(self.J)), self.W.argmax(1)]]; self.side = np.array([n[-1] if n[-2:-1] == "." else "C" for n in self.names])[self.J[np.arange(len(self.J)), self.W.argmax(1)]]

    def at(self, bone): return self.bind[self.i[bone]][:3, 3]

    def clip(self, name, when):
        """World matrices of the joints at a moment of an animation."""
        j = self.j; T = {}
        for k, n in enumerate(j["nodes"]): T[k] = [np.array(n.get("translation", [0, 0, 0]), float), np.array(n.get("rotation", [0, 0, 0, 1]), float), np.array(n.get("scale", [1, 1, 1]), float)]
        for nm in ([name] if isinstance(name, str) else name):
            an = next(a for a in j["animations"] if a["name"] == nm)
            for c in an["channels"]:
                s = an["samplers"][c["sampler"]]; t = acc(j, self.B, s["input"]); v = acc(j, self.B, s["output"]); k = min(np.searchsorted(t, when), len(t) - 1); w = {"translation": 0, "rotation": 1, "scale": 2}.get(c["target"]["path"]); bone = j["nodes"][c["target"]["node"]]["name"]
                if w is None or (nm != "idle" and not any(bone.startswith(u) for u in ("spine", "neck", "head", "clavicle", "upperarm", "forearm", "hand", "finger"))): continue
                T[c["target"]["node"]][w] = v.reshape(len(t), -1)[k].astype(float)
        up = {c: k for k, n in enumerate(j["nodes"]) for c in n.get("children", [])}; memo = {}
        def world(k):
            if k not in memo:
                m = np.eye(4); m[:3, :3] = quat(T[k][1]) * T[k][2]; m[:3, 3] = T[k][0]; memo[k] = world(up[k]) @ m if k in up else m
            return memo[k]
        return np.stack([world(n) for n in self.nodes])

    def skinned(self, mats, v):
        G = mats @ self.ib; A = np.einsum("nk,nkij->nij", self.W[v], G[self.J[v]]); P = np.einsum("nij,nj->ni", A[:, :3, :3], self.P[v]) + A[:, :3, 3]; N = np.einsum("nij,nj->ni", A[:, :3, :3], self.N[v]); return P, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def cut(man, tri, want, P=None, N=None):
    """The triangles `tri`, thinned: position, normal, colour, metal and roughness, triangles."""
    P = man.P if P is None else P; N = man.N if N is None else N; I = man.I[tri]; I = fit_story.thin(["x", P, N, np.clip(man.C, 0, 1) ** 2.2, man.M], I, want) if want else I
    u, r = np.unique(I, return_inverse=True); return [P[u], N[u], man.C[u], man.M[u], r.reshape(-1, 3), man.skin[u]]


def pose_arm(man, grip):
    """The right arm, its shoulder at the origin, reaching along +x with the elbow low and the hand raised."""
    s, e, h, f = (man.at(b + ".R") for b in ("upperarm", "forearm", "hand", "finger3_1")); z = np.array([0, 0, 1.0]); u = rot(z, rad(-20)) @ [1, 0, -.10]; v = rot(z, rad(26)) @ [1, 0, -.22]; w = rot(z, rad(58 if not grip else 26)) @ [1, 0, -.04]
    Ru = arc(e - s, u); Rf = arc(Ru @ (h - e), v) @ Ru; Rh = arc(Rf @ (f - h), w) @ Rf
    n = np.cross(man.at("finger2_1.R") - h, man.at("finger5_1.R") - h); n /= np.linalg.norm(n); mid = np.mean([man.at(f"finger{k}_3.R") for k in (2, 3, 4)], 0) - h; n *= np.sign(n @ (mid - (mid @ ((f - h) / np.linalg.norm(f - h))) * (f - h) / np.linalg.norm(f - h)))  # out of the palm
    ax = w / np.linalg.norm(w); have = Rh @ n; have -= ax * (have @ ax); want = np.array([0, 0, -1.0]); want -= ax * (want @ ax); a = np.arctan2(np.cross(have, want) @ ax, have @ want); Rh = rot(ax, a) @ Rh; Rf = rot(v, a * .55) @ Rf
    G = np.tile(np.eye(4), (len(man.names), 1, 1)); pe = Ru @ (e - s); ph = pe + arc(Ru @ (h - e), v) @ Ru @ (h - e)
    def put(b, R, p): m = np.eye(4); m[:3, :3] = R @ man.bind[man.i[b]][:3, :3]; m[:3, 3] = p; G[man.i[b]] = m
    put("upperarm.R", Ru, 0 * s); put("clavicle.R", np.eye(3), man.at("clavicle.R") - s); put("forearm.R", arc(Ru @ (h - e), v) @ Ru, pe); put("hand.R", Rh, ph); tw = man.at("forearm_twist.R"); put("forearm_twist.R", rot(v, a * .55) @ arc(Ru @ (h - e), v) @ Ru, pe + arc(Ru @ (h - e), v) @ Ru @ (tw - e)); palm = Rh @ n
    for k in range(1, 6):
        R = Rh; p = ph + Rh @ (man.at(f"finger{k}_1.R") - h)
        for q in (1, 2, 3):
            b = f"finger{k}_{q}.R"; nxt = man.at(f"finger{k}_{q + 1}.R") if q < 3 else 2 * man.at(b) - man.at(f"finger{k}_2.R"); d = R @ (nxt - man.at(b))
            if grip:
                side = np.cross(d, palm); R = rot(side, rad((62, 78, 50)[q - 1] if k > 1 else (18, 30, 40)[q - 1])) @ R
            elif k > 1: R = rot(np.cross(d, palm), rad((4, 5, 4)[q - 1])) @ R
            put(b, R, p); p = p + R @ (nxt - man.at(b))
    centre = ph + Rh @ ((man.at("finger3_1.R") - h) * .72) + palm * .035
    return G, centre


# --- What the hands hold: [positions, normals, colours, metal and roughness, triangles], standing along +y, the grip at the origin -----------------

def mesh(m, col, metal=1.0, rough=.28):
    m = m.copy(); m.merge_vertices(); n = np.array(m.vertex_normals); return [np.array(m.vertices), n, np.tile(col, (len(n), 1)).astype(float), np.tile([metal, rough], (len(n), 1)).astype(float), np.array(m.faces)]


def join(*ps):
    o = np.cumsum([0] + [len(p[0]) for p in ps]); return [np.concatenate([p[k] for p in ps]) for k in range(4)] + [np.concatenate([p[4] + a for p, a in zip(ps, o)])]


def lathe(profile, sides=12, **k):
    y, r = np.array(profile, float).T; t = np.arange(sides) * 2 * np.pi / sides; V = np.stack([np.outer(r, np.cos(t)), np.repeat(y[:, None], sides, 1), np.outer(r, np.sin(t))], -1).reshape(-1, 3); a, b = np.meshgrid(np.arange(len(y) - 1), np.arange(sides), indexing="ij"); c = (b + 1) % sides
    F = np.concatenate([np.stack([a * sides + b, (a + 1) * sides + b, a * sides + c], -1).reshape(-1, 3), np.stack([a * sides + c, (a + 1) * sides + b, (a + 1) * sides + c], -1).reshape(-1, 3)]); return mesh(trimesh.Trimesh(V, F, process=False), **k)


def moved(p, R=np.eye(3), t=(0, 0, 0), s=1.0): return [p[0] * s @ R.T + np.asarray(t), p[1] @ R.T] + [x.copy() for x in p[2:]]


def blade(outline, thick, **k):
    """A flat blade with a ridge, from its outline in the xy plane."""
    o = np.array(outline, float); n = len(o); c = o.mean(0); V = np.concatenate([np.c_[o, np.zeros(n)], [[*c, thick], [*c, -thick]]]); F = [[i, (i + 1) % n, n] for i in range(n)] + [[(i + 1) % n, i, n + 1] for i in range(n)]; m = trimesh.Trimesh(V, F, process=False); m.fix_normals(); return mesh(m, **k)


def tube(pts, r, sides=6, **k):
    V, F = _tube(pts, r, sides); m = trimesh.Trimesh(V, F, process=False); m.fix_normals(); return mesh(m, **k)


def weapons():
    g = dict(col=GOLD); x90 = rot([1, 0, 0], np.pi / 2); shaft = lambda a, b, r=.011: lathe([(a, 0), (a, r), (b, r), (b, 0)], 8, col=(.78, .42, .16), metal=.7, rough=.35); knob = lambda y, r: lathe([(y - r, 0), (y - r * .6, r * .8), (y, r), (y + r * .6, r * .8), (y + r, 0)], 10, **g)
    ring = lambda R, r: mesh(trimesh.creation.torus(R, r, major_sections=40, minor_sections=6), **g); teeth = [moved(blade([(-.022, 0), (.030, 0), (.012, .060)], .006, **g), rot([0, 0, 1], a), rot([0, 0, 1], a) @ [0, .165, 0]) for a in np.arange(16) * np.pi / 8]; spokes = [moved(blade([(-.007, .02), (.007, .02), (.012, .09), (.004, .155), (-.004, .155), (-.012, .09)], .006, **g), rot([0, 0, 1], a)) for a in np.arange(8) * np.pi / 4]
    out = {"discus": moved(join(ring(.160, .011), ring(.045, .014), *teeth, *spokes), t=(0, .20, 0))}
    out["mace"] = join(shaft(-.16, .42, .014), lathe([(.36, .02), (.40, .06), (.46, .095), (.53, .105), (.60, .085), (.65, .045), (.70, .012), (.74, 0)], 16, **g), knob(-.17, .026), *[moved(knob(0, .020), t=(np.cos(a) * .10, .52, np.sin(a) * .10)) for a in np.arange(8) * np.pi / 4])
    petal = lambda R, y, L, w, n, tilt, col: [moved(blade([(0, 0), (w, L * .45), (w * .7, L * .8), (0, L), (-w * .7, L * .8), (-w, L * .45)], .010, col=col, metal=0, rough=.5), rot([0, 1, 0], a) @ rot([1, 0, 0], tilt), rot([0, 1, 0], a) @ np.array([0, y, R])) for a in np.arange(n) * 2 * np.pi / n]
    out["lotus"] = join(shaft(-.22, .12, .007), *petal(.02, .12, .13, .034, 8, .95, ROSE), *petal(.015, .12, .13, .032, 8, .5, (.99, .66, .74)), lathe([(.11, 0), (.12, .03), (.17, .035), (.18, 0)], 10, col=(1.0, .82, .25), metal=.2, rough=.4))
    out["conch"] = join(lathe([(-.09, .004), (-.05, .018), (.0, .046), (.05, .075), (.085, .080), (.11, .062), (.13, .040), (.15, .024), (.175, .010), (.19, 0)], 16, col=WHITE, metal=.05, rough=.25), lathe([(-.10, 0), (-.10, .012), (-.05, .022), (-.045, .016)], 10, **g), lathe([(.060, .080), (.068, .086), (.076, .080)], 16, **g))
    out["sword"] = join(blade([(-.024, .05), (.024, .05), (.030, .40), (.036, .60), (0, .78), (-.030, .60), (-.024, .40)], .009, col=STEEL, rough=.16), shaft(-.09, .04, .013), knob(-.10, .024), lathe([(.03, 0), (.035, .06), (.05, .06), (.055, 0)], 12, **g))
    prong = lambda sx: tube(np.array([[0, .40, 0], [sx * .055, .43, 0], [sx * .085, .50, 0], [sx * .075, .60, 0], [sx * .060, .68, 0]]), np.array([.012, .013, .012, .009, .001]), **g)
    out["trident"] = join(shaft(-.45, .44), prong(1), prong(-1), blade([(-.014, .42), (.014, .42), (.026, .60), (0, .76), (-.026, .60)], .010, **g), knob(.40, .026), knob(-.45, .02))
    out["spear"] = join(shaft(-.50, .50), blade([(0, .50), (.038, .58), (.020, .68), (0, .80), (-.020, .68), (-.038, .58)], .013, col=STEEL, rough=.18), knob(.50, .024), knob(-.50, .018))
    out["axe"] = join(shaft(-.26, .38, .013), blade([(.01, .24), (.10, .17), (.17, .15), (.195, .26), (.17, .37), (.10, .35), (.01, .32)], .012, col=STEEL, rough=.18), knob(.39, .024), knob(-.27, .02), moved(knob(0, .022), t=(-.03, .28, 0)))
    claw = lambda a, s: tube(np.array([[0, s * .05, 0], [np.cos(a) * .05, s * .09, np.sin(a) * .05], [np.cos(a) * .055, s * .15, np.sin(a) * .055], [0, s * .22, 0]]), np.array([.012, .012, .010, .002]), 5, **g)
    out["vajra"] = join(knob(0, .032), *[claw(a, s) for s in (1, -1) for a in np.arange(4) * np.pi / 2], lathe([(-.23, 0), (-.05, .016), (.05, .016), (.23, 0)], 8, **g))
    t = np.linspace(-1, 1, 21); bx = .16 * (1 - t ** 2) - .16 + .07 * np.maximum(0, np.abs(t) - .8) * 5 * .6; out["bow"] = join(tube(np.c_[bx + .16 - .16, t * .62, 0 * t] + [.16 - bx.max(), 0, 0], .016 - .009 * np.abs(t), **g), tube(np.c_[np.full(5, bx[0] + .16 - bx.max()), np.linspace(-.62, .62, 5), np.zeros(5)], np.full(5, .003), 4, col=WHITE, metal=0, rough=.4)); out["bow"][0][:, 0] -= out["bow"][0][np.abs(out["bow"][0][:, 1]) < .1, 0].max() - .01
    return out


def main(out):
    man = Man(f"{MODELS}/krishna.glb"); parts = {"form": [], "arms": []}; A = np.array(man.main)
    def add(where, p, kind, theta=0.0, solid=1.0, glow=None):
        n = len(p[0]); parts[where].append(p[:2] + [np.c_[p[2], np.full(n, solid)], p[3], np.tile([kind, theta], (n, 1)).astype(float), p[4]])
    tri = man.I; v = man.P; feather = (v[:, 0] < -.058) & (v[:, 1] > 1.81) & (v[:, 2] > -.116) & (v[:, 2] < -.095)  # only the first face wears it
    G = man.clip(["idle", "bless"], 1.0); P, N = man.skinned(G, np.arange(len(man.P))); tm = A[tri]; is_head = np.isin(tm, ("head", "neck")).sum(1) >= 2
    p = cut(man, ~is_head, 30000, P, N); add("form", p, 0)
    p = cut(man, is_head, 15000, P, N); add("form", p, 0)
    # The other faces: gods of every colour, tier above tier.
    bare = is_head & ~feather[tri].all(1) & (v[tri][:, :, 1].min(1) > 1.44); neck = np.array([0, 1.60, -.02]); hs = np.eye(4); R0 = G[man.i["head"]][:3, :3] @ man.bind[man.i["head"]][:3, :3].T
    near, far, high = (cut(man, bare, k) for k in (5200, 2400, 1500)); blue = np.median(man.C[man.skin & (man.main == "head") & (man.C[:, 2] > man.C[:, 0] * 1.1)], 0); LOOK = [(.95, .42, .22), (.97, .90, .82), (.96, .72, .34), (.42, .74, .62), (.62, .40, .78), None, (.90, .30, .24)]
    base = G[man.i["head"]][:3, 3]; tiers = [(near, 1.0, [(.150, 34), (-.150, -34), (.265, 66), (-.265, -66)], 0.0, .055), (far, .92, [(0, 0), (.175, 22), (-.175, -22), (.315, 48), (-.315, -48)], .245, .135), (far, .84, [(.095, 12), (-.095, -12), (.265, 36), (-.265, -36)], .455, .19), (high, .76, [(0, 0), (.17, 20), (-.17, -20)], .635, .235), (high, .66, [(0, 0)], .80, .27)]; k = 0
    for src, s, row, up, back in tiers:
        for x, yaw in row:
            c = src[2].copy(); look = LOOK[k % len(LOOK)]; q = src[5] & (c[:, 2] > c[:, 0] * 1.05)
            if look: lum = (c[q] / blue).mean(1, keepdims=True); c[q] = np.clip(lum * np.array(look), 0, 1)
            R = rot([0, 1, 0], -rad(yaw)); z = back + abs(x) * .30 + (abs(yaw) > 60) * .03; Q = (src[0] - neck) * s @ R.T + np.array([base[0] + x, base[1] - .06 + up, base[2] + z]); k += 1
            add("form", [Q, src[1] @ R.T, c, src[3], src[4]], 3 + k, 0, 1.0 - .30 * (up > .4) - .25 * (up > .6))
    # The arms: rows behind rows, each longer than the one before it.
    arm = (np.isin(tm, ("clavicle", "upperarm", "forearm", "forearm_twist", "hand", "finger", "finger1_", "finger2_", "finger3_", "finger4_", "finger5_")).sum(1) >= 2) & (np.char.equal(man.side[tri[:, 0]], "R")) & (man.main[tri[:, 0]] != "clavicle"); hold = weapons(); made = {}
    for grip in (True, False):
        g, centre = pose_arm(man, grip); Q, M = man.skinned(g, np.arange(len(v)))
        for row, want in enumerate((2100, 900, 420)): made[grip, row] = cut(man, arm, want, Q, M), centre
    order = ["discus", "sword", "trident", None, "lotus", "bow", "axe", "vajra", "mace", None, "conch", "spear"]; tilt = {"bow": 0, "conch": .3}; rows = [(8, -50, 40, 1.0, .10, 1.0), (11, -46, 50, 1.28, .20, .82), (14, -52, 60, 1.58, .30, .45)]; size = {"mace": .72, "sword": .95, "conch": 1.05, "trident": .9, "spear": .9, "axe": .85}
    for side in (1, -1):
        for r, (n, a, b, s, back, solid) in enumerate(rows):
            for i in range(n):
                th = rad(a + (b - a) * (i + (.5 if r == 1 else 0)) / (n - (0 if r == 1 else 1))); what = order[(i * (1 if side == 1 else 5) + r * 5 + (4 if side == -1 else 0)) % len(order)] if r < 2 else None; body, centre = made[what is not None, r]; R = rot([0, 0, 1], th); ph = 1 + ((i * .618 + r * .37) % 1.0) * .999
                def place(p, solid=solid):
                    Q = p[0] * s @ R.T + [.185, 1.425, back]; M = p[1] @ R.T; F = p[4]
                    if side < 0: Q = Q * [-1, 1, 1]; M = M * [-1, 1, 1]; F = F[:, ::-1]
                    add("arms", [Q, M, p[2], p[3], F], ph * side, th, solid)
                place(body)
                if what: place(moved(hold[what], rot([0, 0, 1], rad(-62) + tilt.get(what, 0)) @ rot([0, 1, 0], .5 if what in ("axe", "bow") else 0), centre, 1.05 * size.get(what, 1)), min(1, solid + .1))
    # Those who run into its mouths: a spearman in a hundred triangles.
    for f in ("soldier_kaurava", "soldier_pandava"):
        j, B = load(f"{MODELS}/{f}.glb"); q = next(m for m in j["meshes"] if m["name"] == "swordsman")["primitives"][0]; a = q["attributes"]; V, N = (acc(j, B, a[k]).astype(float) for k in ("POSITION", "NORMAL")); C = fit_story.srgb(acc(j, B, a["COLOR_0"])[:, :3].astype(float)); I = fit_story.thin(["x", V, N, C, np.zeros((len(V), 2))], acc(j, B, q["indices"]).reshape(-1, 3).astype(int), 190, (.1,) * 5); u, i = np.unique(I, return_inverse=True); parts[f] = [[V[u], N[u], np.c_[C[u], np.ones(len(u))], np.tile([0, .7], (len(u), 1)), np.zeros((len(u), 2)), i.reshape(-1, 3)]]
    w = Writer(); w.j.update(scene=0, scenes=[{"nodes": []}], nodes=[], meshes=[], materials=[{"name": "vishvarupa", "doubleSided": True}]); keep = {}
    for name, ps in parts.items():
        o = np.cumsum([0] + [len(p[0]) for p in ps]); P, N, C, M, K = (np.concatenate([p[i] for p in ps]) for i in range(5)); I = np.concatenate([p[5] + a for p, a in zip(ps, o)]); pr = w.prim(P, N, I, 0, M); pr["attributes"]["COLOR_0"] = w.add(np.clip(C, 0, 1).astype(np.float32), "VEC4", 34962); pr["attributes"]["TEXCOORD_1"] = w.add(K.astype(np.float32), "VEC2", 34962)
        w.j["meshes"].append({"name": name, "primitives": [pr]}); w.j["nodes"].append({"name": name, "mesh": len(w.j["meshes"]) - 1}); w.j["scenes"][0]["nodes"].append(len(w.j["nodes"]) - 1); print(name, len(I), "triangles", P.min(0).round(2), P.max(0).round(2)); keep[name] = (P, N, C, I)
    w.save(out); print(os.path.getsize(out) // 1024, "KB")
    if len(sys.argv) > 2: np.savez(sys.argv[2], **{f"{n}_{k}": x for n, q in keep.items() for k, x in zip("PNCI", q)})


if __name__ == "__main__": main(sys.argv[1])
