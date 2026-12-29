"""Foot soldiers that fight: the owner's spearmen, archers and swordsmen of both sides on the game's skeleton, with the
heroes' own clips baked into a table of bone matrices that shaders/army.gdshader reads. A whole army is a few draw calls.

python3 tools/world/make_soldiers.py --pack <folder with pandava_guard.glb ... kaurava_swordsman.glb>
Writes godot/assets/models/soldier_pandava.glb, soldier_kaurava.glb (guard, archer, swordsman, each also as _near):
  COLOR_0 colour (linear);  UV the vertex's two bones, UV2.x the weight of the first
and soldier_moves.bin (tools/world/moves_to_res.gd makes assets/models/soldier_moves.res of it): float16, three texels RGBA (the rows of a 3x4 matrix) per bone, one row of
texels per frame. The table of moves printed at the end goes into WarField.MOVES.
"""
import argparse, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
import numpy as np
import fit_story as fs
from glbio import Writer, acc, joints, load

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); MODELS = f"{ROOT}/godot/assets/models"
FAR, NEAR, FPS = 1300, 3600, 30
BONES = ["hips", "spine1", "spine2", "spine3", "neck", "head"] + [f"{b}.{s}" for s in "LR" for b in ("clavicle", "upperarm", "forearm", "hand", "thigh", "shin", "foot")]
GRIP_TILT = np.radians(32)  # as in mace_rig.gd

# A move is a list of (clip, seconds, speed); clips flow into each other over a fifth of a second. "bow:" clips are Arjuna's, the rest Bhima's.
# Two men who fight each other play a and b of the same bout from the same moment.
MOVES = {
    "stand": [("m_idle", 2.8, 1)],
    "cheer": [("victory", 2.3, 1), ("m_idle", .5, 1)],
    "run": [("m_run_f", .52, 1)],
    "bout_a": [("m_idle", .5, 1), ("light1", .66, 1), ("light2", .66, 1), ("m_walk_b", .55, 1), ("block", .5, 1), ("block_hit", .32, 1), ("block", .3, 1), ("heavy", 1.2, 1), ("m_walk_f", .5, 1), ("m_hit_l", .42, 1), ("m_idle", .39, 1)],
    "bout_b": [("m_idle", .35, 1), ("block", .45, 1), ("block_hit", .32, 1), ("block_hit", .32, 1), ("light3", .86, 1), ("m_walk_f", .5, 1), ("light1", .6, 1), ("block", .3, 1), ("stagger", 1.1, 1), ("light2", .66, 1), ("m_idle", .54, 1)],
    "win": [("m_idle", .5, 1), ("m_walk_f", .4, 1), ("light1", .66, 1), ("block", .4, 1), ("heavy", 1.2, 1), ("victory", 2.3, 1), ("m_idle", 2.54, 1)],
    "die": [("m_run_f", .9, 1), ("block", .5, 1), ("light2", .66, 1), ("m_walk_b", .4, 1), ("m_hit_r", .2, 1), ("death", 5.34, 1)],
    "lie": [("death", .1, 0)],
    "shoot": [("bow:draw", 1.0, 1), ("bow:aim_hold", .7, 1), ("bow:release", .47, 1), ("bow:reload", 1.27, 1)],
}


class Clips:
    def __init__(self, who):
        self.j, self.B = load(f"{MODELS}/{who}.glb"); n = self.j["nodes"]; self.names = [x.get("name", "") for x in n]; self.up = {c: i for i, x in enumerate(n) for c in x.get("children", [])}
        self.order = []; [self._walk(r) for r in self.j["scenes"][self.j["scene"]]["nodes"]]; self.an = {a["name"]: a for a in self.j["animations"]}; self.memo = {}

    def _walk(self, i): self.order.append(i); [self._walk(c) for c in self.j["nodes"][i].get("children", [])]

    def tracks(self, clip):
        if clip not in self.memo:
            a = self.an[clip]; self.memo[clip] = {(c["target"]["node"], c["target"]["path"]): (acc(self.j, self.B, a["samplers"][c["sampler"]]["input"]).ravel(), acc(self.j, self.B, a["samplers"][c["sampler"]]["output"]).astype(float)) for c in a["channels"]}
        return self.memo[clip]

    def pose(self, clip, t):
        """Local turn and place of every node; a loop goes round, anything else holds its last frame."""
        tr = self.tracks(clip); end = max(k[-1] for k, _ in tr.values()); t = t % end if clip.split("_")[0] in ("m", "block", "aim") and clip not in ("m_hit_l", "m_hit_r", "block_hit") else min(t, end); R, T = {}, {}
        for i in self.order:
            n = self.j["nodes"][i]; q = np.array(n.get("rotation", [0, 0, 0, 1]), float); p = np.array(n.get("translation", [0, 0, 0]), float)
            for path in ("rotation", "translation"):
                if (i, path) in tr:
                    k, v = tr[(i, path)]; a = min(max(np.searchsorted(k, t) - 1, 0), len(k) - 1); b = min(a + 1, len(k) - 1); f = 0 if a == b else np.clip((t - k[a]) / (k[b] - k[a]), 0, 1); x, y = v[a], v[b]
                    if path == "rotation": q = mix(x, y, f)
                    else: p = x + (y - x) * f
            R[i], T[i] = q, p
        return R, T

    def world(self, R, T):
        M = {}
        for i in self.order:
            x, y, z, w = R[i]; m = np.eye(4); m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]; m[:3, 3] = T[i]
            M[self.names[i]] = m = M_up(M, self, i) @ m
        return M


def M_up(M, c, i): return M[c.names[c.up[i]]] if i in c.up else np.eye(4)


def mix(x, y, f):
    y = -y if x @ y < 0 else y; q = x + (y - x) * f; return q / np.linalg.norm(q)


def bake(bind):
    inv = {b: np.linalg.inv(bind[b]) for b in BONES}; src = {"": Clips("bhima"), "bow": Clips("arjuna")}; rows, table = [], {}
    # both skeletons are alike but for the width of shoulders and hips: only turns, and the way of the hips, are taken
    home = src["bow"]; ids = {n: i for i, n in enumerate(home.names)}
    for move, parts in MOVES.items():
        start = len(rows); n = int(round(sum(p[1] for p in parts) * FPS)); ends = np.cumsum([0] + [p[1] for p in parts]); loop = move not in ("die", "lie")
        def at(k, t):
            clip, _, speed = parts[k]; c = src["bow" if clip.startswith("bow:") else ""]; clip = clip.split(":")[-1]; R, T = c.pose(clip, t * speed if speed else 9e9); return {ids[c.names[i]]: R[i] for i in R if c.names[i] in ids}, {ids[c.names[i]]: T[i] for i in T if c.names[i] == "hips"}
        for f in range(n):
            t = f / FPS; k = min(np.searchsorted(ends, t, "right") - 1, len(parts) - 1); R, H = at(k, t - ends[k]); q = np.clip((t - ends[k]) / .2, 0, 1)
            if q < 1 and (k or (loop and len(parts) > 1)):
                R0, H0 = at(k - 1, parts[k - 1][1] + t - ends[k]); q = q * q * (3 - 2 * q); R = {i: mix(R0[i], R[i], q) for i in R}; H = {i: H0[i] + (H[i] - H0[i]) * q for i in H}
            T = {i: np.array(x.get("translation", [0, 0, 0]), float) for i, x in enumerate(home.j["nodes"])}; T.update(H); W = home.world({i: R.get(i, np.array([0, 0, 0, 1.0])) for i in home.order}, T); rows.append(np.stack([(W[b] @ inv[b])[:3] for b in BONES]).reshape(-1, 4))
        table[move] = (start, n)
    return np.array(rows, np.float16), table


def soldier(path, kind, bind):
    j, B = load(path); src = joints(j, B); sn = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]; mp = fs.bone_map(); D = {b: m[:3, 3] for b, m in bind.items()}; bones = BONES; bi = {b: i for i, b in enumerate(bones)}; S = {}
    for s in sn: S.setdefault(mp.get(s, "torso"), src[s][:3, 3])
    S["hips"] = (src["upperleg01.L"][:3, 3] + src["upperleg01.R"][:3, 3]) / 2; S["spine3"] = src["spine01"][:3, 3]
    for k, q in (("upperarm", "upperarm01"), ("forearm", "lowerarm01"), ("thigh", "upperleg01"), ("shin", "lowerleg01"), ("hand", "wrist"), ("clavicle", "clavicle")):
        for s in "LR": S[f"{k}.{s}"] = src[f"{q}.{s}"][:3, 3]
    S["neck"], S["head"] = src["neck01"][:3, 3], src["head"][:3, 3]; V, N, C, X, I = [], [], [], [], []; at = 0
    for name, P, Q, c, MR, J, W, tri, _ in fs.gather(j, B):
        w = np.zeros((len(P), len(bones))); tor = np.zeros(len(P)); held = np.zeros(len(P))
        for k in range(4):
            for b in np.unique(J[:, k]):
                q = J[:, k] == b; t = mp.get(sn[b], "torso"); held[q] += W[q, k] * (sn[b] == "wrist.R")
                t = t.replace("forearm_twist", "forearm"); t = "hand" + t[-2:] if t.startswith("finger") else t
                if t == "torso": tor[q] += W[q, k]
                else: w[q, bi[t]] += W[q, k]
        y = P[:, 1]; t = [fs.smooth(D[b][1] - .055, D[b][1] + .055, y) for b in ("spine1", "spine2", "spine3")]
        for b, q in zip(("hips", "spine1", "spine2", "spine3"), (1 - t[0], t[0] * (1 - t[1]), t[1] * (1 - t[2]), t[2])): w[:, bi[b]] += tor * q
        P, Q = fs.fit(P, Q, w, bones, S, {**D, "hips": (D["thigh.L"] + D["thigh.R"]) / 2})
        if name != "Body" and kind != "archer":  # turn the weapon to where the heroes' clips swing it
            h, f3 = D["hand.R"], D["finger3_1.R"]; g = np.nonzero(held > .98)[0]; far = np.linalg.norm(P[g] - f3, axis=1); axis = P[g][far.argmax()] - f3; axis /= np.linalg.norm(axis)
            fing = (f3 - h) / np.linalg.norm(f3 - h); ac = D["finger2_1.R"] - D["finger5_1.R"]; ac -= fing * (ac @ fing); ac /= np.linalg.norm(ac); shaft = ac * np.cos(GRIP_TILT) + fing * np.sin(GRIP_TILT)
            line = f3 + ((P[g] - f3) @ axis)[:, None] * axis; near = np.linalg.norm(P[g] - line, axis=1); weapon = g if kind == "swordsman" else g; R = fs.arc(axis, shaft); P[weapon] = (P[weapon] - f3) @ R.T + f3; Q[weapon] = Q[weapon] @ R.T; print("  weapon", len(weapon), "reach", far.max().round(2), "turned", np.degrees(np.arccos(np.clip(axis @ shaft, -1, 1))).round())
        V.append(P); N.append(Q); C.append(c * (1 - .25 * MR[:, :1])); X.append(w); I.append(tri + at); at += len(P)
    V, N, C, X, I = map(np.concatenate, (V, N, C, X, I)); J2 = np.argsort(-X, 1)[:, :2]; W2 = np.take_along_axis(X, J2, 1); W2 /= np.maximum(W2.sum(1, keepdims=True), 1e-9)
    return V, N, C, J2, W2[:, 0], I


if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("--pack", required=True); a.add_argument("--out", default=MODELS); a.add_argument("--moves", default="/tmp/soldier_moves.bin"); a = a.parse_args(); dj, dB = load(f"{MODELS}/arjuna.glb"); bind = joints(dj, dB)
    rows, table = bake(bind); rows.tofile(f"{a.moves}"); print("const BONES :=", len(BONES), "\nconst FRAMES :=", len(rows), "\nconst MOVES := {" + ", ".join(f'"{k}": Vector2({s}, {n})' for k, (s, n) in table.items()) + "}")
    for army in ("pandava", "kaurava"):
        w = Writer(); w.j.update(materials=[{"name": "army", "pbrMetallicRoughness": {}}], meshes=[], nodes=[])
        for kind in ("guard", "archer", "swordsman"):
            V, N, C, J, W, I = soldier(f"{a.pack}/{army}_{kind}.glb", kind, bind)
            for tail, want in (("", FAR), ("_near", NEAR)):
                t = fs.thin(["x", V, N, C, np.stack([J[:, 0] * .2, W], 1)], I, want, (.5, .5, .5, .3, .3)); u, r = np.unique(t, return_inverse=True); p = w.prim(V[u], N[u], r.reshape(-1, 3), 0, J[u]); p["attributes"]["TEXCOORD_1"] = w.add(np.stack([W[u], np.zeros(len(u))], 1).astype(np.float32), "VEC2", 34962); p["attributes"]["COLOR_0"] = w.add(np.hstack([C[u], np.ones((len(u), 1))]).astype(np.float32), "VEC4", 34962)
                w.j["nodes"].append({"name": kind + tail, "mesh": len(w.j["meshes"])}); w.j["meshes"].append({"name": kind + tail, "primitives": [p]}); print(army, kind + tail, len(t), "of", len(I), "triangles")
        w.j.update(scenes=[{"nodes": list(range(len(w.j["nodes"])))}], scene=0); w.save(f"{a.out}/soldier_{army}.glb")
