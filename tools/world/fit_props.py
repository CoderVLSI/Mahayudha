"""Fit the owner's packs 11 to 15 (mounts, weapons, battlefield, astra arrows, command camp) for phones.

python3 tools/world/fit_props.py <dir with the unzipped packs>
Every model becomes one surface: colour in the vertices, metallic and roughness in UV, as fit_story.py does for people
(HeroMaterials.painted()). Glowing coals keep a surface of their own, "embers". The mounts keep their skeletons, and herd.glb
holds them standing still and light, for the ranks. Forward is -Z, metres. A run without pack 11 leaves herd.glb as it is.
Pack 14: the eight astra arrows become arrow_<astra>.glb, laid out like the heroes' own arrows, and Duryodhana's mace mace_duryodhana.glb.
Its bows and Bhima's mace are left out: the heroes keep the ones that the owner chose before.
"""
import glob, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
from glbio import Writer, acc, load
from fit_story import srgb, thin

OUT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models"))
WANT = {"war_elephant": 24000, "war_horse_white": 11000, "war_horse_bay": 11000, "royal_chariot": 18000, "khanda": 4000, "shakti_spear": 3500, "trishula": 4000, "dhal": 5500, "sudarshana": 5000, "panchajanya": 3500,
        "war_quiver": 2130, "ratha_wheel": 7000, "nagara": 5000, "archery_target": 4500, "stake_barricade": 4000, "coal_brazier": 5000, "armoury_stand": 7000, "lotus_throne": 9000,
        **{a: 1500 for a in ("agneyastra", "varunastra", "nagastra", "vajrastra", "brahmastra", "pashupatastra", "indrastra", "narayanastra")}, "duryodhana_gada": 7000,
        "camp_torana": 8000, "command_pavilion": 13000, "camp_watchtower": 4500, "camp_stockade": 1300, "camp_post": 900, "vyuha_table": 8000, "deepastambha": 5000, "campaign_chest": 2200, "water_station": 3500}
FAR = {"war_elephant": 6500, "war_horse_white": 3000, "war_horse_bay": 3000, "stake_barricade": 1500, "nagara": 1600}
AFAR = {"camp_torana": 2600, "camp_watchtower": 1300, "camp_stockade": 360}  # camp_far.glb: the camp behind the armies
STATIC = {"royal_chariot": ("Wheel_L", "Wheel_R")}  # parts that turn stay on their pivots


ARROWS = [a for a in WANT if a.endswith("astra")]
BLUE = ("camp_torana", "camp_watchtower")  # the Pandavas' camp has the same gate and towers in blue
RED = ("Madder silk", "Crimson brocade", "Rose", "Garnet", "Sindoor", "Lac")


def as_arrow(P): return P * 1.2 + [0, 0, .54]  # nock at z = +0.54, tip at -0.54


def as_mace(P):
    """The shaft made longer, for two hands, as mace_clips.py holds it; the head where the old one was."""
    P = P.copy(); y = P[:, 1]; P[:, 1] = np.where(y < .40, .40 + (y - .40) * 1.5, y); return P * 1.08 + [0, .08, 0]


def quat(q): x, y, z, w = q; return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def local(n):
    if "matrix" in n: return np.array(n["matrix"]).reshape(4, 4).T
    m = np.eye(4); m[:3, :3] = quat(n.get("rotation", [0, 0, 0, 1])) * np.array(n.get("scale", [1, 1, 1])); m[:3, 3] = n.get("translation", [0, 0, 0]); return m


def rows(x): return x if x.dtype.kind == "f" else x.astype(float) / np.iinfo(x.dtype).max


def read(path):
    """[part name, P, N, linear colour, (metal, rough), triangles, joints, weights, glows, material] per primitive, in the model's space (skinned ones in bind space)."""
    j, B = load(path); up = {c: i for i, n in enumerate(j["nodes"]) for c in n.get("children", [])}; world = {}
    def at(i):
        if i not in world: world[i] = (at(up[i]) if i in up else np.eye(4)) @ local(j["nodes"][i])
        return world[i]
    out = []
    for i, n in enumerate(j["nodes"]):
        if "mesh" not in n: continue
        m = np.eye(4) if "skin" in n else at(i); r = np.linalg.inv(m[:3, :3]).T
        for p in j["meshes"][n["mesh"]]["primitives"]:
            a = p["attributes"]; P = acc(j, B, a["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3]; N = acc(j, B, a["NORMAL"]).astype(float) @ r.T; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
            mat = j["materials"][p["material"]]; q = mat.get("pbrMetallicRoughness", {}); k = len(P); glow = max(mat.get("emissiveFactor", [0])) > .05
            C = np.tile(q.get("baseColorFactor", [1, 1, 1, 1])[:3], (k, 1)).astype(float); U = np.tile([q.get("metallicFactor", 1.0), max(.12, q.get("roughnessFactor", 1.0))], (k, 1)).astype(float)
            J = W = None
            if "skin" in n:
                names = [j["nodes"][x]["name"] for x in j["skins"][n["skin"]]["joints"]]; J = acc(j, B, a["JOINTS_0"]).astype(int); W = rows(acc(j, B, a["WEIGHTS_0"])); J = np.array([bone_id.setdefault((path, s), len([1 for q_ in bone_id if q_[0] == path])) for s in names])[J]
            out.append([n["name"], P, N, C, U, acc(j, B, p["indices"]).reshape(-1, 3).astype(int), J, W, glow, mat["name"]])
    return j, B, out, at


bone_id = {}


CLOTH = ("Benares", "Lapis brocade", "Crimson brocade", "Turmeric silk", "Saddle", "Rose", "Garnet", "Sindoor")  # thin sheets: their hems must stay where they are


def lighten(p, want):
    """One part of one colour, thinned by itself: in one go with the rest, cloth sinks into what lies under it."""
    o, I = [p[k] for k in (1, 2, 3, 4, 6, 7)], p[5]; lock = "Body" if p[9] in CLOTH else "x"
    if len(I) <= want: return o, I
    J = thin([lock, o[0], o[1], o[2], o[3]], I, want, (.5, .5, .5, .1, .1))
    if len(J) <= want * 1.2: return o, J
    # little hard-edged pieces resist: weld them, thin, and crease them again at 40 degrees
    _, first, back = np.unique(np.round(o[0], 4), axis=0, return_index=True, return_inverse=True); I = back.reshape(-1)[I]; I = I[(I[:, 0] != I[:, 1]) & (I[:, 1] != I[:, 2]) & (I[:, 0] != I[:, 2])]
    o = [x[first] if x is not None else None for x in o]; I = thin([lock, o[0], o[1] * 0, o[2], o[3]], I, want, (.5, .5, .5, .1, .1))
    f = np.cross(o[0][I[:, 1]] - o[0][I[:, 0]], o[0][I[:, 2]] - o[0][I[:, 0]]); fl = f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12); corner = [[] for _ in o[0]]; idx = np.zeros_like(I); keep, nrm = [], []
    for t, tri in enumerate(I):
        for c in range(3): corner[tri[c]].append((t, c))
    for v, cs in enumerate(corner):
        groups = []
        for t, c in cs:
            g = next((g for g in groups if g[0] @ fl[t] > .77 * max(1e-9, np.linalg.norm(g[0]))), None)
            if g is None: g = [np.zeros(3), []]; groups.append(g)
            g[0] = g[0] + f[t] + fl[t] * 1e-9; g[1].append((t, c))
        for g in groups:
            for t, c in g[1]: idx[t, c] = len(keep)
            keep.append(v); nrm.append(g[0] / max(1e-12, np.linalg.norm(g[0])))
    o = [x[keep] if x is not None else None for x in o]; o[1] = np.array(nrm).reshape(-1, 3); return o, idx


def merge(parts, want):
    """One mesh out of many. Small parts give up less than big ones, which here are beads and tassels by the thousand."""
    n = np.array([len(p[5]) for p in parts], float); lo, hi = 0.0, 1e3
    for _ in range(50):
        k = (lo + hi) / 2; share = np.where(n <= 400, n, np.minimum(n, k * n ** .62)); lo, hi = (k, hi) if share.sum() < want else (lo, k)
    done = [lighten(p, max(12, int(w))) for p, w in zip(parts, share)]; at = np.cumsum([0] + [len(o[0]) for o, _ in done]); I = np.concatenate([i + s for (_, i), s in zip(done, at)])
    o = [np.concatenate([d[0][k] for d in done]) if done[0][0][k] is not None else None for k in range(6)]
    f = np.cross(o[0][I[:, 1]] - o[0][I[:, 0]], o[0][I[:, 2]] - o[0][I[:, 0]]); back = (f * o[1][I].sum(1)).sum(1) < 0; I = I.copy(); I[back] = I[back][:, ::-1]  # some cloths are wound inside out
    u, i = np.unique(I, return_inverse=True); return [x[u] if x is not None else None for x in o], i.reshape(-1, 3)


def write(w, parts, name, want, linear=False):
    o, I = merge(parts, want); C = o[2] if linear else srgb(o[2]); glow = parts[0][8]
    p = w.prim(o[0], o[1], I, 1 if glow else 0, o[3], o[4], o[5]); p["attributes"]["COLOR_0"] = w.add(np.c_[C, np.ones(len(C))].astype(np.float32), "VEC4", 34962); return p, len(I)


def start():
    w = Writer(); w.j.update(materials=[{"name": "painted", "pbrMetallicRoughness": {}}, {"name": "embers", "pbrMetallicRoughness": {}}], meshes=[], nodes=[], scene=0, scenes=[{"nodes": []}]); return w


def mesh(w, name, prims, extra=None):
    w.j["meshes"].append({"name": name, "primitives": prims}); w.j["nodes"].append({"name": name, "mesh": len(w.j["meshes"]) - 1, **(extra or {})}); w.j["scenes"][0]["nodes"].append(len(w.j["nodes"]) - 1)


herd = start(); camp = start()
for path in sorted(glob.glob(f"{sys.argv[1]}/*/godot/assets/models/*.glb")):
    who = os.path.basename(path)[:-4]; 
    if who not in WANT: print(f"{who:17s} left out"); continue
    j, B, parts, at = read(path); w = start(); total = sum(len(p[5]) for p in parts); done = 0
    if who in ARROWS:
        for p in parts: p[1] = as_arrow(p[1])
    if who == "duryodhana_gada":
        for p in parts: p[1] = as_mace(p[1])
    groups = {}
    for p in parts: groups.setdefault(p[0] if p[0] in STATIC.get(who, ()) else who, []).append(p)
    skin = next((n["skin"] for n in j["nodes"] if "skin" in n), None)
    for g, ps in groups.items():
        prims = []; share = WANT[who] / total; pivot = np.zeros(3)
        if g != who: pivot = next(at(i)[:3, 3] for i, n in enumerate(j["nodes"]) if n["name"] == g)
        for p in ps: p[1] = p[1] - pivot
        for glow in (False, True):
            q = [p for p in ps if p[8] == glow]
            if q: a, n = write(w, q, g, max(60, int(sum(len(p[5]) for p in q) * share))); prims.append(a); done += n
        mesh(w, g, prims, {"translation": pivot.tolist()} if g != who else None)
    if skin is not None:
        names = [j["nodes"][x]["name"] for x in j["skins"][skin]["joints"]]; order = [s for (f, s), _ in sorted(((k, v) for k, v in bone_id.items() if k[0] == path), key=lambda t: t[1])]; inv = dict(zip(names, acc(j, B, j["skins"][skin]["inverseBindMatrices"]))); node = {j["nodes"][x]["name"]: x for x in j["skins"][skin]["joints"]}  # a mesh may bear a bone's name
        base = len(w.j["nodes"]); where = {node[s]: base + i for i, s in enumerate(order)}; up = {c: i for i, n in enumerate(j["nodes"]) for c in n.get("children", [])}
        for s in order:
            n = j["nodes"][node[s]]; root = up.get(node[s]) not in where; m = {"name": s}
            if root: m["matrix"] = at(node[s]).T.ravel().tolist()
            else: m.update({k: n[k] for k in ("translation", "rotation", "scale") if k in n})
            kids = [where[c] for c in n.get("children", []) if c in where]
            if kids: m["children"] = kids
            w.j["nodes"].append(m)
            if root: w.j["scenes"][0]["nodes"].append(where[node[s]])
        w.j["skins"] = [{"joints": list(range(base, base + len(order))), "inverseBindMatrices": w.add(np.array([inv[s] for s in order], np.float32).reshape(-1, 16), "MAT4")}]; w.j["nodes"][0]["skin"] = 0
    name = f"arrow_{who}" if who in ARROWS else "mace_duryodhana" if who == "duryodhana_gada" else who
    if who == "duryodhana_gada": w.j["nodes"].append({"name": "HeadCentre", "translation": as_mace(np.array([[0, .625, 0.]]))[0].tolist()}); w.j["scenes"][0]["nodes"].append(len(w.j["nodes"]) - 1)
    f = f"{OUT}/{name}.glb"; w.save(f); print(f"{who:17s} {total:6d} -> {done:5d} triangles, {os.path.getsize(path) // 1024} -> {os.path.getsize(f) // 1024} KB")
    if who in AFAR: a, n = write(camp, parts, who, AFAR[who]); mesh(camp, who, [a]); print("   far:", n)
    if who in BLUE:
        w = start()
        for p in parts:
            if p[9] in RED: p[3] = p[3][:, [2, 1, 0]] * [.55, .9, 1.0]
        a, n = write(w, parts, who, WANT[who]); mesh(w, who, [a]); w.save(f"{OUT}/{who}_blue.glb"); a, n = write(camp, parts, who, AFAR[who]); mesh(camp, who + "_blue", [a])
    if who in FAR:
        for p in parts: p[6] = p[7] = None
        a, n = write(herd, parts, who, FAR[who], True); mesh(herd, who, [a]); print("   far:", n)
if herd.j["meshes"]: herd.save(f"{OUT}/herd.glb")
if camp.j["meshes"]: camp.save(f"{OUT}/camp_far.glb")
