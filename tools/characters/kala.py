"""The terrible face of Gita 11.23-30, "I am Time": python3 tools/characters/kala.py <the owner's vishwaroopa.glb> <out.glb>

The head of the owner's Vishvarupa with a morph target "wrath": the jaw drops on teeth and tusks, the brows draw together, the eyes swell.
Meshes: kala (near) and kala_far (for the faces beside it). shaders/kala.gdshader reads
  COLOR paint (sRGB), alpha 1;  UV metallic, roughness;  UV2 x: 0 skin and all else, 1 eye, 2 throat, 3 tooth, y: how far in the throat
Metres of a man, y up, facing -z, the middle of the mouth at the origin.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import spsolve
import trimesh
import fit_story as fs
from glbio import Writer, load
from vishvarupa import _tube, rot

MOUTH = np.array([0, 1.6477, -.1435]); HINGE = np.array([0, 1.688, -.040]); GAPE = np.radians(37)
S = fs.smooth


def weld(P): return np.unique(P.round(5), axis=0, return_inverse=True)[1].ravel()


def spread(key, T, fixed, value):
    """Fixed vertices keep their value, the others settle between them along the skin; the lips only meet at their corners."""
    n = key.max() + 1; E = key[np.concatenate([T[:, :2], T[:, 1:], T[:, [2, 0]]])]; A = coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), (n, n)).tocsr(); A = ((A + A.T) > 0).astype(float); L = diags(np.asarray(A.sum(1)).ravel() + 1e-6) - A
    f = np.zeros(n, bool); v = np.zeros(n); f[key[fixed]] = True; v[key[fixed]] = value[fixed]; x = v.copy(); L = L.tocsr(); x[~f] = spsolve(L[~f][:, ~f].tocsc(), -L[~f][:, f] @ v[f]); return x[key]


def drop(P, w):
    """The jaw opens by w."""
    a = (GAPE * w)[:, None]; d = P - HINGE; c, s = np.cos(a), np.sin(a); y, z = d[:, 1:2], d[:, 2:3]
    return HINGE + np.concatenate([d[:, :1] * (1 + .10 * w[:, None]), y * c + z * s, z * c - y * s], 1) + [0, -.012, 0] * w[:, None]


def normals(P, T):
    f = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]); N = np.zeros_like(P); key = weld0; M = np.zeros((key.max() + 1, 3))
    for k in range(3): np.add.at(M, key[T[:, k]], f)
    N = M[key]; return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)


def main(src, out):
    global weld0
    j, B = load(src); objs = {o[0]: o for o in fs.gather(j, B)}; bones = [j["nodes"][n]["name"] for n in j["skins"][0]["joints"]]; parts = []
    _, P, N, C, MR, J, W, I, _ = objs["Body"]; jaw = (W * (J == bones.index("jaw"))).sum(1); I = I[(P[I][:, :, 1].min(1) > 1.46) & (np.abs(P[I][:, :, 0]).max(1) < .16)]
    u, r = np.unique(I, return_inverse=True); I = r.reshape(-1, 3); P, N, C, MR, jaw = P[u], N[u], C[u], MR[u], jaw[u]; weld0 = key = weld(P); x, y, z = P.T; ax = np.abs(x)
    chin = (jaw > .72) | ((y < 1.640) & (y > 1.598) & (z < -.125) & (ax < .022)); still = (y > 1.664) | (y < 1.565) | (z > -.028); w = np.clip(spread(key, I, chin | still, chin.astype(float)), 0, 1); w = S(.02, .92, w)
    Q = drop(P, w); lip = np.exp(-((ax / .030) ** 2)) * S(1.625, 1.650, y) * S(1.690, 1.655, y) * (z < -.10) * (1 - w)
    Q += np.stack([np.sign(x) * .008 * S(.012, .026, ax) * np.exp(-((y - 1.648) / .012) ** 2) * (z < -.09), .0065 * lip, -.003 * lip], 1)  # the upper lip draws back from the teeth
    front = S(-.085, -.105, z); brow = front * np.exp(-((y - 1.7475) / .011) ** 2); Q[:, 1] += brow * (-.0135 * np.exp(-((ax - .009) / .014) ** 2) + .0125 * np.exp(-((ax - .048) / .016) ** 2)); Q[:, 2] -= brow * .0045 * np.exp(-((ax - .016) / .018) ** 2)
    eye = np.stack([np.sign(x) * .031, np.full(len(x), 1.724), np.full(len(x), -.116)], 1); d = P - eye; g = np.exp(-(np.hypot(d[:, 0], d[:, 1]) / .017) ** 2) * front; Q[:, 1] += d[:, 1] * .62 * g; Q[:, 0] += d[:, 0] * .16 * g
    flare = np.exp(-((ax - .014) / .008) ** 2 - ((y - 1.675) / .009) ** 2) * front; Q[:, 0] += np.sign(x) * .004 * flare; Q[:, 1] += .003 * flare
    near = (z > -.1450) & (z < -.030) & (ax < .040) & (y > 1.598) & (y < 1.700); ray = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(P, I, process=False), scale_to_box=False)
    for way in ([0, 0, -1], [0, .5, -1], [0, -.5, -1]):  # inside is what has skin before it, whichever way one looks out
        k = np.nonzero(near)[0]; near[k] = ray.intersects_any(P[k] + np.array(way) * 1.5e-3, np.tile(np.array(way, float), (len(k), 1)))
    throat = near; deep = S(-.138, -.085, z) * throat
    kind = np.where(throat, 2.0, 0.0); C = C.copy(); C[throat] = np.array([.30, .03, .02]) * (1 - .6 * deep[throat, None]); print("throat", int(throat.sum()), "of", len(P))
    n0, n1 = normals(P, I), normals(Q, I); flip = np.sign((n0 * N).sum(1, keepdims=True)); parts.append([P, N, C, MR, Q, n1 * np.where(flip == 0, 1, flip), kind, deep, I, 1.0])
    for name, share in (("Gaze", .5), ("Kirita • lotus and flame", .30), ("Mayura", .22), ("Kundala", .5), ("Yamuna • curls", .34), ("Vaishnava tilak", 1.0)):
        _, p, n_, c, mr, _, _, i, _ = objs[name]; q = p.copy(); k = np.zeros(len(p))
        if name == "Gaze":
            e = np.stack([np.sign(p[:, 0]) * .031, np.full(len(p), 1.724), np.full(len(p), -.116)], 1); q = e + (p - e) * [1.10, 1.16, 1.14] + [0, 0, -.0008]; k[:] = 1
        elif name == "Vaishnava tilak": q[:, 2] -= .006 * np.exp(-((p[:, 1] - 1.7475) / .014) ** 2)
        parts.append([p, n_, c, mr, q, n_, k, 0 * k, i, share])
    # A wall of fire at the back.
    a_ = np.linspace(0, 2 * np.pi, 28, endpoint=False); rr = np.linspace(0, 1, 6); v = np.stack([(np.outer(rr, np.sin(a_)) * .036).ravel(), 1.612 + (np.outer(rr, np.cos(a_)) * .056).ravel(), -.070 - .030 * (rr[:, None] ** 2 * np.ones(28)).ravel()], 1); f = np.array([[i * 28 + k, i * 28 + (k + 1) % 28, i * 28 + 28 + k] for i in range(5) for k in range(28)] + [[i * 28 + (k + 1) % 28, i * 28 + 28 + (k + 1) % 28, i * 28 + 28 + k] for i in range(5) for k in range(28)]); z_ = np.tile([0, 0, -1.0], (len(v), 1))
    parts.append([np.tile([0, 1.65, -.07], (len(v), 1)), z_, np.tile([.3, .03, .02], (len(v), 1)), np.tile([0, .5], (len(v), 1)), v, z_, np.full(len(v), 2.0), np.repeat(1 - .5 * rr ** 2, 28), f, 1.0])
    gum = np.nonzero((y > 1.641) & (y < 1.6472) & (z > -.1430) & (z < -.1385) & (ax < .026) & (w > .2))[0]
    # Teeth: nothing while the mouth is shut.
    def tooth(cx, up, L, r, bend=0.0, out_=0.0):
        zf = -.1385 + 11.0 * cx * cx; a = np.array([cx, (1.6535 if up else 1.6405), zf]); s = -1 if up else 1; t = np.linspace(0, 1, 7); path = a + np.stack([np.sign(cx) * (bend * t ** 2), s * L * t, -out_ * np.sin(t * 2.2)], 1); v, f = _tube(path, r * np.sqrt(np.clip(1 - t ** 1.7, .0004, 1)) * [1, 1.05, 1, .95, .9, .85, .6], 8); g_ = gum[np.abs(x[gum] - cx).argmin()]; q = v if up else drop(v - a + [cx, P[g_, 1] - .002, P[g_, 2] + .0010], np.full(len(v), w[g_])); v0 = np.tile(a, (len(v), 1)); nn = v - path[np.repeat(np.arange(7), 8)]; nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9); c = np.tile([.86, .76, .56], (len(v), 1)) * (1 - .55 * np.repeat(1 - t, 8) ** 3)[:, None]
        parts.append([v0, nn, c, np.tile([0, .3], (len(v), 1)), q, nn, np.full(len(v), 3.0), np.zeros(len(v)), f, 1.0])
    for k in range(6):
        cx = .0021 + .0042 * k
        for s in (1, -1):
            if k == 3: tooth(s * cx, True, .0250, .0034, .0020, .005); tooth(s * (cx - .001), False, .0235, .0033, .003, .004)
            else: tooth(s * cx, True, .0075 - .0005 * k, .0021, 0, .0005); tooth(s * cx * .95, False, .0065 - .0004 * k, .0020)
    w_ = Writer(); w_.j.update(scene=0, scenes=[{"nodes": []}], nodes=[], meshes=[], materials=[{"name": "kala", "doubleSided": True}])
    for name, cut in (("kala", 1.0), ("kala_far", .30)):
        cols = [[] for _ in range(8)]; tri = []; off = 0
        for p, n_, c, mr, q, m, k, dp, i, share in parts:
            i = fs.thin(["x", p, n_, c, mr], i, int(len(i) * (share * cut if share < 1 else cut)) if len(i) > 200 else len(i)) if share < 1 or cut < 1 else i; u, r = np.unique(i, return_inverse=True)
            for col, a in zip(cols, (p[u] - MOUTH, n_[u], np.c_[fs.srgb(c[u]), np.ones(len(u))], mr[u], (q - p)[u], (m - n_)[u], np.c_[k, dp][u])): col.append(a)
            tri.append(r.reshape(-1, 3) + off); off += len(u)
        p, n_, c, mr, dq, dn, k = (np.concatenate(a) for a in cols[:7]); i = np.concatenate(tri); pr = w_.prim(p, n_, i, 0, mr); pr["attributes"]["COLOR_0"] = w_.add(np.clip(c, 0, 1).astype(np.float32), "VEC4", 34962); pr["attributes"]["TEXCOORD_1"] = w_.add(k.astype(np.float32), "VEC2", 34962); pr["targets"] = [{"POSITION": w_.add(dq.astype(np.float32), "VEC3", None, True), "NORMAL": w_.add(dn.astype(np.float32), "VEC3")}]
        w_.j["meshes"].append({"name": name, "primitives": [pr], "weights": [0.0], "extras": {"targetNames": ["wrath"]}}); w_.j["nodes"].append({"name": name, "mesh": len(w_.j["meshes"]) - 1}); w_.j["scenes"][0]["nodes"].append(len(w_.j["nodes"]) - 1); print(name, len(i), "triangles", p.min(0).round(3), p.max(0).round(3))
    w_.save(out); print(os.path.getsize(out) // 1024, "KB")


if __name__ == "__main__": main(sys.argv[1], sys.argv[2])
