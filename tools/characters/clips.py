"""Authored animation set for the archer rig.

Poses are described by a few readable controls (hips, spine, gaze, feet, hands, finger curl), solved
with full-body FK + two-bone IK on each hero's own proportions, and baked to actions at 30 fps.
Space: metres, +Y forward (towards the opponent), +X the hero's right, Z up. Angles in degrees.
"""
import math
import bpy
import numpy as np
from geo import V3, unit, smooth, lerp

FPS = 30
D = math.radians


def Rx(a): c, s = math.cos(D(a)), math.sin(D(a)); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Ry(a): c, s = math.cos(D(a)), math.sin(D(a)); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def Rz(a): c, s = math.cos(D(a)), math.sin(D(a)); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def euler(prY): return Rz(prY[2]) @ Rx(-prY[0]) @ Ry(prY[1])  # pitch + = lean forward, roll + = lean right, yaw + = turn left
def frame(a, b):
    a = unit(a); b = unit(np.asarray(b, float) - a * np.dot(a, b)); return np.stack([a, b, np.cross(a, b)], 1)
def axis_rot(ax, a):
    x, y, z = ax; K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K


class Solver:
    def __init__(self, o):
        self.b = o.bones; self.bi = o.bi; self.P0 = np.array([b[2] for b in o.bones]); self.par = [None if b[1] is None else o.bi[b[1]] for b in o.bones]; self.h = o.h; J = o.h.joint; self.k = o.k
        self.hf = {}
        for s in "LR":
            F = unit(J(f"finger3-1.{s}____head") - J(f"wrist.{s}____head")); U = J(f"finger2-1.{s}____head") - J(f"finger5-1.{s}____head"); self.hf[s] = frame(F, U)
        self.arm = {s: self._limb(f"upperarm.{s}", f"forearm.{s}", f"hand.{s}") for s in "LR"}; self.leg = {s: self._limb(f"thigh.{s}", f"shin.{s}", f"foot.{s}", V3(0, 1, 0)) for s in "LR"}

    def p0(self, n): return self.P0[self.bi[n]]

    def _limb(self, a, b, c, pole=None):
        A, B, C = self.p0(a), self.p0(b), self.p0(c); d = unit(C - A); p = (B - A) if pole is None else pole; hinge = unit(np.cross(p - d * np.dot(p, d), d))
        return dict(l1=np.linalg.norm(B - A), l2=np.linalg.norm(C - B), f1=frame(B - A, hinge), f2=frame(C - B, hinge))

    def ik(self, L, S, T, pole):
        d = T - S; dist = np.clip(np.linalg.norm(d), .06, (L["l1"] + L["l2"]) * .998); d = unit(d); pole = np.asarray(pole, float); p = unit(pole - d * np.dot(pole, d)); a = (L["l1"] ** 2 - L["l2"] ** 2 + dist ** 2) / (2 * dist)
        E = S + d * a + p * math.sqrt(max(L["l1"] ** 2 - a * a, 0)); T = S + d * dist; h = np.cross(p, d); return E, T, frame(E - S, h) @ L["f1"].T, frame(T - E, h) @ L["f2"].T

    def solve(self, q):
        n = len(self.b); G = [None] * n; P = np.zeros((n, 3)); bi = self.bi; k = self.k
        def put(name, g):
            i = bi[name]; G[i] = g; j = self.par[i]; P[i] = P[j] + G[j] @ (self.P0[i] - self.P0[j]); return P[i]
        i = bi["hips"]; G[i] = euler(q["hipr"]); P[i] = self.P0[i] + np.array(q["hip"]) * k; sp = np.array(q["sp"], float)
        g = G[i]
        for nme, w in (("spine1", .25), ("spine2", .35), ("spine3", .40)): g = Rz(sp[2] * w) @ g @ Rx(-sp[0] * w) @ Ry(sp[1] * w); put(nme, g)
        chest = g; hd = euler(q["head"]); neck = _slerp(chest, hd, .5); put("neck", neck); put("head", hd)
        off = P[bi["hips"]] - self.P0[bi["hips"]]
        for s, sx in (("L", -1), ("R", 1)):
            sh0 = P[bi["spine3"]] + chest @ (self.p0("upperarm." + s) - self.p0("spine3")); T = np.array(q["h" + s], float) * k + (off if q.get("rel", 1) else 0); T = T + (chest @ (self.p0("neck") - self.p0("spine3")) + P[bi["spine3"]] - self.p0("neck") - off) * q.get("follow", .0)
            up = np.clip((T[2] - sh0[2] + .15) / .6, 0, 1); cl = axis_rot(chest @ V3(0, 1, 0), D(sx * -16 * up - sx * q.get("shrug" + s, 0))) @ axis_rot(chest @ V3(0, 0, 1), D(-sx * 10 * np.clip((unit(T - sh0) @ (chest @ V3(0, 1, 0))), -1, 1) * -1)); put("clavicle." + s, cl @ chest); S = put("upperarm." + s, np.eye(3))
            E, W, g1, g2 = self.ik(self.arm[s], S, T, q["e" + s]); G[bi["upperarm." + s]] = g1; put("forearm." + s, g2); of = q["o" + s]; gh = frame(of[0], of[1]) @ self.hf[s].T
            ax = unit(W - E); rel = gh @ g2.T; tw = 2 * math.atan2(np.dot(_quat(rel)[1:], ax), _quat(rel)[0]); tw = (tw + math.pi) % (2 * math.pi) - math.pi; put("forearm_twist." + s, axis_rot(ax, tw * .5) @ g2); put("hand." + s, gh)
            H = self.hf[s]; curl = q["c" + s]
            for f in range(1, 6):
                c = curl[min(f - 1, len(curl) - 1)]; gg = gh
                for j in range(1, 4):
                    nm = f"finger{f}_{j}.{s}"; d0 = unit(self.b[bi[nm]][3] - self.p0(nm)); palm = H[:, 2] * (1 if s == "L" else -1)  # towards the palm
                    if f == 1: ax0 = unit(np.cross(d0, palm * .75 - H[:, 1] * .65)); a = (18, 32, 38)[j - 1] * c
                    else: ax0 = unit(np.cross(d0, palm)); a = (72, 88, 52)[j - 1] * c
                    gg = gg @ axis_rot(ax0, D(a)); put(nm, gg)
            fx, fy, lift, yaw, heel, toe = q["f" + s]; ball0 = self.p0("toe." + s); an0 = self.p0("foot." + s); gf = Rz(yaw) @ Rx(-heel + toe); ball = V3(fx * k, fy * k, 0) + Rz(yaw) @ (V3(0, ball0[1] - an0[1], ball0[2])) + V3(0, 0, lift * k)
            piv = ball if toe <= 0 else V3(fx * k, fy * k, lift * k) + Rz(yaw) @ V3(0, -.05, .01); base = ball0 if toe <= 0 else V3(an0[0], an0[1] - .05, .01); A = piv + gf @ (an0 - base); S = put("thigh." + s, np.eye(3)); kn = Rz(yaw * .7 + q["hipr"][2] * .3) @ V3(sx * .12 + q.get("k" + s, 0), 1, .15)
            if "legfk" in q: A = lerp(A, P[bi["hips"]] + G[bi["hips"]] @ (np.array(q["legfk"][s]) * k), q["legfkw"]); kn = lerp(kn, G[bi["hips"]] @ V3(sx * .15, 1, .1), q["legfkw"])
            _, _, g1, g2 = self.ik(self.leg[s], S, A, kn); G[bi["thigh." + s]] = g1; put("shin." + s, g2); put("foot." + s, gf); put("toe." + s, Rz(yaw) @ Rx(max(toe, 0) if toe > 0 else min(0, 0)) if heel >= 0 else gf)
        rt = q.get("root")
        if rt is not None and np.any(np.abs(rt[:3]) > 1e-6):
            R = euler(rt[:3]); c = V3(0, 0, rt[3] * k) + off * V3(1, 1, 0); P[bi["hips"]] = c + R @ (P[bi["hips"]] - c); G = [None if g is None else R @ g for g in G]
        for i in range(n):
            if G[i] is None: G[i] = G[self.par[i]]
        return G, P[bi["hips"]]


def _quat(M):
    from mathutils import Matrix
    q = Matrix(M.tolist()).to_quaternion(); q = np.array([q.w, q.x, q.y, q.z]); return q if q[0] >= 0 else -q


def _slerp(A, B, t):
    q = _quat(B @ A.T); a = 2 * math.acos(min(1, q[0])); s = np.linalg.norm(q[1:]); return A if s < 1e-6 else axis_rot(q[1:] / s, a * t) @ A


# ------------------------------------------------------------------------------------------ poses
def pose(base=None, **k):
    q = dict(base) if base else {}; q.update({a: (np.array(b, float) if not np.isscalar(b) and not isinstance(b, dict) else b) for a, b in k.items()}); return q


GRIP = [.62, .86, .92, .95, .95]; RELAX = [.25, .22, .28, .34, .40]; HOOK = [.55, .50, .55, .60, .95]; FIST = [.7, .95, .95, .95, .95]; OPEN = [.0, .02, .02, .04, .06]
STAND = pose(hip=(.01, -.01, -.055), hipr=(2, 0, -34), sp=(5, 0, 2), head=(3, 0, 0), fL=(-.12, .23, 0, -12, 0, 0), fR=(.17, -.21, 0, -62, 0, 0),
             hL=(-.29, .30, 1.03), oL=((-.10, .86, -.42), (.30, .42, .86)), eL=(-.9, -.35, -.5), cL=GRIP, hR=(.33, .06, .96), oR=((-.12, .55, -.80), (-.30, .72, .55)), eR=(.75, -.75, -.1), cR=RELAX, rel=1, follow=0.0)
READY = pose(STAND, hip=(.01, -.02, -.07), hipr=(3, 0, -42), sp=(3, 0, -18), head=(2, 2, 0), hL=(-.075, .62, 1.44), oL=((.0, 1, .04), (.06, 0, 1)), eL=(-.75, -.1, -.65), hR=(.055, .47, 1.44), oR=((-.10, 1, 0), (.10, 0, 1)), eR=(.9, -.2, .15), cR=HOOK)
FULL = pose(READY, hip=(.01, -.035, -.08), hipr=(1, 0, -48), sp=(-3, -2, -30), head=(0, 5, 2), hL=(-.035, .765, 1.50), hR=(.105, .025, 1.565), oR=((-.09, 1, -.03), (.16, 0, 1)), eR=(.55, -1, .30), eL=(-.7, .1, -.7))


def keys(ks, ease=True):
    """Interpolate [(time, pose)] with monotone-ish cubic easing across every control."""
    ts = [k[0] for k in ks]
    def f(t):
        t = min(max(t, ts[0]), ts[-1]); i = max(0, min(len(ks) - 2, int(np.searchsorted(ts, t, side="right")) - 1)); u = (t - ts[i]) / max(1e-6, ts[i + 1] - ts[i]); a, b = ks[i][1], ks[i + 1][1]; pa, nb = ks[max(0, i - 1)], ks[min(len(ks) - 1, i + 2)]; q = {}
        for c in a:
            x, y = a[c], b.get(c, a[c])
            if isinstance(x, dict): q[c] = {s: lerp(np.array(x[s], float), np.array(y[s], float), smooth(u)) for s in x}; continue
            d = ts[i + 1] - ts[i]; m0 = (y - pa[1].get(c, x)) / max(1e-6, ts[i + 1] - pa[0]) * d if i > 0 else 0 * x; m1 = (nb[1].get(c, y) - x) / max(1e-6, nb[0] - ts[i]) * d if i + 2 < len(ks) else 0 * x
            u2, u3 = u * u, u ** 3; q[c] = (2 * u3 - 3 * u2 + 1) * x + (u3 - 2 * u2 + u) * m0 * .6 + (-2 * u3 + 3 * u2) * y + (u3 - u2) * m1 * .6
        return q
    return f


def add(q, **k):
    q = dict(q)
    for a, b in k.items(): q[a] = q[a] + np.array(b, float)
    return q


def breathe(q, t, T, amp=1.0):
    p = 2 * math.pi * t / T; s = math.sin(p); c = math.sin(p - .9); return add(q, hip=(.012 * amp * math.sin(p), 0, -.006 * amp * s), sp=(-1.6 * amp * s, .8 * amp * c, 1.0 * amp * c), head=(1.0 * amp * c, 0, 1.5 * amp * math.sin(p + 1)), hL=(0, .006 * amp * c, .012 * amp * c), hR=(.004 * c, 0, .010 * amp * c))


def gait(dx, dy, speed, run, T, hip_yaw, lean, st):
    """Procedural but foot-locked locomotion: stance feet travel exactly at -speed."""
    stride = speed * T; amp = stride * st; lift = .17 if run else .085; d = V3(dx, dy, 0)
    def f(t):
        q = pose(STAND, hipr=(0, 0, hip_yaw), sp=(0, 0, 0), head=(2, 0, 0)); ph = (t / T) % 1; feet = {}
        for s, o, cx, cy in (("L", 0.0, -.105, .06), ("R", .5, .125, -.06)):
            u = (ph + o) % 1; yaw = hip_yaw * (.35 if s == "L" else .75); heel = toe = 0.0
            if u < st:
                w = u / st; pos = amp * (.5 - w); z = 0; heel = 38 * smooth((w - .62) / .38) if dy >= -.2 else 14 * smooth((w - .75) / .25); toe = (14 * (1 - smooth(w / .22)) if not run else 5 * (1 - smooth(w / .2))) if dy > .2 else 0
                if dy < -.2: heel = 26 * (1 - smooth(w / .35))
            else:
                w = (u - st) / (1 - st); e = smooth(w); pos = amp * (-.5 + e) + (.05 * math.sin(math.pi * w) if run else 0); z = lift * math.sin(math.pi * w ** .85) ** 1.2; heel = (38 if dy >= -.2 else 14) * (1 - smooth(w * 1.6)) + (26 * smooth((w - .6) / .4) if dy < -.2 else 0); toe = 14 * smooth((w - .65) / .35) if dy > .2 else 0
                if run: z += .10 * math.sin(math.pi * min(1, w * 1.3)) * max(dy, .35)
            c = V3(cx, cy, 0) + d * pos; feet[s] = (c[0], c[1], z, yaw, heel if toe <= .5 else 0, toe if toe > .5 else 0)
        q["fL"], q["fR"] = np.array(feet["L"]), np.array(feet["R"]); a = 2 * math.pi * ph; dbl = math.cos(2 * a - (.9 if run else .55)); side = math.sin(a + .5)
        bob = .035 if run else .017; q["hip"] = V3(.018 * -side, .0, (-.085 if run else -.050) + bob * -dbl * (1 if not run else -1)); q["hipr"] = V3(lean * .5 * dy, 3.5 * side + lean * .35 * dx, hip_yaw + (9 if run else 6) * math.sin(a + .3) * (dy if abs(dy) > .3 else .3))
        q["sp"] = V3(lean * dy + 3, -2.5 * side + lean * .5 * dx, 6 - (15 if run else 9) * math.sin(a + .3) * (dy if abs(dy) > .3 else .3)); q["head"] = V3(2, 0, 0)
        sw = math.sin(a + .3) * (1 if dy >= 0 else -1) * max(abs(dy), .35); A = 1.0 if run else .55; q["hL"] = V3(-.31, .27 + .05 * sw * A, 1.05 + .02 * dbl); q["hR"] = V3(.31, .12 - .19 * sw * A, (1.10 if run else 1.0) + .05 * abs(sw) * A)
        if run: q["cR"] = np.array(FIST) * .8; q["oR"] = np.array(((-.30, .85, .25 - .3 * sw), (-.2, -.1, 1))); q["eR"] = V3(.5, -1, -.35)
        return q
    return f


TUCK = {"L": (-.13, .26, -.34), "R": (.13, .20, -.38)}


def roll(axis, sign, T=.52):
    ball = pose(STAND, hip=(0, .0, -.42), hipr=(28, 0, -10), sp=(48, 0, 0), head=(62, 0, 0), hL=(-.27, .42, 1.12), hR=(.24, .40, 1.10), eL=(-1, 0, -.3), eR=(1, 0, -.3), cR=FIST, legfk=TUCK, legfkw=1.0, root=(0, 0, 0, .50))
    s = pose(STAND, legfk=TUCK, legfkw=0.0, root=(0, 0, 0, .50)); end = pose(s, hip=(0, 0, -.24), hipr=(14, 0, -30), sp=(18, 0, 0), hL=(-.30, .34, 1.05), root=(0, 0, 0, .5))
    f = keys([(0, pose(s, hip=(0, 0, -.16), hipr=(14, 0, -20), sp=(18, 0, 0))), (T * .22, ball), (T * .66, ball), (T * .88, end), (T * 1.15, s)])
    def g(t):
        q = f(t); a = 360 * smooth(t / (T * .84)) * sign; q["root"] = np.array((a, 0, 0, .46) if axis == "p" else (0, a, 0, .46)); return q
    return g, T * 1.15


def build_clips():
    C = {}  # name -> (fn, seconds, loop)
    C["idle"] = (lambda t: breathe(STAND, t, 3.2), 3.2, True)
    dr = keys([(0, READY), (.35, lerp_pose(READY, FULL, .42, hL=(-.045, .73, 1.485), hR=(.088, .29, 1.51))), (1.0, FULL)])
    C["draw"] = (dr, 1.0, False)
    C["aim_hold"] = (lambda t: breathe(FULL, t, 1.6, .35), 1.6, True)
    ft = pose(FULL, sp=(-6, -3, -33), hL=(-.075, .755, 1.455), oL=((.02, .97, -.22), (.16, .22, .96)), hR=(.26, -.17, 1.50), oR=((.35, .75, .45), (.3, -.3, 1)), cR=OPEN, eR=(.4, -1, -.1), head=(0, 2, 0))
    C["release"] = (keys([(0, FULL), (.07, ft), (.20, pose(ft, hR=(.30, -.15, 1.46), hL=(-.085, .75, 1.44))), (.48, lerp_pose(ft, STAND, .75))]), .48, False)
    q1 = pose(STAND, hipr=(2, 0, -30), sp=(-3, 7, -8), head=(4, -4, -8), hR=(.235, -.075, 1.66), oR=((-.10, -.62, -.70), (-.3, -.75, .6)), eR=(.75, .15, 1), cR=OPEN, hL=(-.20, .44, 1.20)); q2 = pose(q1, cR=HOOK, hR=(.225, -.10, 1.60)); q3 = pose(q2, hR=(.27, .10, 1.86), oR=((-.15, .15, .95), (-.4, -.9, .1)), eR=(1, .2, .3), sp=(2, 4, -8))
    q4 = pose(READY, hL=(-.12, .54, 1.32), hR=(.09, .50, 1.35), head=(16, 0, 4), sp=(6, 0, -14))
    C["reload"] = (keys([(0, pose(STAND)), (.30, q1), (.42, q2), (.66, q3), (.92, q4), (1.08, pose(q4, hR=(.075, .47, 1.35))), (1.25, READY)]), 1.25, False)
    for n, dx, dy, v, run, T, hy, ln in (("walk_f", 0, 1, 2.0, 0, .84, -16, 4), ("walk_b", 0, -1, 2.0, 0, .76, -24, 3), ("walk_l", -1, 0, 2.0, 0, .66, -22, 3), ("walk_r", 1, 0, 2.0, 0, .66, -22, 3), ("run_f", 0, 1, 8.0, 1, .50, -10, 15), ("run_b", 0, -1, 8.0, 1, .44, -20, 8), ("run_l", -1, 0, 8.0, 1, .44, -18, 10), ("run_r", 1, 0, 8.0, 1, .44, -18, 10)):
        C[n] = (gait(dx, dy, v, run, T, hy, ln, (.27 if dy > 0 else .22) if run else .58), T, True)
    cr = pose(STAND, hip=(0, 0, -.26), hipr=(14, 0, -26), sp=(20, 0, 0), hL=(-.32, .16, 1.0), hR=(.34, -.10, .98), head=(-4, 0, 0)); air = pose(STAND, hip=(0, 0, .0), hipr=(8, 0, -22), sp=(6, 0, 4), hL=(-.42, .32, 1.24), hR=(.46, .10, 1.22), eR=(.7, -.6, -.4), fL=(-.12, .24, .22, -12, 24, 0), fR=(.15, -.20, .10, -45, 46, 0), cR=OPEN, head=(6, 0, 0))
    C["jump"] = (keys([(0, cr), (.12, pose(air, hip=(0, 0, .06), fL=(-.11, .10, .04, -12, 40, 0), fR=(.15, -.12, .02, -45, 50, 0), sp=(-6, 0, 2), hL=(-.36, .30, 1.42), hR=(.40, .20, 1.44))), (.34, air)]), .34, False)
    C["air"] = (lambda t: add(air, hL=(0, 0, .02 * math.sin(t * 2 * math.pi / .8)), hR=(0, 0, .03 * math.sin(t * 2 * math.pi / .8 + 1)), fL=(0, 0, .02 * math.sin(t * 2 * math.pi / .8), 0, 0, 0)), .8, True)
    C["land"] = (keys([(0, pose(air, fL=(-.13, .23, 0, -12, 0, 0), fR=(.17, -.21, 0, -55, 0, 0))), (.09, pose(cr, hip=(0, .02, -.31), sp=(30, 0, 0))), (.38, STAND)]), .38, False)
    for n, ax, sg in (("dodge_f", "p", 1), ("dodge_b", "p", -1), ("dodge_l", "r", -1), ("dodge_r", "r", 1)): g, T = roll(ax, sg); C[n] = (g, T, False)
    hf = pose(STAND, hip=(.02, -.10, -.09), hipr=(-8, 4, -46), sp=(-20, 8, -22), head=(-20, 10, -26), hL=(-.42, .24, 1.12), hR=(.38, .20, 1.22), cR=OPEN, fR=(.19, -.30, 0, -62, 0, 0)); C["hit_f"] = (keys([(0, STAND), (.08, hf), (.18, pose(hf, sp=(-14, 6, -18), head=(-8, 6, -14))), (.46, STAND)]), .46, False)
    hb = pose(STAND, hip=(0, .10, -.11), hipr=(16, -3, -24), sp=(26, -6, 14), head=(24, 0, 12), hL=(-.36, .42, 1.02), hR=(.36, .30, 1.0), cR=OPEN); C["hit_b"] = (keys([(0, STAND), (.08, hb), (.46, STAND)]), .46, False)
    inv = pose(STAND, hip=(0, -.05, -.10), hipr=(-2, 0, -44), sp=(-14, 0, -14), head=(-14, 0, 0), hL=(-.08, .62, 1.64), oL=((0, .85, .50), (.1, -.45, .9)), hR=(.24, .02, 1.98), oR=((-.1, .1, 1), (-.9, .2, 0)), eR=(1, -.3, 0), cR=OPEN); blast = pose(ft, hip=(0, .10, -.17), hipr=(8, 0, -46), sp=(4, 0, -34), hL=(-.04, .80, 1.46), hR=(.38, -.36, 1.62), fL=(-.12, .40, 0, -8, 0, 0), fR=(.17, -.28, 0, -62, 12, 0), head=(4, 0, 0))
    C["cast"] = (keys([(0, FULL), (.06, blast), (.24, pose(blast, hR=(.42, -.34, 1.66), hip=(0, .11, -.18))), (.50, inv), (.70, inv), (1.05, STAND)]), 1.05, False)
    kn = pose(STAND, hip=(0, -.04, -.40), hipr=(16, 0, -26), sp=(24, 4, 0), head=(34, 8, -10), fL=(-.13, .28, 0, -10, 0, 0), fR=(.15, -.36, .02, -25, 58, 0), hL=(-.30, .40, .92), hR=(.14, .30, 1.10), oR=((-.7, .2, .6), (0, .6, .5)), cR=RELAX)
    C["stun"] = (lambda t: add(kn, sp=(3 * math.sin(t * math.pi), 5 * math.sin(t * math.pi + 1), 0), head=(3 * math.sin(t * math.pi - .6), 10 * math.sin(t * math.pi), 8 * math.sin(t * math.pi + .5)), hip=(.02 * math.sin(t * math.pi), 0, 0)), 2.0, True)
    z4 = {"root": np.array((0, 0, 0, .0))}; k1 = pose(kn, **z4, hip=(0, -.02, -.46), fL=(-.13, -.20, .02, -6, 60, 0), fR=(.15, -.36, .02, -25, 60, 0), hipr=(6, 0, -14), sp=(-6, 0, 0), head=(-18, 6, 0), hL=(-.42, .10, .98), hR=(.42, .02, 1.0), cR=OPEN); st = pose(hf, **z4)
    lay = pose(k1, hip=(.0, .10, -.80), hipr=(84, 6, -10), sp=(4, 0, 0), head=(84, 0, 60), hL=(-.52, .62, 1.0), hR=(.44, .30, .98), eL=(-1, .2, 0), eR=(1, 0, 0), oL=((-.5, .8, -.1), (.2, .3, .6)), oR=((.2, .9, -.1), (-.9, .2, .2)), fL=(-.17, -.74, .03, -4, 78, 0), fR=(.17, -.78, .03, -10, 78, 0))
    C["death"] = (keys([(0, pose(STAND, **z4)), (.14, st), (.62, k1), (.90, pose(k1, sp=(8, 0, 0), head=(20, 0, 0))), (1.28, lay), (1.40, pose(lay, hip=(0, .10, -.775))), (1.6, lay)]), 1.6, False)
    vic = pose(STAND, hip=(0, .0, -.02), hipr=(-3, 0, -14), sp=(-9, 0, 4), head=(-16, 0, 0), hL=(-.24, .12, 1.98), oL=((-.10, 1, .30), (.10, -.25, 1)), eL=(-1, .1, 0), hR=(.30, .16, 1.04), oR=((-.7, .4, .2), (0, -.2, 1)), eR=(1, -.3, 0), cR=FIST, fL=(-.15, .12, 0, 4, 0, 0), fR=(.17, -.12, 0, -40, 0, 0))
    C["victory"] = (keys([(0, STAND), (.30, pose(cr, hip=(0, 0, -.12), sp=(12, 0, 0))), (.70, pose(vic, hL=(-.24, .12, 2.03), hip=(0, 0, .0))), (1.0, vic), (1.6, breathe(vic, .8, 2)), (2.2, vic)]), 2.2, False)
    return C


def lerp_pose(a, b, t, **k):
    q = {c: (lerp(a[c], b[c], t) if c in b and not isinstance(a[c], dict) else a[c]) for c in a}; q.update({c: np.array(v, float) for c, v in k.items()}); return q


# ------------------------------------------------------------------------------------------ baking
ANIMATED_SKIP = ("bow", "limb", "string", "cape", "kacha", "sash")  # solved at runtime in Godot


def bake(rig, o):
    from mathutils import Matrix
    bpy.context.scene.render.fps = FPS; S = Solver(o); rest = {n: np.array(rig.data.bones[n].matrix_local.to_3x3()) for n, *_ in o.bones}; ad = rig.animation_data_create(); names = [b[0] for b in o.bones if not b[0].startswith(ANIMATED_SKIP)]
    for pb in rig.pose.bones: pb.rotation_mode = "QUATERNION"
    for clip, (fn, T, loop) in build_clips().items():
        nf = int(round(T * FPS)); act = bpy.data.actions.new(clip); Q = {n: np.zeros((nf + 1, 4)) for n in names}; L = np.zeros((nf + 1, 3))
        for f in range(nf + 1):
            G, hp = S.solve(fn(f / nf * T if f < nf or not loop else 0.0))
            for n in names:
                i = o.bi[n]; p = S.par[i]; Gp = np.eye(3) if p is None else G[p]; q = Matrix((rest[n].T @ Gp.T @ G[i] @ rest[n]).tolist()).to_quaternion(); q = np.array([q.w, q.x, q.y, q.z]); Q[n][f] = -q if f and np.dot(q, Q[n][f - 1]) < 0 else q
            L[f] = rest["hips"].T @ (hp - S.P0[o.bi["hips"]])
        def fc(path, idx, vals, grp):
            c = act.fcurves.new(path, index=idx, action_group=grp); c.keyframe_points.add(nf + 1); c.keyframe_points.foreach_set("co", np.stack([np.arange(nf + 1), vals], 1).ravel().astype(float)); c.keyframe_points.foreach_set("interpolation", [1] * (nf + 1)); c.update()
        for n in names:
            for k in range(4): fc(f'pose.bones["{n}"].rotation_quaternion', k, Q[n][:, k], n)
        for k in range(3): fc('pose.bones["hips"].location', k, L[:, k], "hips")
        tr = ad.nla_tracks.new(); tr.name = clip; st = tr.strips.new(clip, 0, act); st.name = clip; tr.mute = False
    ad.action = None
