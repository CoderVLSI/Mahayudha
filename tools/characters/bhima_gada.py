"""Bhima's own mace, taken from the owner's Bhima, laid out as the game wants it: grip at the origin, +Y to the head.

python3 tools/characters/bhima_gada.py bhima_from_the_pack.glb godot/assets/models/mace_bhima.glb
"""
import sys
import numpy as np
from glbio import Writer, acc, load

LONG, BELOW = 1.46, .45  # metres in all, and below the right hand


def main(src, out):
    j, B = load(src); node = next(n for n in j["nodes"] if "gada" in n.get("name", "")); prims = j["meshes"][node["mesh"]]["primitives"]
    P = [acc(j, B, p["attributes"]["POSITION"]).astype(float) for p in prims]; N = [acc(j, B, p["attributes"]["NORMAL"]).astype(float) for p in prims]
    a = np.concatenate(P); c = a.mean(0); up = np.linalg.svd(a - c, full_matrices=False)[2][0]; t = (a - c) @ up
    r = np.linalg.norm(a - c - t[:, None] * up, axis=1)
    if t[r.argmax()] < np.median(t[r < r.max() * .3]): up, t = -up, -t
    x = np.cross(up, [0, 0, 1.0]); x /= np.linalg.norm(x); R = np.stack([x, up, np.cross(x, up)]); k = LONG / np.ptp(t)
    # The axis runs through the middle of the shaft and of the head, wherever there are more points on one side.
    q = (a - c) @ R.T; mid = np.array([(q[:, 0].min() + q[:, 0].max()) / 2, t.min(), (q[:, 2].min() + q[:, 2].max()) / 2])
    W = Writer(); ps = []; mats = []; far = []
    for p, v, n in zip(prims, P, N):
        v = ((v - c) @ R.T - mid) * k - [0, BELOW, 0]; mats.append(j["materials"][p["material"]]); far.append(v)
        ps.append(W.prim(v, n @ R.T, acc(j, B, p["indices"]), len(mats) - 1))
    v = np.concatenate(far); wide = np.hypot(v[:, 0], v[:, 2]); head = float(v[wide > wide.max() * .8][:, 1].mean())
    W.j.update(nodes=[{"name": "mace_bhima", "mesh": 0}, {"name": "HeadCentre", "translation": [0, head, 0]}], scenes=[{"nodes": [0, 1]}], scene=0, meshes=[{"name": "mace_bhima", "primitives": ps}], materials=mats)
    W.save(out); print("from", v.min(0).round(3), "to", v.max(0).round(3), "head at", round(head, 3))


if __name__ == "__main__": main(sys.argv[1], sys.argv[2])
