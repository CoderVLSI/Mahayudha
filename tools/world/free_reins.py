"""Takes the four stiff reins out of the chariots: war_chariot.gd draws them from the horses' bits to the driver's hands.
python3 tools/world/free_reins.py godot/assets/models/chariot_*.glb      (only empties their triangles; a second run changes nothing)
"""
import os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from glbio import acc, load

for path in sys.argv[1:]:
    j, B = load(path); raw = bytearray(open(path, "rb").read()); base = len(raw) - len(B); gone = 0
    for m in j["meshes"]:
        for p in m["primitives"]:
            if j["materials"][p["material"]]["name"] != "Cord": continue
            P = acc(j, B, p["attributes"]["POSITION"]); a = j["accessors"][p["indices"]]; I = acc(j, B, p["indices"]).reshape(-1, 3).copy(); u, r = np.unique(P.round(4), axis=0, return_inverse=True); T = r.reshape(-1)[I]
            k = connected_components(coo_matrix((np.ones(len(T) * 2), (np.r_[T[:, 0], T[:, 1]], np.r_[T[:, 1], T[:, 2]])), (len(u),) * 2))[1]
            z0 = np.array([u[k == c][:, 2].min() for c in range(k.max() + 1)]); z1 = np.array([u[k == c][:, 2].max() for c in range(k.max() + 1)]); y1 = np.array([u[k == c][:, 1].max() for c in range(k.max() + 1)])
            rein = (y1 > 1.6) & (z0 > .8) & ((z1 > 4.02) | (z1 < .9)); q = rein[k[T[:, 0]]]; gone += int(q.sum() - (I[q] == I[q][:, :1]).all(1).sum()); I[q] = I[q][:, :1]
            at = base + j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0); raw[at:at + I.nbytes] = I.tobytes()
    open(path, "wb").write(raw); print(path, gone, "triangles taken out")
