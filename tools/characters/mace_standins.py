"""Stand-in Bhima and Duryodhana, and their two maces, until the owner's own models arrive.

python3 tools/characters/mace_standins.py && blender -b --factory-startup -P tools/characters/mace_clips.py -- godot/assets/models/bhima.glb godot/assets/models/duryodhana.glb
Bodies are the owner's Ashwatthama and Karna without the quiver, with heavier muscles and new cloth colours.
Maces: origin at the right-hand grip, +Y towards the head, metres. Replace mace_<hero>.glb with the same layout.
"""
import copy, io, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from glbio import Writer, acc, joints, load

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); MODELS = f"{ROOT}/godot/assets/models"; TEX = f"{ROOT}/godot/assets/textures/heroes"
QUIVER = ("leather", "wood", "feather", "gold_plain", "gold_border")
BODIES = {"bhima": ("ashwatthama", (250, 26), (1.0, .58, .10), 1.55, 1.14), "duryodhana": ("karna", (250, 22), (.46, .16, .62), 1.15, 1.08)}  # base, hue window, new colour, gain, muscle


def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def body(hero):
    base, (hue, width), col, gain, bulk = BODIES[hero]; j, B = load(f"{MODELS}/{base}.glb"); J = joints(j, B); names = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]; W = Writer(); prims = []; mats = []
    limbs = {"upperarm": ("forearm", bulk), "forearm": ("hand", bulk), "clavicle": ("upperarm", 1 + (bulk - 1) * .6), "thigh": ("shin", 1 + (bulk - 1) * .5), "shin": ("foot", 1 + (bulk - 1) * .4)}
    for p in j["meshes"][0]["primitives"]:
        m = j["materials"][p["material"]]
        if m["name"].split(".")[0] in QUIVER: continue
        a = p["attributes"]; P = acc(j, B, a["POSITION"]).astype(float); w = acc(j, B, a["WEIGHTS_0"]).astype(float); ji = acc(j, B, a["JOINTS_0"]).astype(int); D = np.zeros_like(P)
        for k, n in enumerate(names):
            part, _, s = n.partition("."); part = "forearm" if part == "forearm_twist" else part
            wt = (w * (ji == k)).sum(1)
            if part in limbs and wt.any():
                nxt, g = limbs[part]; A, E = J[f"{part}.{s}"][:3, 3], J[f"{nxt}.{s}"][:3, 3]; d = (E - A) / np.linalg.norm(E - A); t = (P - A) @ d; r = P - A - t[:, None] * d; u = t / np.linalg.norm(E - A); belly = .35 + .65 * np.sin(np.pi * np.clip(u, .0, 1)) if part != "clavicle" else 1.0
                if part == "forearm": belly = 1 - .85 * smooth(.45, 1.0, u)
                D += r * ((g - 1) * belly * wt)[..., None] if np.ndim(belly) else r * ((g - 1) * wt)[:, None]
            elif part in ("spine2", "spine3") and wt.any(): c = J[n][:3, 3]; r = (P - c) * [1, 0, .8]; D += r * ((bulk - 1) * .55 * wt)[:, None]
        at = {"POSITION": W.add((P + D).astype(np.float32), "VEC3", 34962, True)}
        for k, v in a.items():
            if k != "POSITION": at[k] = W.add(acc(j, B, v), j["accessors"][v]["type"], 34962)
        mats.append(m); prims.append({"attributes": at, "indices": W.add(acc(j, B, p["indices"]), "SCALAR", 34963), "material": len(mats) - 1})
    s = copy.deepcopy(j["skins"][0]); s["inverseBindMatrices"] = W.add(acc(j, B, s["inverseBindMatrices"]), "MAT4"); W.j.update(nodes=copy.deepcopy(j["nodes"]), scene=j["scene"], scenes=j["scenes"], skins=[s], materials=mats, meshes=[{"name": hero, "primitives": prims}])
    for n in W.j["nodes"]:
        if n["name"] == base: n["name"] = hero
    W.save(f"{MODELS}/{hero}.glb")
    im = Image.open(f"{TEX}/{base}_body.jpg").convert("RGB"); h, sa, v = (np.asarray(c, np.float32) for c in im.convert("HSV").split()); d = np.abs((h - hue + 128) % 256 - 128); k = smooth(width, width * .45, d) * smooth(70, 120, sa)
    x = np.asarray(im, np.float32); L = x.max(2, keepdims=True) * gain; Image.fromarray(np.clip(x + (L * np.array(col) - x) * k[..., None], 0, 255).astype(np.uint8)).save(f"{TEX}/{hero}_body.jpg", quality=92); print(hero, len(prims), "surfaces, recoloured", round(float(k.mean()), 3))


def lathe(prof, n=40, rib=None):
    """Surface of revolution about +Y from (y, r) points; rib(angle, r) reshapes the section."""
    pr = np.array(prof, float); a = np.linspace(0, 2 * math.pi, n, endpoint=False); V = []
    for y, r in pr:
        q = np.full(n, r) if rib is None else rib(a, r); V.append(np.stack([q * np.cos(a), np.full(n, y), q * np.sin(a)], 1))
    V = np.concatenate(V); I = [[i * n + k, (i + 1) * n + k, (i + 1) * n + (k + 1) % n] for i in range(len(pr) - 1) for k in range(n)] + [[i * n + k, (i + 1) * n + (k + 1) % n, i * n + (k + 1) % n] for i in range(len(pr) - 1) for k in range(n)]; I = np.array(I); N = normals(V, I); return V, I if (N * V * [1, 0, 1]).sum() > 0 else I[:, ::-1]


def ball(c, r, squash=1.0, n=12): t = np.linspace(0, math.pi, n); return lathe([(c[1] - r * math.cos(x) * squash, max(r * math.sin(x), 1e-4)) for x in t], 18)[0] + np.array([c[0], 0, c[2]]), lathe([(0, 0)] * n, 18)[1]


def normals(V, I):
    f = np.cross(V[I[:, 1]] - V[I[:, 0]], V[I[:, 2]] - V[I[:, 0]]); N = np.zeros_like(V)
    for k in range(3): np.add.at(N, I[:, k], f)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)


def mace(hero):
    big = hero == "bhima"; parts = {}
    def put(m, vi): parts.setdefault(m, []).append(vi)
    HY, R = (.70, .165) if big else (.72, .145); ring = lambda y, r, h=.012: [(y - h, r * .82), (y - h * .7, r), (y + h * .7, r), (y + h, r * .82)]
    put("shaft", lathe([(-.40, .017), (-.1, .0175), (.2, .018), (HY - R * .8, .024)], 20)); put("grip", lathe([p for i in range(26) for p in ((-.36 + i * .0185, .0205), (-.36 + i * .0185 + .009, .0235))], 20))
    for y, r in ((-.385, .032), (.125, .032), (.30, .027), (HY - R * 1.02, .050), (HY - R * .86, .062)): put("gold", lathe(ring(y, r), 28))
    put("gold", ball((0, -.425, 0), .034)); t = np.linspace(.0, math.pi, 26)
    if big:  # ribbed melon head
        rib = lambda a, r: r * (1 - .085 * np.abs(np.sin(a * 6)) ** .6 * min(1, r / R * 1.3) + .03); put("gold", lathe([(HY - R * .92 * math.cos(x), max(R * math.sin(x) ** .86, 1e-4)) for x in t], 96, rib)); put("dark", lathe(ring(HY, R * 1.045, .020), 64)); put("gold", lathe(ring(HY + R * .86, .062, .012), 40))
        for k in range(12): a = (k + .5) * math.pi / 6; put("gem", ball((R * 1.05 * math.cos(a), HY, R * 1.05 * math.sin(a)), .014, n=8))
    else:  # dark steel head with gold flanges
        put("steel", lathe([(HY - R * .98 * math.cos(x), max(R * .84 * math.sin(x) ** .8, 1e-4)) for x in t], 48))
        for k in range(8):
            a = k * math.pi / 4; o = np.array([math.cos(a), 0, math.sin(a)]); s = np.array([-math.sin(a), 0, math.cos(a)]); V = []; y = np.linspace(-1, 1, 15)
            for q in y: rr = R * (.62 + .48 * (1 - abs(q) ** 2.4)); V += [o * R * .55 + s * .012 + [0, HY + q * R * .92, 0], o * rr + s * .004 + [0, HY + q * R * .92, 0], o * rr - s * .004 + [0, HY + q * R * .92, 0], o * R * .55 - s * .012 + [0, HY + q * R * .92, 0]]
            I = [[4 * i + c, 4 * i + c + 1, 4 * i + 4 + c + 1] for i in range(14) for c in range(3)] + [[4 * i + c, 4 * i + 5 + c, 4 * i + 4 + c] for i in range(14) for c in range(3)]; put("gold", (np.array(V), np.array(I)))
            a += math.pi / 8; put("gem", ball((R * .84 * math.cos(a), HY, R * .84 * math.sin(a)), .017, n=8))
        put("gold", lathe(ring(HY + R * .92, .052, .014), 40))
    top = HY + R * .9; put("gold", lathe([(top, .040), (top + .02, .046), (top + .045, .030), (top + .06, .020), (top + .10, .012), (top + .15, .0005)], 24))
    M = {"gold": ((.86, .55, .17), .55, .34), "dark": ((.16, .08, .05), .4, .4), "steel": ((.27, .28, .33), .5, .34), "shaft": ((.30, .20, .11) if big else (.10, .09, .11), .55, .42), "grip": ((.22, .035, .025) if big else (.16, .03, .20), 0.0, .75), "gem": ((.75, .02, .02) if big else (.45, .03, .70), .1, .1)}
    W = Writer(); W.j.update(materials=[], meshes=[{"name": f"mace_{hero}", "primitives": []}], nodes=[{"name": f"mace_{hero}", "mesh": 0}, {"name": "HeadCentre", "translation": [0, HY, 0]}], scenes=[{"nodes": [0, 1]}], scene=0); tris = 0
    for m, vs in parts.items():
        Vs, Is, o = [], [], 0
        for V, I in vs: Vs.append(V); Is.append(I + o); o += len(V)
        V, I = np.concatenate(Vs), np.concatenate(Is); N = normals(V, I); tris += len(I); c, me, ro = M[m]; W.j["materials"].append({"name": m, "doubleSided": True, "pbrMetallicRoughness": {"baseColorFactor": [*c, 1], "metallicFactor": me, "roughnessFactor": ro}}); W.j["meshes"][0]["primitives"].append(W.prim(V, N, I, len(W.j["materials"]) - 1))
    W.save(f"{MODELS}/mace_{hero}.glb"); print("mace", hero, tris, "tris")


for h in BODIES: body(h); mace(h)
