"""Fitted wardrobe for the heroes: everything is measured off the morphed body."""
import math
import numpy as np
from geo import *
from mathutils.bvhtree import BVHTree

PI = math.pi


def rng_n(rng, L): return np.repeat(rng.normal(0, .12, (1, 1, 3)), L + 1, 0)


class Outfit(Builder):
    def __init__(self, human, spec, extra):
        super().__init__(human, extra); self.s = spec; self.rng = np.random.default_rng(7)
        self.zs = self.pos("upperarm.L")[2]; self.sx = abs(self.pos("upperarm.L")[0]); self.zw = self.pos("spine1")[2] + .07
        self.head_c = self.pos("head"); self.k = human.V[:13380, 2].max() / 1.82
        self.eye = human.joint("eye.L____head"); self.mouth = human.joint("oris05____head"); self.chin = human.joint("jaw____tail")
        self._torso()

    # ---------------------------------------------------------------- torso surface
    def _torso(self, nv=26, nu=44):
        z0, z1 = self.zw - .02, self.zs - .115; lim = self.sx * .90; R = np.zeros((nv, nu)); O = np.zeros((nv, 3)); D = np.zeros((nv, nu, 3))
        for i, s in enumerate(np.linspace(1, 0, nv)):
            z = lerp(z0, z1, min(1, s / .62)); el = math.radians(66) * max(0, (s - .62) / .38) ** 1.0
            f, _ = self.cast(V3(0, .02, z), FWD); b, _ = self.cast(V3(0, .02, z), -FWD); yc = .5 * (f[1] + b[1]) if f is not None and b is not None else 0
            O[i] = V3(0, yc, z)
            for j in range(nu):
                a = -PI + 2 * PI * j / nu; d = V3(math.sin(a) * math.cos(el), math.cos(a) * math.cos(el), math.sin(el)); D[i, j] = d
                h, _ = self.cast(O[i], d, .6); r = np.linalg.norm(h - O[i]) if h is not None else .5
                if abs(d[0]) > 1e-4: r = min(r, lim / abs(d[0]))
                R[i, j] = r
        self.tR, self.tO, self.tD = blur_grid(R, 5 if self.s['torso'] == 'tunic' else 14), O, D; self.tn = (nv, nu)
        P = self.torso_grid(.0); self.torso_bvh = self._bvh(P)

    @staticmethod
    def _bvh(P):
        nv, nu = P.shape[:2]; i = np.arange(nv * nu).reshape(nv, nu)
        q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
        return BVHTree.FromPolygons([tuple(p) for p in P.reshape(-1, 3)], [tuple(int(k) for k in f) for f in q])

    def torso_grid(self, off, relief=None):
        nv, nu = self.tn; P = np.zeros((nv, nu + 1, 3))
        for i in range(nv):
            for j in range(nu + 1):
                o = off(i / (nv - 1), -PI + 2 * PI * j / nu) if callable(off) else off
                P[i, j] = self.tO[i] + self.tD[i, j % nu] * (self.tR[i, j % nu] + o)
        return P

    def torso_uv(self, rep=None):
        nv, nu = self.tn; uv = np.zeros((nv, nu + 1, 2))
        for i in range(nv):
            for j in range(nu + 1):
                a = -180 + 360 * j / nu
                if rep: uv[i, j] = ((a / 360 + .5) * rep[0], i / (nv - 1) * rep[1])
                else: uv[i, j] = (.5 + a / 180 if abs(a) <= 90 else .5 + (180 - abs(a)) / 180 * (1 if a > 0 else -1), i / (nv - 1))
        return uv

    def on_torso(self, p, off):
        """Push a point out onto the armour surface."""
        z = min(max(p[2], self.tO[-1][2]), self.zs - .10); o = V3(0, np.interp(z, self.tO[::-1, 2], self.tO[::-1, 1]), z)
        h, _ = self.cast(o, p - o, .7, self.torso_bvh); d = unit(p - o)
        return p if h is None else h + d * off

    W_TORSO = ["hips", "spine1", "spine2", "spine3"]

    def torso(self):
        kind = self.s["torso"]; nv, nu = self.tn; base = .012 if kind == "cuirass" else .006
        def off(v, a):
            o = base + .010 * smooth((v - .90) / .1)
            if kind == "tunic": o += .0035 * math.sin(a * 9 + v * 7) * smooth(v * 2)
            else: o += .012 * smooth((.06 - v) / .06)
            return o
        P = self.torso_grid(off); W = self.w_body(P.reshape(-1, 3), 8, self.W_TORSO)
        self.grid(P, "cuirass" if kind == "cuirass" else "cloth", self.torso_uv(None if kind == "cuirass" else (5, 2.4)), W, flip=True, thick=.006 if kind == "cuirass" else 0)
        self.tube(P[0, :-1] + UP * .002, .0065, "gold_plain", 4, self.w_body(P[0, :-1], 6, self.W_TORSO + ["neck"]).mean(0, keepdims=True).repeat(1, 0), closed=True)
        if kind == "cuirass":  # pteruges: articulated lamellar skirt
            self.skirt(.985, "lamellar")

    def skirt(self, _z, mat):
        n = 12; ring = self.waist_ring(self.zw + .005, .022, 48)
        for k in range(n):
            a0 = 2 * PI * k / n; row = []
            for v in np.linspace(0, 1, 6):
                r = []
                for u in np.linspace(-.5, .5, 5):
                    j = (a0 + u * 2 * PI / n * 1.06) / (2 * PI) * 48; p = self.ring_at(ring, j); out = unit(V3(p[0], p[1] - ring[:, 1].mean(), 0))
                    w = 1 - .18 * v if abs(u) > .4 else 1
                    r.append(p + out * (.006 + .050 * v * (.6 + .4 * abs(out[0])) + .006 * (1 - (2 * u) ** 2)) - UP * (.17 + .025 * (1 - 4 * u * u)) * v)
                row.append(r)
            G = np.array(row); P = G.reshape(-1, 3); side = "L" if P[:, 0].mean() < 0 else "R"; c = min(1, abs(P[:, 0].mean()) / .09)
            W = np.zeros((len(P), self.nb)); vv = np.repeat(np.linspace(0, 1, 6), 5); fr = .5 if P[:, 1].mean() > -.02 else .28
            t = vv * fr * c; W[:, self.bi["thigh." + side]] = t; W[:, self.bi["hips"]] = 1 - t
            self.grid(G, mat, None, W, rep=(.5, .55), flip=True, thick=.004)
            self.tube(np.vstack([G[:, 0], G[-1, 1:-1], G[::-1, -1]]), .0035, "gold_plain", 4, np.vstack([W[::5], W[-4:-1], W[4::5][::-1]]))

    def waist_ring(self, z, off, n):
        c = V3(0, np.interp(z, self.tO[::-1, 2], self.tO[::-1, 1]), z); R = []
        for j in range(n):
            a = 2 * PI * j / n; h, _ = self.cast(c, V3(math.sin(a), math.cos(a), 0), .4); R.append(np.linalg.norm(h - c) if h is not None else .16)
        R = blur_grid(np.array([R]), 4)[0] + off
        return np.array([c + R[j] * V3(math.sin(2 * PI * j / n), math.cos(2 * PI * j / n), 0) for j in range(n)])

    @staticmethod
    def ring_at(ring, j):
        n = len(ring); i = int(math.floor(j)); f = j - i; return lerp(ring[i % n], ring[(i + 1) % n], f)

    def belt(self):
        n = 56; z = self.zw; rows = []
        for v in np.linspace(0, 1, 5): rows.append(self.waist_ring(z + .035 - .075 * v, .030 + .005 * math.sin(PI * v), n))
        G = np.array(rows); G = np.concatenate([G, G[:, :1]], 1); W = self.w_bones(G.shape[0] * G.shape[1], hips=.55, spine1=.45)
        self.grid(G, "gold_border", None, W, rep=(4, 1), flip=True, thick=.006); w1 = W[:1]
        for r in (G[0], G[-1]): self.tube(r[:-1], .0055, "gold_plain", 4, w1, closed=True)
        f = G[2, 0] + V3(0, .012, 0); self.lathe(f, FWD, [(.044, 0), (.044, .006), (.036, .012), (.030, .010), (.014, .018), (.0, .020)], "gold_filigree", 20, w1, (1, 1))
        for k in range(10): self.ball(f + V3(math.sin(k * PI / 5) * .040, .010, math.cos(k * PI / 5) * .040), .0045, "gold_plain", w1, 5)
        self.ball(f + V3(0, .016, 0), .013, "gem", w1, 10, (1, 1.2, .6), np.stack([LAT, UP, FWD]))

    # ---------------------------------------------------------------- lower body
    def dhoti(self):
        for sx, s in ((-1, "L"), (1, "R")):
            hip, knee, ank = self.pos("thigh." + s), self.pos("shin." + s), self.pos("foot." + s); m, n = 18, 36; rows = []
            path = catmull([hip + V3(0, 0, .02), lerp(hip, knee, .5), knee, lerp(knee, ank, .45), lerp(knee, ank, .70)], m)
            for i, c in enumerate(path):
                t = i / (m - 1); T = unit(path[min(i + 1, m - 1)] - path[max(i - 1, 0)]); x = unit(FWD - T * FWD.dot(T)); y = np.cross(T, x); R = []
                for j in range(n):
                    a = 2 * PI * j / n; h, _ = self.cast(c, math.cos(a) * x + math.sin(a) * y, .16); R.append(np.linalg.norm(h - c) if h is not None else .13)
                R = blur_grid(np.array([R]), 3)[0]; loose = curve([(0, .012), (.25, .020), (.55, .030), (.82, .034), (.94, .020), (1, .008)], t)
                pl = .021 * smooth(t * 3) * (1 - smooth((t - .93) / .07) * .7); row = []
                for j in range(n + 1):
                    a = 2 * PI * (j % n) / n; q = abs(math.sin(a * 6 + 1.7 * math.sin(t * 2.6 + sx) + t * 1.5)) ** .7
                    p = c + (R[j % n] + loose + pl * (q - .4)) * (math.cos(a) * x + math.sin(a) * y); p[2] -= .020 * loose / .04 * math.sin(a * 2 + 3 * t) * t
                    lim = .004; p[0] = min(p[0], -lim) if sx < 0 else max(p[0], lim); row.append(p)
                rows.append(row)
            G = np.array(rows); W = self.w_body(G.reshape(-1, 3), 8, ["hips", "thigh." + s, "shin." + s])
            uv = np.stack(np.meshgrid(np.linspace(0, 3, n + 1), np.linspace(0, 3.2, m)), -1); self.grid(G, "cloth2", uv, W, flip=True)
            e = G[-3:]; We = W.reshape(m, n + 1, -1)[-3:].reshape(-1, self.nb); N = self.normals(e.reshape(-1, 3), [(0, 1, 2, 3)]) * 0
            c = e[:, :-1].mean(1, keepdims=True); self.grid(e + unit((e - c) * V3(1, 1, 0)) * .006, "gold_border", np.stack(np.meshgrid(np.linspace(0, 3, n + 1), np.linspace(0, 1, 3)), -1), We, flip=True)  # cuff
        # hip wrap
        rows = [self.waist_ring(z, o, 48) for z, o in ((self.zw + .01, .016), (self.zw - .05, .022), (self.zw - .11, .028), (self.zw - .165, .030))]; G = np.array(rows)
        for i in range(4):
            for j in range(48): G[i, j] += unit(V3(G[i, j, 0], G[i, j, 1], 0)) * .004 * math.sin(j * 2 * PI / 48 * 12 + i * .8)
        G = np.concatenate([G, G[:, :1]], 1); P = G.reshape(-1, 3); self.grid(G, "cloth2", None, self.w_body(P, 8, ["hips", "thigh.L", "thigh.R"]), rep=(6, 1), flip=True)

    def panel(self, chain, mat, x0, y0, w0, w1, L, folds, z=None, cols=13, rowsn=14, back=False):
        """Hanging pleated cloth panel skinned to a bone chain."""
        z = self.zw - .01 if z is None else z; G = np.zeros((rowsn, cols, 3)); W = np.zeros((rowsn * cols, self.nb)); nb = 3; sg = -1 if back else 1
        for i, v in enumerate(np.linspace(0, 1, rowsn)):
            for j, u in enumerate(np.linspace(-1, 1, cols)):
                G[i, j] = V3(x0 + u * lerp(w0, w1, v ** .8) * .5, y0 + sg * (.012 + .022 * v + .012 * (.35 + v) * math.sin(u * PI * folds)), z - L * v - .04 * v * (1 - abs(u)))
                f = v * nb; b = min(nb - 1, int(f)); t = f - b; k = i * cols + j; hi = smooth(t * .9 + .1)
                prev = "hips" if b == 0 else f"{chain}_{b-1}"; W[k, self.bi[prev]] += 1 - hi; W[k, self.bi[f"{chain}_{b}"]] += hi
        self.grid(G, mat, None, W, rep=(1.4, 2.0), flip=not back, thick=.003); n = 3
        for g, rep in ((G[:, :2], 1), (G[:, -2:], 1)): pass
        e = G[-3:] + V3(0, sg * .004, 0); self.grid(e, "gold_border", None, W.reshape(rowsn, cols, -1)[-3:].reshape(-1, self.nb), rep=(1.2, 1), flip=not back)

    # ---------------------------------------------------------------- arms / legs
    def bracers(self):
        for s in "LR":
            e, w = self.pos("forearm." + s), self.pos("hand." + s); X = unit(np.cross(w - e, UP))
            self.sleeve(e, w, .36, .93, lambda t: .006 + .006 * abs(t - .5) * 2, "gold_filigree", 24, 8, None, 3, (2, 1.2), .004, maxr=.09)
            for a, r in ((.36, .0055), (.93, .005), (.80, .0035), (.49, .0035)):
                R = self.sleeve(e, w, a, a + .01, .012, "", 24, 2, blur=2, maxr=.09, ret=True)[0]; self.tube(R[:-1], r, "gold_plain", 4, self.w_body(R[:1], 8), closed=True)
            sh = self.pos("upperarm." + s); self.sleeve(sh, e, .56, .72, lambda t: .005 + .003 * math.sin(PI * t), "gold_border", 28, 5, None, 3, (3, 1), .004, maxr=.12)
            for a in (.56, .72):
                R = self.sleeve(sh, e, a, a + .01, .008, "", 28, 2, blur=2, maxr=.12, ret=True)[0]; self.tube(R[:-1], .005, "gold_plain", 4, self.w_body(R[:1], 8), closed=True)
            R = self.sleeve(sh, e, .60, .61, .007, "", 28, 2, blur=2, maxr=.12, ret=True)[0]; o = unit(R[:-1].mean(0) * 0 + V3(-1 if s == "L" else 1, .25, .35)); j = int(np.argmax((R[:-1] - R[:-1].mean(0)) @ o))
            nrm = unit(R[j] - R[:-1].mean(0)); up = unit(sh - e); self.petal(R[j] - up * .026, nrm, up, .062, .085, "gold_filigree", self.w_body(R[j:j + 1], 8), gem=.009)

    def sleeves(self):
        for s in "LR":
            sh, e = self.pos("upperarm." + s), self.pos("forearm." + s)
            G = self.sleeve(sh, e, -.02, .62, lambda t: .008 + .016 * t, "cloth", 30, 9, None, 3, (3, 1.3), .003, ripple=lambda a, t: .004 * t * math.sin(a * 7))
            R = self.sleeve(sh, e, .555, .625, .027, "gold_border", 30, 3, None, 3, (3, 1), .002)

    def greaves(self):
        for s in "LR":
            k, a = self.pos("shin." + s), self.pos("foot." + s)
            self.sleeve(k, a, .66, .97, lambda t: .008 + .007 * abs(t - .5) * 2, "gold_filigree", 26, 7, None, 3, (2, 1), .004, maxr=.10)
            for f, r in ((.66, .006), (.97, .006)):
                R = self.sleeve(k, a, f, f + .01, .014, "", 26, 2, blur=3, maxr=.10, ret=True)[0]; self.tube(R[:-1], r, "gold_plain", 4, self.w_body(R[:1], 8), closed=True)
            # sandal
            V = self.h.V[:13380]; sel = (V[:, 2] < .075 * self.k) & (V[:, 0] * (-1 if s == "L" else 1) > 0); F = V[sel]; c = F.mean(0); H = []
            for i in range(28):
                th = 2 * PI * i / 28; d = V3(math.cos(th), math.sin(th), 0); H.append(F[np.argmax((F - c) @ d)] + d * .007)
            H = np.array(H); H = np.vstack([H, H[:1]]); H = .5 * H + .25 * np.roll(H, 1, 0) + .25 * np.roll(H, -1, 0); H[-1] = H[0]
            top = H.copy(); top[:, 2] = .004; bot = H.copy(); bot[:, 2] = -.014; mid = np.repeat(top.mean(0, keepdims=True), 29, 0); midb = mid.copy(); midb[:, 2] = -.014
            G = np.array([mid, top, bot, midb]); self.grid(G, "leather", None, self.w_body(np.where(True, G.reshape(-1, 3) + V3(0, 0, .02), 0), 6, ["foot." + s, "toe." + s]), rep=(4, 1), flip=False)
            toe = self.pos("toe." + s); ft = self.pos("foot." + s)
            for t, w in ((.42, .012), (.80, .012)):
                self.sleeve(ft + V3(0, 0, -.03), toe + V3(0, .02, 0), t, t + w * 8, .004, "leather", 20, 3, None, 1, (2, .3), .002, maxr=.09, xdir=UP)

    # ---------------------------------------------------------------- shoulders
    def pauldrons(self):
        n = self.s.get("pauldron", 2)
        for sx, s in ((-1, "L"), (1, "R")):
            sh = self.pos("upperarm." + s); L = V3(sx, 0, 0); ex = self.pos("forearm." + s); C = sh + V3(-sx * .020, -.004, -.018)
            lames = [(112, 4, .118, .030, .45), (38, -26, .110, .026, .80), (6, -50, .104, .022, .95)][:n]
            for li, (p0, p1, r, flare, wa) in enumerate(reversed(lames)):
                li = n - 1 - li; m, k = 10, 17; G = np.zeros((m, k, 3)); ry = .112 - .004 * li
                for i, t in enumerate(np.linspace(0, 1, m)):
                    ph = math.radians(lerp(p0, p1, t)); rr = r * self.k + flare * t ** 2.2 + .012 * smooth((.18 - t) / .18)
                    for j, u in enumerate(np.linspace(-1, 1, k)):
                        th = u * math.radians(76 - 6 * t); tip = .020 * t ** 3 * (1 - abs(u)) ** 1.5
                        d = math.cos(th) * (math.cos(ph) * L + math.sin(ph) * UP); G[i, j] = C + (rr + tip) * d + (ry * self.k + flare * .5 * t * t) * math.sin(th) * FWD - UP * .012 * li
                P = G.reshape(-1, 3); W = np.zeros((len(P), self.nb)); W[:, self.bi["upperarm." + s]] = wa; W[:, self.bi["clavicle." + s]] = 1 - wa
                fl = sx < 0; self.grid(G, "gold_filigree", None, W, rep=(1.5, 1.0), flip=fl, thick=.006)
                edge = np.vstack([G[-1, :], G[::-1, -1][1:], G[0, ::-1][1:], G[1:-1, 0]]); self.tube(edge, .0055, "gold_plain", 4, W[:1], closed=True)
                for u in range(2, k - 1, 3): self.ball(G[-2, u] + unit(G[-2, u] - C) * .003, .0055, "gold_plain", W[:1], 6)
            if self.s.get("clasp"):
                p = self.on_torso(V3(sx * .115, .2, sh[2] - .010), .022); d = unit(V3(sx * .25, 1, .2)); W = self.w_bones(1, spine3=1.0)
                self.lathe(p, d, [(.036, 0), (.036, .006), (.029, .011), (.024, .007), (.017, .014), (0, .019)], "gold_plain", 20, W, (1, 1))
                for q in range(12): self.ball(p + d * .009 + (math.cos(q * PI / 6) * unit(np.cross(d, UP)) + math.sin(q * PI / 6) * UP) * .032, .0036, "gold_plain", W, 6)

    # ---------------------------------------------------------------- draped cloth
    def band(self, ctrl, width, mat, off, n=60, k=9, folds=0, rep=(1, 6), border=True, closed=True, maskW=None):
        """Ribbon draped over the torso along control points, re-projected onto the armour."""
        path = catmull(ctrl, n); T = unit(np.gradient(path, axis=0)); G = np.zeros((n, k, 3))
        for i, p in enumerate(path):
            q = self.on_torso(p, off); o = V3(0, np.interp(p[2], self.tO[::-1, 2], self.tO[::-1, 1]), min(p[2], self.zs - .10)); N = unit(q - o); S = unit(np.cross(N, T[i])); w = width(i / (n - 1)) if callable(width) else width
            for j, u in enumerate(np.linspace(-.5, .5, k)):
                f = .013 * abs(math.sin((u + .5) * PI * folds + .6 * math.sin(i * .15))) if folds else 0
                G[i, j] = self.on_torso(p + S * u * w, off + f)
        G = np.stack([.25 * np.roll(G, 1, 0) + .5 * G + .25 * np.roll(G, -1, 0) if closed else G][0:1])[0]
        if not closed: pass
        W = self.w_body(G.reshape(-1, 3), 8, self.W_TORSO + ["neck"]); self.grid(G, mat, None, W, rep=rep, thick=0 if mat == "cloth" else .003); Wg = W.reshape(n, k, -1)
        if border:
            for j in (0, k - 1): self.tube(G[:, j], .0042, "gold_plain", 4, Wg[:, j])
        return G, Wg

    def loop(self, zl, zr, xl=.10, xr=-.165, d=0):
        """Closed loop: over the left shoulder, down across to the right hip."""
        z = self.zs; m = .5 * (zl + zr)
        return [V3(-xl, -.02, z + .06), V3(-xl * .8, .16, z - .06), V3(0.0, .19, m + .0), V3(.115, .15, zr + .05), V3(.175, .0, zr), V3(.115, -.15, zr + .05), V3(0, -.17, m + .02), V3(-xl * .8, -.15, z - .04), V3(-xl, -.02, z + .06)]

    def drapes(self):
        s = self.s; zr = self.zw + .02
        if s.get("shawl"): self.band(self.loop(self.zs, zr, .095), .175, "cloth", .020, 64, 13, 4, (1.2, 8))
        elif s["torso"] == "tunic": self.band(self.loop(self.zs, zr, .10), .15, "cloth", .012, 64, 11, 4, (1.0, 8))
        if s.get("cross_belt"):
            if s["cross_belt"] == "x":
                G, W = self.band(self.loop(self.zs, zr, .09), .046, "leather", .022, 64, 5, 0, (1, 10))
                for i in range(8, 26, 3): self.ball(G[i, 2], .0062, "gold_plain", W[i, 2][None], 8)
            P = self.loop(self.zs, zr, .09); P = [V3(-p[0], p[1], p[2]) for p in P]; G, W = self.band(P, .052, "gold_border" if s["torso"] == "tunic" else "leather", .032 if s.get("shawl") else .026, 64, 5, 0, (1, 10))
            for i in (12, 17, 22): self.lathe(G[i, 2], unit(V3(G[i, 2][0] * .6, 1, .1)), [(.019, 0), (.019, .005), (.013, .008), (0, .012)], "gold_plain", 12, W[i, 2][None], (1, 1)); self.ball(G[i, 2] + V3(0, .011, 0), .009, "gem", W[i, 2][None], 8)
        if s.get("mantle"):
            m, n = 9, 44; G = np.zeros((m, n + 1, 3))
            for j in range(n + 1):
                a = -PI + 2 * PI * j / n; fr = .5 + .5 * math.cos(a)
                for i, t in enumerate(np.linspace(0, 1, m)):
                    r0 = .078; r1 = .19 + .03 * abs(math.sin(a)); zt = self.zs + .085 - .035 * fr; zb = self.zs - .015 - .12 * fr ** 2 - .05 * (1 - fr)
                    r = lerp(r0, r1, t ** .8); p = V3(math.sin(a) * r * 1.02, .01 + math.cos(a) * r * .82, lerp(zt, zb, t ** 1.25) + .012 * math.sin(t * PI * 3.2 + a * 1.5) * (1 - .3 * t)); G[i, j] = p
                    if t > .25:
                        o = V3(0, .0, self.zs - .12); h, _ = self.cast(o, p - o, .6, self.torso_bvh); d = np.linalg.norm(p - o)
                        if h is not None: G[i, j] = o + unit(p - o) * max(d, np.linalg.norm(h - o) + .024 + .008 * math.sin(a * 7 + t * 5) + .012 * t)
            W = self.w_body(G.reshape(-1, 3), 8, ["spine3", "neck", "spine2"]); self.grid(G, "cloth", None, W, rep=(5, 1), thick=.004, flip=True); Wg = W.reshape(m, n + 1, -1); self.tube(G[-1, :-1], .005, "gold_plain", 4, W[-2:-1], closed=True)

    def cape(self):
        cols, rows = 25, 20; G = np.zeros((rows, cols, 3)); W = np.zeros((rows * cols, self.nb)); zt = self.zs + .055; L = zt - .20
        for i, v in enumerate(np.linspace(0, 1, rows)):
            for j, u in enumerate(np.linspace(-1, 1, cols)):
                w = lerp(.165, .36, v ** .85); a = u * lerp(.55, .95, v); fold = (.004 + .024 * v) * math.cos(u * PI * 5.5)
                p = V3(math.sin(a) / math.sin(lerp(.55, .95, v)) * w, -.135 - .075 * smooth(v * 3) + .09 * u * u * (1 - .4 * v) - .055 * v + fold, zt - L * v - .015 * (1 - u * u) * (1 - v))
                if v < .25: p = np.where(np.arange(3) == 1, min(p[1], self.on_torso(V3(p[0], -.2, min(p[2], self.zs - .02)), .03)[1] - .008 if abs(p[0]) < .15 else p[1]), p)
                G[i, j] = p; k = i * cols + j; c = (u + 1); ci = min(1, int(c)); cf = c - ci; f = v * 4; b = min(3, int(f)); h = smooth(f - b)
                for cc, wc in ((ci, 1 - cf), (ci + 1, cf)):
                    prev = "spine3" if b == 0 else f"cape{cc}_{b-1}"; W[k, self.bi[prev]] += wc * (1 - h); W[k, self.bi[f"cape{cc}_{b}"]] += wc * h
        self.grid(G, "cape", None, W, rep=(4, 5), flip=False); Wg = W.reshape(rows, cols, -1)
        off = V3(0, -.003, 0); self.grid(G[-3:] + off, "gold_border", None, Wg[-3:].reshape(-1, self.nb), rep=(4, 1), flip=False)
        for j in (0, cols - 1): self.tube(G[:, j], .0045, "gold_plain", 4, Wg[:, j])
        for sx, s in ((-1, "L"), (1, "R")):  # cloth running over the shoulder to the clasp
            path = catmull([G[0, 3 if sx < 0 else cols - 4] + V3(0, 0, -.03), V3(sx * .115, -.06, self.zs + .075), V3(sx * .115, .04, self.zs + .072), self.on_torso(V3(sx * .112, .2, self.zs - .012), .016)], 14); P = np.zeros((14, 9, 3))
            for i, p in enumerate(path):
                for j, u in enumerate(np.linspace(-.5, .5, 9)): P[i, j] = p + V3(u * lerp(.13, .055, (i / 13) ** 2), 0, .006 * math.cos(u * PI * 6) - .05 * u * u)
            for i in range(5, 14):
                for j in range(9): P[i, j] = self.on_torso(P[i, j], .026 + .006 * math.cos((j / 8 - .5) * PI * 6))
            self.grid(P, "cape", None, self.w_bones(126, spine3=.8, **{"clavicle__" + s: .2}), rep=(1, 2), thick=.003, flip=True)

    # ---------------------------------------------------------------- jewellery
    def strand(self, w, z0, drop, r, mat, off=.03, n=46, gem=False):
        W = self.w_bones(1, spine3=1.0); pts = []
        for t in np.linspace(-1, 1, 200):
            x = w * math.sin(t * PI / 2) * (1 - .15 * abs(t)); z = z0 - drop * math.cos(t * PI / 2) ** .8; p = V3(x, .22 if abs(t) < .85 else .12, z); pts.append(self.on_torso(p, off))
        pts = np.array(pts); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]); m = max(8, int(L[-1] / (r * 2.05)))
        for q in np.linspace(0, L[-1], m): self.ball(np.array([np.interp(q, L, pts[:, c]) for c in range(3)]), r, mat, W, 6)
        c = pts[100]; self.lathe(c - UP * .012, V3(0, 1, .1), [(.017, 0), (.017, .005), (.011, .009), (0, .012)], "gold_plain", 14, W, (1, 1)); self.ball(c - UP * .012 + V3(0, .010, 0), .009, "gem", W, 8)

    def collar(self):
        W = self.w_bones(1, spine3=.75, neck=.25); n = 40; m = 5; G = np.zeros((m, n + 1, 3)); neck = self.pos("neck")
        for j in range(n + 1):
            a = -PI + 2 * PI * j / n; fr = .5 + .5 * math.cos(a)
            for i, t in enumerate(np.linspace(0, 1, m)):
                r = lerp(.082, .135 + .012 * fr, t); G[i, j] = V3(math.sin(a) * r, .008 + math.cos(a) * r * .86, neck[2] - .010 - .062 * t ** 1.2 - .055 * fr * t ** .8 - .012 * fr)
                o = V3(0, 0, self.zs - .12); h, _ = self.cast(o, G[i, j] - o, .5, self.torso_bvh)
                if h is not None: G[i, j] = o + unit(G[i, j] - o) * max(np.linalg.norm(G[i, j] - o), np.linalg.norm(h - o) + (.036 if self.s['torso'] == 'tunic' else .018))
                ax = V3(0, .012, min(G[i, j][2], neck[2] - .012)); d = V3(G[i, j][0], G[i, j][1] - .012, 0); b, _ = self.cast(ax, d, .16)
                if b is not None and t < .75: q = np.linalg.norm(b - ax) + .008; dl = np.linalg.norm(d); G[i, j][:2] = ax[:2] + d[:2] / dl * max(dl, q)
        self.grid(G, "gold_border", None, np.repeat(W, m * (n + 1), 0), rep=(4, 1), flip=True, thick=.004)
        for i in (0, -1): self.tube(G[i, :-1], .0045, "gold_plain", 4, W, closed=True)
        for j in range(n // 2 - 9, n // 2 + 10):
            p = G[-1, j]; o = unit(p - V3(0, 0, p[2])); self.ball(p + o * .004 - UP * .014, .0052, "gem" if j % 2 == 0 else "gold_plain", W, 6, (1, 1, 1.7))

    def earrings(self):
        k = self.s.get("earring"); V = self.h.V[:13380]
        if not k: return
        for sx in (-1, 1):
            z = self.mouth[2] + .024; E = V[(np.abs(V[:, 2] - z) < .012) & (V[:, 0] * sx > .05) & (V[:, 1] > -.02) & (V[:, 1] < .09)]
            p = E[np.argmax(E[:, 0] * sx)] + V3(sx * .003, .004, -.010); W = self.w_bones(1, head=1.0); d = V3(sx, .35, 0)
            if k == "sun":
                c = p - UP * .026; self.lathe(c - unit(d) * .003, d, [(.013, 0), (.013, .004), (.006, .007), (0, .008)], "gold_plain", 14, W, (1, 1)); x = unit(np.cross(UP, d))
                for q in range(12):
                    a = q * PI / 6; o = math.cos(a) * x + math.sin(a) * UP; self.tube([c + o * .011, c + o * .025], [.0042, .0006], "gold_plain", 4, W)
                self.ball(p, .004, "gold_plain", W, 6)
            elif k == "drop":
                self.lathe(p - UP * .012, d, [(.010, 0), (.010, .003), (.005, .006), (0, .007)], "gold_plain", 12, W, (1, 1)); self.ball(p - UP * .012 + unit(d) * .006, .0055, "gem", W, 8)
                for q, r in ((.026, .004), (.034, .0055), (.044, .004)): self.ball(p - UP * q, r, "gold_plain", W, 6)
            else:
                a = np.linspace(0, 2 * PI, 17)[:-1]; self.tube(np.array([p - UP * .012 + (math.cos(t) * UP + math.sin(t) * FWD) * .013 for t in a]), .0026, "gold_plain", 4, W, closed=True)

    # ---------------------------------------------------------------- head gear
    def head_ring(self, z, off, n=48, tilt=0.0):
        c = V3(0, .5 * (self.h.V[:13380][self.h.V[:13380, 2] > self.eye[2]][:, 1].max() + self.h.V[:13380][self.h.V[:13380, 2] > self.eye[2]][:, 1].min()), z); P = []; R = []
        for j in range(n):
            a = 2 * PI * j / n; h, _ = self.cast(c, V3(math.sin(a), math.cos(a), tilt * math.cos(a)), .25); R.append(np.linalg.norm(h - c) if h is not None else .09)
        R = blur_grid(np.array([R]), 4)[0] + off
        return c, np.array([c + R[j] * V3(math.sin(2 * PI * j / n), math.cos(2 * PI * j / n), tilt * math.cos(2 * PI * j / n)) for j in range(n)])

    def crown(self):
        k = self.s.get("crown"); W = self.w_bones(1, head=1.0)
        if not k: return
        if k == "mani": return self.mani(W)
        zb = self.eye[2] + .052; hs = .017 if k == "mukut" else .020; n = 48; tilt = .10; rows = []
        H = [(0, 0), (.004, .010), (.004, .040), (.0, .050)] if k == "tiara" else [(0, 0), (.004, .010), (.004, .038), (.0, .046)]
        c, base = self.head_ring(zb, hs, n, tilt)
        for o, h in H: rows.append(base + unit(base - c) * o + UP * h)
        G = np.array(rows); G = np.concatenate([G, G[:, :1]], 1); self.grid(G, "gold_border", None, np.repeat(W, G.shape[0] * (n + 1), 0), rep=(5, 1), thick=.004)
        for r in (G[0], G[-1]): self.tube(r[:-1], .0045, "gold_plain", 4, W, closed=True)
        def at(a, h, o=0): i = a / (2 * PI) * n; p = self.ring_at(base, i % n); d = unit(p - c); return p + d * (o + .004) + UP * h, unit(V3(d[0], d[1], 0))
        pet = [(0, .060, .118, .011)] + [(s * a, w, h, g) for s in (-1, 1) for a, w, h, g in ((.40, .044, .074, .006), (.76, .038, .054, None), (1.12, .036, .046, None))]
        if k == "mukut": pet = [(0, .066, .128, .012), (.42, .046, .078, .006), (-.42, .046, .078, .006), (.80, .040, .060, None), (-.80, .040, .060, None)]
        for a, w, h, g in pet:
            p, d = at(a, .030); self.petal(p, unit(d + UP * .10), unit(UP - d * .10), w, h, "gold_filigree", W, .010, gem=g, lobes=2 if a == 0 else 0)
        for q in range(16):
            p, d = at((q + .5) * 2 * PI / 16, .024); self.ball(p, .0052 if q % 2 else .0038, "gem" if q % 2 else "gold_plain", W, 6)
        if k != "mukut": return
        rx = np.linalg.norm(base[n // 4] - c); ry = np.linalg.norm(base[0] - c); C = c + UP * .040; f = ry / rx
        self.lathe(C, unit(V3(0, -.10, 1)), [(rx * 1.0, 0), (rx * 1.02, .018), (rx * .97, .045), (rx * .84, .072), (rx * .66, .092), (rx * .60, .096), (rx * .64, .101), (rx * .60, .107), (rx * .50, .110), (rx * .46, .122), (rx * .36, .132), (rx * .38, .137), (rx * .32, .143), (rx * .18, .152), (rx * .13, .164), (rx * .16, .169), (rx * .11, .176), (.003, .208), (0, .209)], "gold_filigree", 40, W, (4, 2), (1, f), xdir=LAT, mod=lambda t, i: 1 + (.018 * abs(math.sin(t * 8)) if 1 < i < 5 else 0))
        # prabhavali: spiked halo standing behind the crown
        hc = c + V3(0, -ry * .62, .070); m = 41; A = np.linspace(-.72 * PI, .72 * PI, m); Rh = rx * 1.36; ring = np.array([hc + V3(math.sin(a) * Rh, 0, math.cos(a) * Rh) for a in A]); wd = np.repeat(W, m, 0)
        band = np.array([[p + unit(p - hc) * o + V3(0, y, 0) for p in ring] for o, y in ((-.012, .004), (0, .007), (.012, .004))]); self.grid(band, "gold_border", None, np.repeat(W, 3 * m, 0), rep=(8, 1), thick=.006)
        for i in range(1, m - 1, 2):
            d = unit(ring[i] - hc); self.petal(ring[i] + d * .010, FWD, d, .019, .030, "gold_plain", W, .003, n=3, m=5)
        for i in (0, -1): self.ball(ring[i], .009, "gold_plain", W, 8)
        for sx in (-1, 1):
            p, d = at(sx * PI / 2 * 1.06, -.012); self.petal(p + d * .006, unit(d + FWD * .15), UP, .052, .098, "gold_filigree", W, .010, gem=.007)
            for q in range(5): self.ball(p + d * .012 - UP * (.006 + q * .009), .0036, "gold_plain", W, 6)

    def mani(self, W):
        """The faceted gem Ashwatthama was born with, set straight into the brow."""
        f, d = self.cast(V3(0, self.eye[1] + .15, self.eye[2] + .050), -FWD, .3); d = unit(d if d[1] > 0 else -d); d = unit(d * V3(0, 1, 1)); up = unit(UP - d * np.dot(UP, d)); self.mani_at = f
        G = np.array([[f - d * .002 + up * v * .0205 + (LAT * math.cos(a) * .0105 + d * math.sin(a) * .0085) * (1 - abs(v) ** 1.6) for a in np.linspace(PI, 0, 7)] for v in (-1, -.72, -.36, 0, .36, .72, 1)])
        self.grid(G, "mani", None, np.repeat(W, 49, 0), flat=True)
        rim = [f + d * .0005 + up * v * .0225 + LAT * s * .0122 * (1 - abs(v) ** 1.7) for s, vs in ((1, np.linspace(-1, 1, 9)[:-1]), (-1, np.linspace(1, -1, 9)[:-1])) for v in vs]
        self.tube(np.array(rim), .0013, "gold_plain", 4, W, closed=True)

    def mane(self):
        """Wild hair swept back off the brow, with two bead-bound braids falling over the collar."""
        rng = np.random.default_rng(11); c = V3(0, .5 * (self.eye[1] - .095), self.eye[2] + .030); W0 = self.w_bones(1, head=1.0)[0]; W1 = self.w_bones(1, neck=.45, spine3=.55)[0]
        def scalp(az, el, off):
            d = V3(math.sin(az) * math.cos(el), math.cos(az) * math.cos(el), math.sin(el)); h, _ = self.cast(c, d, .3); r = np.linalg.norm(h - c) if h is not None else .10
            return c + d * (r + off)
        for k in range(170):
            az = rng.uniform(-1.75, 1.75); top = rng.random() < .5; el0 = curve([(0, .47), (.45, .42), (.80, .24), (1.05, -.02), (1.3, -.22), (1.75, -.35)], abs(az)) + (rng.uniform(.15, .8) if top else rng.uniform(-.03, .06)); lift = rng.uniform(.012, .026); P = []
            for t in np.linspace(0, 1, 7):  # over the scalp towards the nape
                a2 = lerp(az, math.copysign(lerp(2.55, 3.05, rng.random() * .1 + .5), az), t ** 1.1); el = lerp(el0, -.15, t ** 1.4) + .62 * math.sin(PI * min(1, t * 1.15)) * (1 - min(1, abs(az) / 2.2)); P.append(scalp(a2, el, (.012 if top else .001) + lift * math.sin(PI * min(1, .06 + t)) + .016 * min(1, t * 4)))
            e = P[-1]; L = rng.uniform(.17, .30); out = unit(V3(e[0], -.05, 0)); ph = rng.uniform(0, 6)
            for t in np.linspace(.18, 1, 6): P.append(e + V3(0, -.030 * t, -L * t) + out * (.030 * math.sin(t * 2.6)) + V3(math.sin(ph + t * 7), math.cos(ph + t * 6), 0) * .010 * t)
            self.lock(P, rng.uniform(.026, .044), W0, W1, c, int(rng.integers(4)), 7)
        for k in range(16):  # loose fly-away wisps at temples and brow
            az = rng.uniform(.35, 1.35) * (1 if k % 2 else -1); p = scalp(az, .50 - .25 * abs(az), .010); o = unit(V3(math.sin(az), .15, 0)); L = rng.uniform(.08, .17)
            self.lock([p + o * .035 * math.sin(t * 2.4) + V3(0, -.03 * t, .022 * math.sin(t * 3) - L * t ** 1.3) + V3(math.sin(t * 6 + k), 0, 0) * .006 for t in np.linspace(0, 1, 8)], .010, W0, W0, c, k % 4, 99)
        for sx in (-1, 1):
            p = scalp(sx * 1.22, .16, .012); C = catmull([p, p + V3(sx * .014, -.004, -.050), V3(sx * .098, p[1] - .010, self.mouth[2] - .02), V3(sx * .100, .070, self.zs + .055), V3(sx * .094, .128, self.zs + .000), V3(sx * .090, .150, self.zs - .055)], 46)
            C[24:] = [q if q[2] > self.zs + .03 else self.on_torso(q, .046) for q in C[24:]]
            for _ in range(8): C[1:-1] = .25 * C[:-2] + .5 * C[1:-1] + .25 * C[2:]
            t = np.linspace(0, 1, 46); Wb = np.outer(1 - smooth(t * 1.25), W0) + np.outer(smooth(t * 1.25), W1); r = .0062
            for s in range(3):
                a = t * 2 * PI * 6.5 + s * 2 * PI / 3; self.tube(C + np.outer(np.sin(a) * .0068, FWD * .6 + LAT * .8) + np.outer(np.sin(2 * a) * .0036, LAT * .6 - FWD * .8), np.interp(t, [0, .1, .9, 1], [r * .7, r, r * .9, r * .7]), "braid", 6, Wb)
            e = 45; T = unit(C[45] - C[42])
            for q, m, rr in ((0, "leather", .0105), (.018, "gold_plain", .0128), (.036, "gold_plain", .0118), (.050, "leather", .0092)): self.ball(C[45] + T * (q - .02), rr, m, Wb[45:], 10, (1, 1, .82))
            for q in range(9):
                o = V3(rng.normal(0, .010), rng.uniform(0, .010), 0); b = C[45] + T * .030; self.lock([b + o * u * 2 - UP * u * .095 + V3(0, .004, 0) for u in np.linspace(0, 1, 5)], .016, W1, W1, b - FWD * .1, q % 4, 99)

    def lock(self, P, w, W0, W1, c, lane, split):
        P = np.array(P); n = len(P); T = unit(np.gradient(P, axis=0)); N = unit(P - c - (T * np.sum((P - c) * T, 1, keepdims=True))); S = unit(np.cross(T, N)); u = np.array([-.5, 0, .5]); t = np.linspace(0, 1, n)
        G = P[:, None] + S[:, None] * (u[None, :, None] * w * np.interp(t, [0, .25, .7, 1], [.75, 1, .9, .5])[:, None, None]) + N[:, None] * np.array([0, .004, 0])[None, :, None]
        uv = np.zeros((n, 3, 2)); uv[..., 0] = (lane + np.array([.05, .5, .95])) / 4; uv[..., 1] = np.linspace(.03, .985, n)[:, None]
        k = smooth((np.arange(n) - split + 1) / 5.0)[:, None]; W = np.repeat((1 - k) * W0 + k * W1, 3, 0)
        q = self.grid(G, "beard", uv, W, flip=True); q["N"] = unit(N[:, None] + S[:, None] * (u * .8)[None, :, None]).reshape(-1, 3)

    # ---------------------------------------------------------------- facial hair
    def card(self, p, dirs, w, side, W, lane, nrm=None):
        L = len(dirs); G = np.zeros((L + 1, 3, 3)); q = p.copy()
        for i in range(L + 1):
            n = unit(np.cross(side, dirs[min(i, L - 1)])); ww = w * (1 - .25 * i / L)
            for j, u in enumerate((-.5, 0, .5)): G[i, j] = q + side * u * ww + n * (.0035 if j == 1 else 0) * (-1)
            if i < L: q = q + dirs[i]
        uv = np.zeros((L + 1, 3, 2)); uv[..., 0] = (lane + np.array([.05, .5, .95])) / 4; uv[..., 1] = np.linspace(.04, .985, L + 1)[:, None]
        q = self.grid(G, "beard", uv, np.repeat(W, 3 * (L + 1), 0), flip=True)
        if nrm is not None: q["N"] = unit(nrm + np.linspace(-.35, .35, 3)[None, :, None] * side + rng_n(self.rng, L)).reshape(-1, 3)

    def beard(self):
        st = self.s.get("beard"); W = self.w_bones(1, head=1.0); rng = self.rng; m = self.mouth; o = V3(0, m[1] - .095, m[2] + .004)
        if st:
            ln = {"grand": .235, "full": .095, "trim": .052, "short": .027}[st]
            P = []
            for a in np.linspace(-1.55, 1.55, {"trim": 45, "short": 57}.get(st, 33)):
                top = curve([(0, -.30), (.24, -.30), (.42, -.05), (.7, .10), (1.0, .28), (1.3, .52), (1.55, .75)], abs(a)); nr = 9 if st != "short" else 15
                for r in range(nr):
                    e = lerp(top, -1.12, (r / (nr - 1)) ** 1.05) + rng.normal(0, .02); aa = a + rng.normal(0, .03); d = V3(math.sin(aa) * math.cos(e), math.cos(aa) * math.cos(e), math.sin(e)); h, nn = self.cast(o + d * .22, -d, .22)
                    if h is None: continue
                    P.append((h, unit(d) if nn is None else (nn if nn.dot(d) > 0 else -nn), aa, r / (nr - 1)))
            for h, nn, a, v in P:
                c = math.exp(-(a / .62) ** 2); l = ln * (.38 + .62 * c) * rng.uniform(.75, 1.12) * (.75 + .25 * v); l = max(l, .022 if st != "short" else .013)
                tgt = unit(V3(-h[0] * (.9 if st == "grand" else .2), .10 + .25 * c, -1)); seg = 4 if st == "grand" else 3; dirs = []
                for i in range(seg):
                    t = i / max(1, seg - 1); d = unit(nn * lerp(.62, .10, t) + tgt * lerp(.75, 1.0, t) + rng.normal(0, .07, 3) + V3(.10 * math.sin(i * 2.1 + a * 9), 0, 0)); dirs.append(d * l / seg)
                sd = unit(np.cross(unit(nn + V3(0, .001, 0)), -UP) + rng.normal(0, .12, 3)); self.card(h - nn * .003, dirs, {"trim": .014, "short": .0095}.get(st, .024) * (.45 + .55 * smooth(v * 4)), sd, W, int(rng.integers(4)), nn)
        mu = self.s.get("moustache", 0)
        if mu:
            for sx in (-1, 1):
                for r in range(3):
                    for q in range(12):
                        x = sx * (.001 + .0027 * q); z = m[2] + .0125 - .0018 * r - .00010 * q * q; h, nn = self.cast(V3(x, m[1] + .1, z), -FWD, .2)
                        if h is None: continue
                        l = (.013 + .010 * mu + .0012 * q) * rng.uniform(.8, 1.1); dirs = [unit(V3(sx * (.55 + .05 * q), .22 - .22 * i - .012 * q, -.42 - .10 * i)) * l / 3 for i in range(3)]
                        self.card(h - V3(0, .001, 0), dirs, .009, unit(np.cross(dirs[0], FWD)) * 1.0, W, int(rng.integers(4)), nn)

    # ---------------------------------------------------------------- weapons
    def quiver(self):
        c = V3(.075, -.225 if self.s.get("cape") else -.185, self.zs - .30); ax = unit(V3(.30, .02, 1)); W = self.w_bones(1, spine3=1.0); L = .52; b = c - ax * .16
        self.lathe(b, ax, [(0, 0), (.036, 0), (.044, .012), (.046, .05), (.050, .25), (.058, L - .04), (.066, L), (.060, L), (.052, L - .05), (0, L - .06)], "leather", 24, W, (2, 2))
        for z, r in ((.03, .050), (.27, .056), (L - .02, .068)): self.lathe(b + ax * z, ax, [(r - .004, -.018), (r, -.014), (r, .014), (r - .004, .018)], "gold_border", 24, W, (3, 1))
        rng = self.rng; x = unit(np.cross(ax, FWD)); y = np.cross(ax, x)
        for i in range(9):
            a = i * 2.4; r = .014 * math.sqrt(i) ; p = b + ax * (L - .1) + (math.cos(a) * x + math.sin(a) * y) * r; d = unit(ax + (math.cos(a) * x + math.sin(a) * y) * .05); h = .24 + rng.uniform(-.02, .03)
            self.tube([p, p + d * h], .0042, "wood", 6, W); self.fletch(p + d * (h - .085), d, .075, .020, W, a); self.ball(p + d * h, .006, "gold_plain", W, 6)

    def fletch(self, p, d, L, w, W, a0=0):
        x = unit(np.cross(d, V3(.3, 1, .1))); y = np.cross(d, x)
        for k in range(3):
            a = a0 + k * 2 * PI / 3; o = math.cos(a) * x + math.sin(a) * y; G = np.array([[p + d * L * t + o * .003, p + d * L * t + o * (.003 + w * f)] for t, f in ((0, .15), (.2, .75), (.45, 1), (.85, .95), (1, .4))]); self.grid(G, "feather", None, np.repeat(W, 10, 0), thick=.0008)

    BOWS = {  # half profile: (forward, up) in metres, belly thickness scale
        "gandiva": [(.0, .0), (.005, .09), (.055, .20), (.085, .34), (.060, .50), (-.020, .64), (-.075, .74), (-.055, .82), (.0, .855)],
        "vijaya": [(.0, .0), (.0, .10), (.030, .24), (.040, .40), (.005, .56), (-.065, .70), (-.120, .80), (-.115, .875), (-.065, .905)],
        "silver": [(.0, .0), (.0, .12), (.020, .28), (.020, .46), (-.015, .64), (-.075, .80), (-.125, .90), (-.120, .965), (-.080, .985)],
        "recurve": [(.0, .0), (.01, .08), (.060, .17), (.085, .30), (.055, .44), (-.020, .56), (-.080, .64), (-.075, .72), (-.025, .76)],
        "rudra": [(.0, .0), (.012, .09), (.070, .19), (.088, .33), (.045, .49), (-.045, .63), (-.115, .72), (-.110, .81), (-.050, .86)],
        "ash": [(.0, .0), (.0, .10), (.012, .26), (.005, .42), (-.030, .58), (-.085, .71), (-.120, .78), (-.120, .83), (-.095, .85)],
    }

    def bow(self):
        """Bow is modelled around the 'bow' bone frame, limbs bend via limb_u / limb_d and the string via 'string'."""
        st = self.s["bow"]; o, F, U, N = self.bow_frame; half = np.array(self.BOWS[st], float); mat = "wood" if st in ("ash", "recurve", "rudra") else "gold_filigree"; nb = lambda **k: self.w_bones(1, **k)
        tip = half[-2]
        for sg, limb in ((1, "limb_u"), (-1, "limb_d")):
            H = catmull(half, 34); P = np.array([o + F * f + U * u * sg for f, u in H]); t = np.linspace(0, 1, 34); r = np.interp(t, [0, .12, .2, .6, .9, 1], [.0165, .0165, .020, .015, .0085, .004]); k = np.clip((H[:, 1] - .09) / .16, 0, 1); W = np.zeros((34, self.nb)); W[:, self.bi[limb]] = k; W[:, self.bi["bow"]] = 1 - k
            self.tube(P, r, mat, 10, W, rep=(1, 5), flat_y=.62, up=N)
            for q in (.13, .22, .36, .55, .74, .90):
                i = int(q * 33); T = unit(P[i + 1] - P[i - 1]); self.lathe(P[i], T, [(r[i] * .9, -.010), (r[i] * 1.32, -.006), (r[i] * 1.42, 0), (r[i] * 1.32, .006), (r[i] * .9, .010)], "gold_plain", 12, W[i:i + 1], (1, 1), (.75, 1), xdir=N)
            for q in (.29, .46): i = int(q * 33); self.ball(P[i] + F * r[i] * .7, .0085, "gem", W[i:i + 1], 8, (1, 1, 1.5), np.stack([N, F, U]))
            i = 33; T = unit(P[33] - P[31]); self.petal(P[33] - T * .02, N, T, .034, .062, "gold_plain", W[33:], .006, n=5, m=6); self.petal(P[33] - T * .02, -N, T, .034, .062, "gold_plain", W[33:], .006, n=5, m=6)
            if st == "vijaya":
                for q in range(5): a = -.6 + q * .3; d = unit(T * math.cos(a) + F * math.sin(a)); self.tube([P[33], P[33] + d * .05], [.005, .0006], "gold_plain", 4, W[33:])
            if st == "rudra":  # gilded guard plates over grip and limb roots
                for q, h in ((.16, .13), (.30, .15), (.80, .09)):
                    i = int(q * 33); T2 = unit(P[i + 1] - P[i - 1]); self.petal(P[i] + F * r[i] * .6 - T2 * .02, unit(F - T2 * np.dot(F, T2)), T2, .040 if q < .5 else .024, h, "gold_filigree", W[i:i + 1], .010, lobes=1)
            # string half
            n = 9; a = o + F * tip[0] + U * tip[1] * sg; b = o + F * tip[0]; S = np.array([lerp(a, b, x) for x in np.linspace(0, 1, n)]); Ws = np.zeros((n, self.nb)); x = np.linspace(0, 1, n); Ws[:, self.bi[limb]] = 1 - x; Ws[:, self.bi["string"]] = x
            self.tube(S, .0022, "string", 5, Ws)
        self.tube([o - U * .062, o - U * .03, o, o + U * .03, o + U * .062], [.0185, .0195, .0185, .0195, .0185], "leather", 12, nb(bow=1.0), rep=(1, 1))
        for z in (-.066, .066): self.lathe(o + U * z, U, [(.017, -.007), (.0245, -.004), (.0255, 0), (.0245, .004), (.017, .007)], "gold_plain", 14, nb(bow=1.0), (1, 1))

    def dress(self):
        self.torso(); self.dhoti(); self.belt(); self.panel("kacha", "cloth2", 0, .150, .13, .20, .56, 3.5)
        if self.s.get("sash"): self.panel("sash", "cloth", -.075, .168, .055, .085, .40, 2.5, cols=9)
        else: self.panel("sash", "cloth", .070, .168, .055, .085, .34, 2.5, cols=9)
        self.bracers(); self.greaves(); self.drapes(); self.pauldrons()
        if self.s.get("sleeves"): self.sleeves()
        if self.s.get("cape"): self.cape()
        if self.s.get("collar"): self.collar()
        nk = self.s.get("necklace"); z = self.zs + .03
        if nk == "gem": self.strand(.095, z, .060, .0062, "gem"); self.strand(.10, z, .085, .0045, "gold_plain")
        elif nk: self.strand(.10, z, .24, .0068, "beads" if nk == "rudraksha" else "pearl", .034); self.strand(.095, z, .13, .0055, "beads" if nk == "rudraksha" else "pearl", .030)
        self.earrings(); self.crown(); self.beard()
        if self.s.get("mane"): self.mane()
        self.quiver(); self.bow()
