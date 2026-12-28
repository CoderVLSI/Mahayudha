"""Small mesh kit for fitted armour, cloth and jewellery (numpy + mathutils BVH)."""
import math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

V3 = lambda *a: np.array(a, float)
UP, FWD, LAT = V3(0, 0, 1), V3(0, 1, 0), V3(1, 0, 0)


def unit(v):
    v = np.asarray(v, float); return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def lerp(a, b, t): return a + (b - a) * t
def smooth(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)
def curve(keys, t):
    k = np.array(keys, float); return np.interp(t, k[:, 0], k[:, 1])


def catmull(pts, n):
    P = np.array(pts, float); P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for t in np.linspace(0, len(P) - 3 - 1e-6, n):
        i = int(t); f = t - i; a, b, c, d = P[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def blur_grid(R, n=1, closed=True):
    for _ in range(n):
        p = np.pad(R, ((1, 1), (0, 0)), mode="edge")
        q = np.concatenate([R[:, -1:], R, R[:, :1]], 1) if closed else np.pad(R, ((0, 0), (1, 1)), mode="edge")
        R = .5 * R + .125 * (p[:-2] + p[2:] + q[:, :-2] + q[:, 2:])
    return R


class Builder:
    """Collects parts: vertices, faces, texture uvs (v down), skin weights, material name."""

    def __init__(self, human, extra_bones=()):
        self.h = human; self.parts = []; self.bones = list(human.bones) + list(extra_bones)
        self.bi = {b[0]: i for i, b in enumerate(self.bones)}; self.nb = len(self.bones)
        body = human.V[:13380]
        self.body_bvh = BVHTree.FromPolygons([tuple(v) for v in body], [tuple(int(i) for i in f) for f in human.F])
        self.kd = KDTree(len(body))
        for i, v in enumerate(body): self.kd.insert(v, i)
        self.kd.balance()
        self.bodyW = np.pad(human.W[:13380], ((0, 0), (0, self.nb - human.W.shape[1])))

    def pos(self, bone): return self.bones[self.bi[bone]][2].copy()
    def tail(self, bone): return self.bones[self.bi[bone]][3].copy()

    # --- weights ---
    def w_bones(self, n, **kw):
        W = np.zeros((n, self.nb))
        for k, v in kw.items(): W[:, self.bi[k.replace("__", ".")]] = v
        return W

    def w_body(self, P, k=6, mask=None):
        out = np.zeros((len(P), self.nb))
        for i, p in enumerate(P):
            for _, idx, d in self.kd.find_n(p, k): out[i] += self.bodyW[idx] / (d + .004) ** 2
        if mask is not None:
            keep = np.zeros(self.nb); keep[[self.bi[m] for m in mask]] = 1; out = out * keep + 1e-9 * keep
        return out / out.sum(1, keepdims=True)

    # --- casting ---
    def cast(self, o, d, maxd=1.0, bvh=None):
        d = unit(d); hit = (bvh or self.body_bvh).ray_cast(Vector(o), Vector(d), maxd)
        return (None, None) if hit[0] is None else (np.array(hit[0]), np.array(hit[1]))

    # --- parts ---
    def add(self, verts, faces, uv, mat, W=None, flat=False):
        verts = np.asarray(verts, float); self.parts.append(dict(v=verts, f=[tuple(int(i) for i in f) for f in faces], uv=np.asarray(uv, float), mat=mat, W=self.w_body(verts) if W is None else W, flat=flat))
        return self.parts[-1]

    def grid(self, P, mat, uv=None, W=None, flip=False, rep=(1, 1), thick=0.0, flat=False):
        """P[nv, nu, 3]; uv defaults to 0..1 times rep. thick > 0 gives a solid shell with rims."""
        P = np.asarray(P, float); nv, nu = P.shape[:2]
        if uv is None:
            u, v = np.meshgrid(np.linspace(0, rep[0], nu), np.linspace(0, rep[1], nv)); uv = np.stack([u, v], -1)
        idx = np.arange(nv * nu).reshape(nv, nu)
        q = np.stack([idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]], -1).reshape(-1, 4)
        if flip: q = q[:, ::-1]
        v = P.reshape(-1, 3); uvf = np.asarray(uv, float).reshape(-1, 2)
        if thick > 0:
            N = self.normals(v, q); inner = v - N * thick; n = len(v); f = [tuple(a) for a in q] + [tuple(a[::-1] + n) for a in q]
            edge = {}
            for a in q:
                for i in range(4):
                    e = (a[i], a[(i + 1) % 4]); k = tuple(sorted((tuple(np.round(v[e[0]], 5)), tuple(np.round(v[e[1]], 5)))))
                    edge.setdefault(k, []).append(e)
            f += [(e[0][1], e[0][0], e[0][0] + n, e[0][1] + n) for e in edge.values() if len(e) == 1 and np.linalg.norm(v[e[0][0]] - v[e[0][1]]) > 1e-6]
            if W is None: W = self.w_body(v)
            return self.add(np.vstack([v, inner]), f, np.vstack([uvf, uvf]), mat, np.vstack([W, W]), flat)
        return self.add(v, [tuple(a) for a in q], uvf, mat, W, flat)

    @staticmethod
    def normals(v, faces, weld=True):
        N = np.zeros_like(v)
        for f in faces:
            p = v[list(f)]; n = np.cross(p[2] - p[0], p[3 % len(p)] - p[1]) if len(f) == 4 else np.cross(p[1] - p[0], p[2] - p[0])
            for i in f: N[i] += n
        if weld:
            _, inv = np.unique(np.round(v, 5), axis=0, return_inverse=True); inv = inv.reshape(-1)
            S = np.zeros((inv.max() + 1, 3)); np.add.at(S, inv, N); N = S[inv]
        return unit(N)

    def tube(self, path, r, mat, n=8, W=None, closed=False, rep=(1, 1), flat_y=1.0, up=None):
        """Sweep a round (or flattened) section along a path. r may be per-point."""
        P = np.asarray(path, float)
        if closed: P = np.vstack([P, P[:1]])
        m = len(P); r = np.broadcast_to(np.asarray(r, float), (m,)); T = np.gradient(P, axis=0)
        if closed: T[0] = T[-1] = P[1] - P[-2]
        T = unit(T); ref = unit(np.cross(T[0], up if up is not None else (V3(0, 0, 1) if abs(T[0][2]) < .9 else V3(0, 1, 0)))); G = np.zeros((m, n + 1, 3))
        for i in range(m):
            ref = unit(ref - T[i] * ref.dot(T[i])) if up is None else unit(np.cross(T[i], up)); b = np.cross(T[i], ref)
            a = np.linspace(0, 2 * math.pi, n + 1)
            G[i] = P[i] + r[i] * (np.cos(a)[:, None] * ref + flat_y * np.sin(a)[:, None] * b)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        uv = np.stack(np.broadcast_arrays(np.linspace(0, rep[0], n + 1)[None], (L / max(L[-1], 1e-6) * rep[1])[:, None]), -1)
        Wg = None if W is None else (np.repeat(W, n + 1, 0) if len(W) == m else np.repeat(W[:1], m * (n + 1), 0))
        return self.grid(G, mat, uv, Wg, flip=True)

    def lathe(self, c, axis, prof, mat, n=32, W=None, rep=(4, 1), scale=(1, 1), xdir=None, mod=None):
        """Revolve profile [(radius, height)...]; mod(angle, k)->radius multiplier."""
        axis = unit(axis); x = unit(np.cross(axis, V3(0, 1, 0)) if abs(axis[1]) < .9 else V3(1, 0, 0)) if xdir is None else unit(xdir)
        y = np.cross(axis, x); a = np.linspace(0, 2 * math.pi, n + 1); pr = np.array(prof, float); G = np.zeros((len(pr), n + 1, 3))
        for i, (r, h) in enumerate(pr):
            rr = r * (np.array([mod(t, i) for t in a]) if mod else 1.0)
            G[i] = c + axis * h + (rr * np.cos(a) * scale[0])[:, None] * x + (rr * np.sin(a) * scale[1])[:, None] * y
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]); L = 1 - L / max(L[-1], 1e-6)
        uv = np.stack(np.broadcast_arrays(np.linspace(0, rep[0], n + 1)[None], L[:, None] * rep[1]), -1)
        return self.grid(G, mat, uv, None if W is None else np.repeat(W[:1], G.shape[0] * (n + 1), 0), flip=True)

    def ball(self, c, r, mat, W=None, n=6, scale=(1, 1, 1), frame=None):
        F = np.eye(3) if frame is None else np.asarray(frame); n = 5 if r < .006 else min(n, 8); th = np.linspace(0, math.pi, max(4, n // 2 + 1)); ph = np.linspace(0, 2 * math.pi, n + 1)
        L = np.stack([np.sin(th)[:, None] * np.cos(ph), np.sin(th)[:, None] * np.sin(ph), np.cos(th)[:, None] * np.ones(n + 1)], -1) * r * np.array(scale)
        return self.grid(c + L @ F, mat, None, None if W is None else np.repeat(W[:1], len(th) * (n + 1), 0))

    def petal(self, base, normal, up, w, h, mat, W, depth=.012, point=1.0, gem=None, n=5, m=7, curl=0.0, lobes=0):
        """Embossed leaf plate standing on `base`, facing `normal`."""
        normal, up = unit(normal), unit(up); side = np.cross(up, normal); G = np.zeros((m, n, 3))
        for i, t in enumerate(np.linspace(0, 1, m)):
            hw = w * .5 * max(0.0, math.sin(math.pi * (t * .86 + .14)) ** .75) * (1 - .25 * point * t) * (1 + (.10 * math.cos(t * math.pi * 2 * lobes) if lobes else 0))
            for j, s in enumerate(np.linspace(-1, 1, n)): G[i, j] = base + up * h * t + side * s * hw + normal * (depth * (1 - s * s) + curl * t * t)
        self.grid(G, mat, None, np.repeat(W[:1], m * n, 0), thick=.004, rep=(.5, .5), flip=True)
        rim = np.vstack([G[:, 0], G[::-1, -1]]) + normal * .001; self.tube(rim, .0032, "gold_plain", 3, np.repeat(W[:1], 1, 0))
        if gem: self.ball(base + up * h * .42 + normal * depth * 1.05, gem, "gem", W, 8, (.75, 1.25, .55), np.stack([side, up, normal]))
        return G

    # --- fitted surfaces ---
    def sleeve(self, p0, p1, z0, z1, off, mat, n=24, m=8, W=None, blur=2, rep=(2, 1), thick=0.0, ripple=None, clampx=None, maxr=.22, bvh=None, xdir=None, ret=False):
        """Tube hugging a limb between axis fractions z0..z1. off(t) metres, ripple(angle, t) extra radius."""
        ax = unit(p1 - p0); x = unit((V3(0, 1, 0) if xdir is None else xdir) - ax * (V3(0, 1, 0) if xdir is None else np.asarray(xdir)).dot(ax)); y = np.cross(ax, x)
        A = np.linspace(0, 2 * math.pi, n + 1)[:-1]; ts = np.linspace(0, 1, m); R = np.zeros((m, n))
        for i, t in enumerate(ts):
            c = lerp(p0, p1, lerp(z0, z1, t))
            for j, a in enumerate(A):
                h, _ = self.cast(c, math.cos(a) * x + math.sin(a) * y, maxr, bvh); R[i, j] = np.nan if h is None else np.linalg.norm(h - c)
            row = R[i]; R[i] = np.where(np.isnan(row), np.nanmedian(row) if not np.all(np.isnan(row)) else .08, row)
        R = blur_grid(R, blur); G = np.zeros((m, n + 1, 3))
        for i, t in enumerate(ts):
            c = lerp(p0, p1, lerp(z0, z1, t))
            for j in range(n + 1):
                a = A[j % n]; r = R[i, j % n] + (off(t) if callable(off) else off) + (ripple(a, t) if ripple else 0)
                G[i, j] = c + r * (math.cos(a) * x + math.sin(a) * y)
        if clampx is not None: G[..., 0] = np.maximum(G[..., 0], clampx[1]) if clampx[0] > 0 else np.minimum(G[..., 0], clampx[1])
        if ret: return G
        return self.grid(G, mat, None, W, rep=rep, thick=thick, flip=True)
