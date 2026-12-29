"""Two-handed mace (gada) animation set for the melee heroes.

blender -b --factory-startup -P tools/characters/mace_clips.py -- godot/assets/models/bhima.glb [more.glb ...]
Reads the skeleton of each GLB, solves the poses on that hero's proportions and replaces its animations.
Poses are given by the mace itself: G = right-hand grip point, A = shaft direction towards the head;
both hands are then placed on the shaft. Same space as clips.py: +X right, +Y forward, +Z up, metres.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import clips as K
from clips import FIST, RELAX, STAND, V3, Solver, add, breathe, gait, keys, pose, unit
from glbio import Writer, acc, joints, load

C = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)  # solver -> glTF axes
TILT = math.radians(32)  # shaft leans this far from the knuckle line towards the fingers; HeroRig mirrors it (GRIP_TILT)
KEEP = ("dodge_f", "dodge_b", "dodge_l", "dodge_r", "death", "jump", "air", "land")
MACE_FIST = [.75, .92, .92, .92, .92]


class Rest:
    """The part of build_heroes.py's outfit object that Solver needs, read from a finished GLB."""
    def __init__(self, j, B):
        J = joints(j, B); par = {j["nodes"][c]["name"]: n["name"] for n in j["nodes"] for c in n.get("children", [])}; self.R0 = {n: m[:3, :3] / np.linalg.norm(m[:3, :3], axis=0) for n, m in J.items()}
        order = []
        def visit(n):
            if n in order: return
            if par.get(n) in J: visit(par[n])
            order.append(n)
        for n in J: visit(n)
        self.bones = [(n, par[n] if par.get(n) in J else None, C.T @ J[n][:3, 3], C.T @ (J[n][:3, 3] + self.R0[n][:, 1] * .03)) for n in order]; self.bi = {n: i for i, n in enumerate(order)}; self.h = self
        self.k = (C.T @ J["neck"][:3, 3])[2] / 1.617

    def joint(self, name):
        n, s = name.replace("____head", "").split("."); n = {"wrist": "hand"}.get(n, n.replace("-", "_")); return self.bones[self.bi[f"{n}.{s}"]][2]


def palm(S, s):
    """Centre of a closed fist from the wrist, in the (fingers, index side, normal) hand frame."""
    w, m = S.p0("hand." + s), S.p0("finger3_1." + s); H = S.hf[s]; return H.T @ ((m - w) * .92) + V3(0, 0, .036 * (1 if s == "L" else -1))


def hold(S, q):
    """Turn G/A into wrist targets and hand frames."""
    q = dict(q); A = unit(q["A"]); G = q["G"]; yaw = q["hipr"][2] + q["sp"][2]; c, s_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    for s, sx, one in (("R", 1, 1.0), ("L", -1, q["two"])):
        P = G if s == "R" else G - A * q["gap"]; elbow = V3(sx * .27 * c, sx * .27 * s_, 1.18) + V3(0, .0, 0); f = P - elbow; perp = f - A * (f @ A); perp = unit(perp if np.linalg.norm(perp) > .02 else np.cross(A, V3(sx, 0, 0)))
        F = A * math.sin(TILT) + perp * math.cos(TILT); U = A * math.cos(TILT) - perp * math.sin(TILT); M = K.frame(F, U); T = P - M @ palm(S, s) / S.k
        if s == "R": q["hR"], q["oR"] = T, np.stack([F, U])
        else: q["hL"] = q["fhL"] * (1 - one) + T * one; q["oL"] = q["foL"] * (1 - one) + np.stack([F, U]) * one
    return q


def guard_pose(**k): return pose(GUARD, **k)


GUARD = pose(STAND, hip=(.01, .0, -.10), hipr=(4, 0, -30), sp=(8, 0, 8), head=(3, 0, 0), fL=(-.15, .27, 0, -8, 0, 0), fR=(.19, -.25, 0, -58, 0, 0), G=(.17, .35, 1.10), A=(.50, .20, .85), gap=.27, two=1.0,
             fhL=(-.42, .10, 1.10), foL=((-.4, .7, -.3), (.3, .3, .8)), eL=(-.9, -.4, -.5), eR=(.9, -.5, -.35), cL=MACE_FIST, cR=MACE_FIST)


def build():
    g = GUARD; out = {}
    out["m_idle"] = (lambda t: add(breathe(g, t, 2.8), G=(.004 * math.sin(t * 4.488), 0, .012 * math.sin(t * 2.244 - .6)), A=(0, .03 * math.sin(t * 2.244), 0)), 2.8, True)
    def carry(f, T, run):
        def h(t):
            q = f(t); a = 2 * math.pi * t / T; q.update({n: g[n] for n in ("gap", "two", "fhL", "foL", "eL", "eR", "cL", "cR")}); q["G"] = g["G"] + V3(.012 * math.sin(a), .015 * math.cos(a), .018 * math.cos(2 * a)) + (V3(.05, -.04, -.02) if run else 0); q["A"] = unit(g["A"] + (V3(.25, -.55, .1) if run else 0) + V3(.05 * math.sin(a), 0, 0)); q["sp"] = q["sp"] * V3(1, 1, .45) + V3(3, 0, 8); return q
        return h
    for n, dx, dy, v, run, T, hy, ln in (("walk_f", 0, 1, 2.0, 0, .84, -18, 4), ("walk_b", 0, -1, 2.0, 0, .76, -24, 3), ("walk_l", -1, 0, 2.0, 0, .66, -22, 3), ("walk_r", 1, 0, 2.0, 0, .66, -22, 3), ("run_f", 0, 1, 6.5, 1, .52, -10, 15), ("run_b", 0, -1, 6.5, 1, .46, -20, 8), ("run_l", -1, 0, 6.5, 1, .46, -18, 10), ("run_r", 1, 0, 6.5, 1, .46, -18, 10)):
        out["m_" + n] = (carry(gait(dx, dy, v, run, T, hy, ln, (.27 if dy > 0 else .22) if run else .58), T, run), T, True)
    lunge = dict(fL=(-.15, .44, 0, -4, 0, 0), fR=(.17, -.36, 0, -50, 26, 0))
    # light 1: right-to-left swing at the ribs, contact 0.24
    w = guard_pose(hip=(.03, -.07, -.13), hipr=(4, 2, -46), sp=(2, 4, -28), G=(.36, .02, 1.36), A=(.72, -.62, .32)); c = guard_pose(hip=(0, .10, -.16), hipr=(6, 0, -8), sp=(12, 0, 6), G=(.06, .55, 1.22), A=(.18, .98, .06), **lunge)
    t1 = guard_pose(hip=(-.02, .12, -.16), hipr=(6, 0, 14), sp=(12, -4, 26), G=(-.30, .42, 1.16), A=(-.93, .36, .0), **lunge)
    m1 = guard_pose(hip=(.02, .02, -.14), hipr=(5, 1, -30), sp=(8, 2, -12), G=(.34, .32, 1.30), A=(.86, .46, .22))
    out["light1"] = (keys([(0, g), (.14, w), (.20, m1), (.24, c), (.31, t1), (.42, pose(t1, G=(-.33, .36, 1.14), A=(-.95, .10, .02))), (.66, g)]), .66, False)
    # light 2: left-to-right low swing at the thighs, contact 0.24
    w = guard_pose(hip=(-.03, .04, -.20), hipr=(8, -2, 16), sp=(16, -4, 30), G=(-.32, .30, 1.10), A=(-.86, -.42, .10), **lunge); m1 = guard_pose(hip=(-.01, .10, -.24), hipr=(10, 0, 2), sp=(20, 0, 14), G=(-.22, .46, .96), A=(-.80, .58, -.16), **lunge)
    c = guard_pose(hip=(0, .12, -.27), hipr=(10, 0, -14), sp=(22, 2, 0), G=(.05, .54, .90), A=(.0, .94, -.32), **lunge); t2 = guard_pose(hip=(.03, .08, -.22), hipr=(8, 2, -34), sp=(16, 4, -20), G=(.38, .34, .98), A=(.95, .28, .0), **lunge)
    out["light2"] = (keys([(0, g), (.13, w), (.19, m1), (.24, c), (.31, t2), (.42, pose(t2, G=(.42, .24, 1.04), A=(.95, -.12, .12))), (.66, g)]), .66, False)
    # light 3: diagonal overhead, contact 0.34
    w = guard_pose(hip=(.02, -.06, -.04), hipr=(-2, 0, -36), sp=(-10, 0, -14), head=(-2, 0, 0), G=(.20, .02, 1.90), A=(.24, -.86, .42)); m1 = guard_pose(hip=(0, .05, -.10), hipr=(4, 0, -20), sp=(8, 0, -2), G=(.12, .32, 1.84), A=(.12, .42, .90))
    c = guard_pose(hip=(0, .13, -.22), hipr=(10, 0, -8), sp=(24, 0, 6), G=(.02, .56, 1.20), A=(-.02, .98, .02), **lunge); e = guard_pose(hip=(0, .14, -.27), hipr=(12, 0, -4), sp=(32, 0, 8), G=(-.04, .48, .84), A=(-.08, .82, -.56), **lunge)
    out["light3"] = (keys([(0, g), (.19, w), (.27, m1), (.34, c), (.41, e), (.56, e), (.86, g)]), .86, False)
    # heavy: full wind-up and ground-shaking smash, contact 0.56
    w = guard_pose(hip=(.03, -.12, -.06), hipr=(-6, 2, -52), sp=(-14, 4, -26), head=(-2, 0, 0), G=(.24, -.04, 1.92), A=(.30, -.92, .10), fR=(.21, -.36, 0, -66, 0, 0)); m1 = guard_pose(hip=(0, .06, -.04), hipr=(4, 0, -20), sp=(4, 0, -4), G=(.12, .28, 1.92), A=(.10, .30, .95), fL=(-.15, .50, .05, -4, 0, 10), fR=(.17, -.34, 0, -50, 24, 0))
    e = guard_pose(hip=(0, .20, -.38), hipr=(16, 0, -6), sp=(36, 0, 4), head=(12, 0, 0), G=(.0, .60, .70), A=(-.02, .88, -.46), fL=(-.16, .54, 0, -4, 0, 0), fR=(.17, -.40, 0, -44, 40, 0)); c = pose(e, hip=(0, .16, -.28), sp=(24, 0, 2), G=(.0, .62, 1.12), A=(0, .99, .05))
    HV = [(0, g), (.24, w), (.38, pose(w, G=(.25, -.06, 1.94))), (.48, m1), (.54, c), (.60, e), (.82, e), (1.2, g)]; out["heavy"] = (keys(HV), 1.2, False)
    # leap: airborne from 0.18, contact 0.66 (gameplay carries the body)
    cr = guard_pose(hip=(0, -.04, -.34), hipr=(14, 0, -30), sp=(26, 0, -4), G=(.22, .14, 1.12), A=(.5, -.5, .6)); air = pose(w, hip=(0, .02, .02), hipr=(-4, 0, -30), sp=(-16, 0, -10), fL=(-.13, .20, .34, -6, 20, 0), fR=(.17, -.36, .22, -40, 52, 0))
    out["leap"] = (keys([(0, g), (.13, cr), (.26, air), (.50, pose(air, G=(.22, -.06, 1.95))), (.60, pose(m1, fL=(-.15, .46, .06, -4, 0, 0))), (.66, c), (.72, e), (.95, e), (1.3, g)]), 1.3, False)
    # block, and what happens on it
    b = guard_pose(hip=(.0, -.03, -.17), hipr=(4, 0, -26), sp=(4, 0, 12), head=(8, 0, 0), G=(.17, .44, 1.34), A=(-.66, .10, .74), gap=.27)
    out["block"] = (lambda t: breathe(b, t, 2.0, .6), 2.0, True)
    out["block_hit"] = (keys([(0, b), (.06, pose(b, hip=(.01, -.13, -.21), sp=(-6, 0, 16), G=(.15, .33, 1.32), A=(-.72, -.10, .68))), (.32, b)]), .32, False)
    out["parry"] = (keys([(0, b), (.09, pose(b, hip=(0, .07, -.18), hipr=(6, 0, -6), sp=(8, 0, 30), G=(-.14, .52, 1.42), A=(-.62, .55, .56), **lunge)), (.20, pose(b, hipr=(4, 0, 0), sp=(4, 0, 34), G=(-.24, .46, 1.46), A=(-.90, .10, .42))), (.46, g)]), .46, False)
    # reactions
    for n, s in (("m_hit_l", 1), ("m_hit_r", -1)):
        out[n] = (keys([(0, g), (.07, guard_pose(hip=(-.05 * s, -.10, -.14), hipr=(-4, -5 * s, -30 - 14 * s), sp=(-10, -12 * s, 8 - 26 * s), head=(-8, -10 * s, -22 * s), G=(.17 - .05 * s, .28, 1.08), A=(.4, .1, .9))), (.17, guard_pose(hip=(-.04 * s, -.09, -.16), sp=(4, -8 * s, 8 - 14 * s), head=(8, -6 * s, -8 * s), G=(.16, .30, 1.05))), (.42, g)]), .42, False)
    r1 = guard_pose(hip=(.03, -.24, -.16), hipr=(-14, 4, -40), sp=(-24, 8, -22), head=(-22, 6, -10), G=(.44, .02, 1.28), A=(.82, -.50, .28), two=0.0, fhL=(-.56, .10, 1.36), fL=(-.15, .12, .05, -8, 0, 18), fR=(.21, -.46, 0, -62, 0, 0))
    r2 = guard_pose(hip=(-.04, -.16, -.28), hipr=(12, -6, -34), sp=(26, -8, 4), head=(28, -8, 6), G=(.34, .26, .84), A=(.42, .55, -.72), two=0.0, fhL=(-.30, .40, .84))
    out["stagger"] = (keys([(0, g), (.12, r1), (.30, r1), (.58, r2), (.80, r2), (1.1, g)]), 1.1, False)
    # specials: Bhima roars and brings the mace down on the earth (contact 0.92); Duryodhana hardens (peak 0.55)
    ro = guard_pose(hip=(0, -.04, -.12), hipr=(-6, 0, -14), sp=(-18, 0, 0), head=(-20, 0, 0), G=(.52, .12, 1.52), A=(.45, .0, .9), two=0.0, fhL=(-.56, .14, 1.42), foL=((-.4, .3, .8), (.3, .8, .2)), fL=(-.20, .16, 0, 8, 0, 0), fR=(.22, -.16, 0, -46, 0, 0))
    e2 = pose(e, hip=(0, .20, -.46), sp=(42, 0, 0), G=(.0, .56, .62), A=(0, .84, -.54)); out["quake"] = (keys([(0, g), (.24, ro), (.52, pose(ro, sp=(-20, 0, 0), G=(.52, .10, 1.55))), (.74, w), (.86, m1), (.92, c), (.97, e2), (1.3, e2), (1.7, g)]), 1.7, False)
    v0 = guard_pose(hip=(0, 0, -.16), hipr=(6, 0, -10), sp=(16, 0, 0), head=(18, 0, 0), G=(.20, .40, 1.20), A=(0, .05, 1), gap=.24); v1 = guard_pose(hip=(0, 0, -.04), hipr=(-4, 0, -4), sp=(-12, 0, 0), head=(-14, 0, 0), G=(.40, .16, 1.62), A=(.2, .05, .98), two=0.0, fhL=(-.42, .30, 1.10), foL=((.6, .5, .3), (.2, -.2, 1)), cL=FIST, fL=(-.19, .13, 0, 8, 0, 0), fR=(.21, -.13, 0, -44, 0, 0))
    out["vajra"] = (keys([(0, g), (.22, v0), (.50, v1), (.86, pose(v1, G=(.40, .16, 1.65)))] + [(1.2, g)]), 1.2, False)
    vic = guard_pose(hip=(0, 0, -.02), hipr=(-3, 0, -10), sp=(-8, 0, 0), head=(-14, 0, 0), G=(.34, .10, 1.96), A=(.14, .0, .99), two=0.0, fhL=(-.40, .02, 1.04), foL=((.6, .4, -.4), (.2, .4, .8)), cL=FIST, fL=(-.17, .13, 0, 6, 0, 0), fR=(.19, -.13, 0, -42, 0, 0))
    out["victory"] = (keys([(0, g), (.35, v0), (.75, pose(vic, G=(.34, .10, 1.99))), (1.1, vic), (1.7, breathe(vic, .8, 2)), (2.3, vic)]), 2.3, False)
    kn = pose(r2, hip=(0, -.10, -.40), hipr=(16, 0, -26), G=(.38, .24, .74), A=(.3, .6, -.75), fL=(-.13, .28, 0, -10, 0, 0), fR=(.15, -.36, .02, -25, 58, 0)); out["stun"] = (lambda t: add(kn, sp=(3 * math.sin(t * math.pi), 5 * math.sin(t * math.pi + 1), 0), head=(3 * math.sin(t * math.pi - .6), 10 * math.sin(t * math.pi), 0)), 2.0, True)
    return out


def quats(R):
    q = np.array([K._quat(m) for m in R]); 
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0: q[i] = -q[i]
    return q[:, [1, 2, 3, 0]].astype(np.float32)


def bake(path, clips=None):
    """clips: another set {name: (pose at time t, seconds, loops)} in place of the mace set."""
    j, B = load(path); o = Rest(j, B); S = Solver(o); node = {n["name"]: i for i, n in enumerate(j["nodes"])}; names = [b[0] for b in o.bones if not b[0].startswith(K.ANIMATED_SKIP)]; old = K.build_clips(); allc = clips or {**{n: old[n] for n in KEEP}, **build()}
    # copy everything except the old animations
    used = set()
    for m in j["meshes"]:
        for p in m["primitives"]: used |= set(p["attributes"].values()) | {p["indices"]}
    used |= {s["inverseBindMatrices"] for s in j["skins"]}; W = Writer(); remap = {}
    for i in sorted(used):
        a = j["accessors"][i]; x = acc(j, B, i); tgt = j["bufferViews"][a["bufferView"]].get("target"); remap[i] = W.add(x, a["type"], tgt); W.j["accessors"][-1].update({k: a[k] for k in ("min", "max", "normalized") if k in a})
    for m in j["meshes"]:
        for p in m["primitives"]: p["attributes"] = {k: remap[v] for k, v in p["attributes"].items()}; p["indices"] = remap[p["indices"]]
    for s in j["skins"]: s["inverseBindMatrices"] = remap[s["inverseBindMatrices"]]
    anims = []
    for name, (fn, T, loop) in allc.items():
        nf = int(round(T * K.FPS)); L = np.zeros((nf + 1, 3)); Q = {n: [] for n in names}
        for f in range(nf + 1):
            q = fn(f / nf * T if f < nf or not loop else 0.0); q = hold(S, q) if "G" in q else q if clips else dict(q, cR=np.array(MACE_FIST)); G, hp = S.solve(q); L[f] = C @ hp
            for n in names:
                i = o.bi[n]; p = S.par[i]; g = C @ G[i] @ C.T @ o.R0[n]; Q[n].append((np.eye(3) if p is None else C @ G[p] @ C.T @ o.R0[o.bones[p][0]]).T @ g)
        t = W.add((np.arange(nf + 1) / nf * T).astype(np.float32), "SCALAR", minmax=True); an = {"name": name, "channels": [], "samplers": []}
        def ch(n, prop, x, ty): an["samplers"].append({"input": t, "interpolation": "LINEAR", "output": W.add(x.astype(np.float32), ty)}); an["channels"].append({"sampler": len(an["samplers"]) - 1, "target": {"node": node[n], "path": prop}})
        ch("hips", "translation", L, "VEC3")
        for n in names: ch(n, "rotation", quats(Q[n]), "VEC4")
        anims.append(an)
    for k in ("nodes", "scene", "scenes", "skins", "materials", "meshes"): W.j[k] = j[k]
    W.j["animations"] = anims; W.save(path); print("CLIPS", os.path.basename(path), len(anims), "clips", os.path.getsize(path) // 1024, "KB")


if __name__ == "__main__":
    for p in sys.argv[sys.argv.index("--") + 1:]: bake(p)
