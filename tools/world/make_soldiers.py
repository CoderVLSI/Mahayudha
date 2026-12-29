"""Foot soldiers for the armies: the owner's spearmen, archers and swordsmen of both sides, posed and thinned.

python3 tools/world/make_soldiers.py --pack <folder with pandava_guard.glb ... kaurava_swordsman.glb>
Writes godot/assets/models/soldier_pandava.glb and soldier_kaurava.glb, each with six meshes: guard, archer, swordsman
for the far ranks and the same with _near for those in front. Colour is in the vertices (linear); 1 - alpha says how far
a vertex goes up when the men cheer: all the way for the right hand and what it holds, a little for the arm.
The originals have no clips and stand with their arms out, so they are posed here on their own MakeHuman bones.
"""
import argparse, math, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
import numpy as np
from fit_story import thin
from glbio import Writer, acc, joints, load

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); MODELS = f"{ROOT}/godot/assets/models"
FAR, NEAR = 1300, 3600


def rot(axis, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a); return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])


def turns(kind, side):
    """World turns of upper arm, forearm and hand. The men face -Z; `side` is +1 for the arm on +X. A turn about +X lifts a hanging arm forward."""
    down = lambda d: rot("z", -d * side)  # towards the body
    right = {"guard": (down(16) @ rot("x", 8), down(10) @ rot("x", 52), np.eye(3)), "archer": (down(26), down(30) @ rot("x", 14), down(28)), "swordsman": (down(20) @ rot("x", 6), down(16) @ rot("x", 46), rot("x", 62))}
    left = {"guard": (down(20) @ rot("x", 16), down(34) @ rot("x", 62), rot("x", 6)), "archer": (down(18) @ rot("x", 14), down(12) @ rot("x", 40), rot("x", 10)), "swordsman": (down(20) @ rot("x", 20), down(36) @ rot("x", 72), rot("x", 6))}
    return right[kind] if side == RIGHT else left[kind]


def soldier(path, kind):
    global RIGHT
    j, B = load(path); bind = joints(j, B); names = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]; parent = {j["nodes"][c]["name"]: n["name"] for n in j["nodes"] if "name" in n for c in n.get("children", [])}
    RIGHT = np.sign(bind["wrist.R"][0, 3]); R, T = {}, {}
    for b in names:
        p = parent.get(b); r, t = (R[p], T[p]) if p in R else (np.eye(3), None); s = b[-1]
        for k, stem in enumerate((("upperarm01",), ("lowerarm01",), ("wrist",))):
            if b.split(".")[0] in stem: r = turns(kind, np.sign(bind[b][0, 3]))[k]
        o = bind[b][:3, 3]; T[b] = o if t is None else T[p] + R[p] @ (o - bind[p][:3, 3]); R[b] = r
    V, N, C, M, A, I = [], [], [], [], [], []; at = 0
    for n in j["nodes"]:
        if "mesh" not in n: continue
        for q in j["meshes"][n["mesh"]]["primitives"]:
            a = q["attributes"]; P, Q = acc(j, B, a["POSITION"]).astype(float), acc(j, B, a["NORMAL"]).astype(float); W = acc(j, B, a["WEIGHTS_0"]).astype(float); W /= W.sum(1, keepdims=True); J = acc(j, B, a["JOINTS_0"]).astype(int)
            c = acc(j, B, a["COLOR_0"]); c = c[:, :3].astype(float) / (1 if c.dtype.kind == "f" else np.iinfo(c.dtype).max); m = j["materials"][q["material"]]["pbrMetallicRoughness"]; c = c * np.array(m.get("baseColorFactor", [1, 1, 1, 1]))[:3]
            X, Y, up = np.zeros_like(P), np.zeros_like(Q), np.zeros(len(P))
            for k in range(4):
                for b in np.unique(J[:, k]):
                    r = J[:, k] == b; w = W[r, k, None]; name = names[b]; X[r] += w * ((P[r] - bind[name][:3, 3]) @ R[name].T + T[name]); Y[r] += w * (Q[r] @ R[name].T)
                    if name.endswith(".R"): up[r] += w[:, 0] * (1 if name.startswith(("wrist", "finger", "metacarpal")) else .8 if name.startswith("lowerarm02") else .6 if name.startswith("lowerarm") else .3 if name.startswith("upperarm02") else 0)
            V.append(X); N.append(Y); C.append(c); M.append(np.tile([m.get("metallicFactor", 1), m.get("roughnessFactor", 1)], (len(P), 1))); A.append(up); I.append(acc(j, B, q["indices"]).reshape(-1, 3).astype(int) + at); at += len(P)
    V, N, C, M, A, I = map(np.concatenate, (V, N, C, M, A, I)); V[:, 1] -= V[:, 1].min(); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    return V, N, C * (1 - .25 * M[:, :1]), M, A, I  # metal mirrors a darker world


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("--pack", required=True); a.add_argument("--out", default=MODELS); a = a.parse_args()
    for army in ("pandava", "kaurava"):
        w = Writer(); w.j.update(materials=[{"name": "army", "pbrMetallicRoughness": {}}], meshes=[], nodes=[])
        for kind in ("guard", "archer", "swordsman"):
            V, N, C, M, A, I = soldier(f"{a.pack}/{army}_{kind}.glb", kind)
            for tail, want in (("", FAR), ("_near", NEAR)):
                t = thin(["x", V, N, C, M], I, want, (.5, .5, .5, 0, 0)); u, r = np.unique(t, return_inverse=True); p = w.prim(V[u], N[u], r.reshape(-1, 3), 0); p["attributes"]["COLOR_0"] = w.add(np.hstack([C[u], 1 - A[u, None]]).astype(np.float32), "VEC4", 34962)
                w.j["nodes"].append({"name": kind + tail, "mesh": len(w.j["meshes"])}); w.j["meshes"].append({"name": kind + tail, "primitives": [p]}); print(army, kind + tail, len(t), "of", len(I), "triangles, height", V[:, 1].max().round(2))
        w.j.update(scenes=[{"nodes": list(range(len(w.j["nodes"])))}], scene=0); w.save(f"{a.out}/soldier_{army}.glb")
