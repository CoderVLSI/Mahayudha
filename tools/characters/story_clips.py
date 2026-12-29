"""Clips for story people without a weapon in their hands: the archer set, with calm standing, walking and speaking.

blender -b --factory-startup -P tools/characters/story_clips.py -- godot/assets/models/krishna.glb [more.glb ...]
New clips: talk, bless (open palm raised), raise (finger to the sky), fold (palms together), sit (whole body, on a seat 0.50 m high). HeroRig blends them over the upper body.
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import clips as K
from clips import V3, add, breathe, gait, keys, pose
from mace_clips import bake

SOFT = [.12, .16, .22, .28, .34]; FLAT = [.10, .03, .03, .05, .08]
CALM = pose(K.STAND, hip=(.012, 0, -.012), hipr=(0, 0, -4), sp=(1, 0, 2), head=(2, 0, 0), fL=(-.115, .05, 0, 10, 0, 0), fR=(.125, -.05, 0, -22, 0, 0),
            hL=(-.315, .07, .955), oL=((.06, .22, -1), (.05, 1, .2)), eL=(-.5, -1, 0), cL=SOFT, hR=(.315, .06, .955), oR=((-.06, .22, -1), (-.05, 1, .2)), eR=(.5, -1, 0), cR=SOFT)
OPEN = pose(CALM, hR=(.27, .36, 1.17), oR=((.10, .90, .30), (.90, -.10, .35)), eR=(.55, -.9, -.6), cR=SOFT, sp=(2, 0, 6))  # palm up, offering the thought
POINT = pose(OPEN, hR=(.20, .40, 1.27), oR=((-.15, .75, .62), (.55, .05, .60)), cR=[.45, .10, .35, .55, .65], head=(4, 2, -3))
BLESS = pose(CALM, hR=(.265, .27, 1.375), oR=((.03, .14, 1), (-1, .1, .03)), eR=(.55, -.6, -1), cR=FLAT, sp=(-1, 0, 4), head=(5, 0, 0))
RAISE = pose(CALM, hR=(.30, .10, 1.93), oR=((.02, .06, 1), (-1, .15, .02)), eR=(1, .1, -.2), cR=[.55, .02, .75, .85, .85], sp=(-3, -3, 6), head=(-2, 0, 0))  # the discus turns on the raised finger
FOLD = pose(CALM, hR=(.030, .215, 1.215), oR=((-.02, .50, .86), (-.05, -.86, .50)), eR=(1, -.25, -.55), cR=FLAT, hL=(-.030, .215, 1.215), oL=((.02, .50, .86), (.05, -.86, .50)), eL=(-1, -.25, -.55), cL=FLAT, sp=(5, 0, 2), head=(12, 0, 0))

SEAT = pose(CALM, hip=(0, 0, -.345), hipr=(-3, 0, 0), sp=(3, 0, 0), head=(5, 0, 0), rel=0, fL=(-.150, .430, 0, 7, 0, 0), fR=(.150, .430, 0, -7, 0, 0), kL=-.10, kR=.10,
            hL=(-.195, .300, .745), oL=((.10, 1, -.16), (1, -.10, .12)), eL=(-1, -.5, .1), cL=SOFT, hR=(.195, .300, .745), oR=((-.10, 1, -.16), (-1, -.10, .12)), eR=(1, -.5, .1), cR=SOFT)  # on a seat half a metre high


def stroll(name, dx, dy, T, st=.58):
    f = gait(dx, dy, 2.0, 0, T, 0, 3, st)
    def g(t):
        q = f(t); a = 2 * math.pi * ((t / T) % 1); sw = math.sin(a + .3) * (1 if dy >= 0 else -1) * max(abs(dy), .3)
        for s, x, w in (("L", -1, sw), ("R", 1, -sw)): q["h" + s] = V3(x * .315, .06 + .15 * w, .955 + .035 * abs(w)); q["o" + s] = np.array(((-x * .06, .22 + .25 * w, -1), (-x * .05, 1, .2))); q["e" + s] = V3(x * .5, -1, 0); q["c" + s] = np.array(SOFT)
        return q
    return g, T, True


def build():
    C = K.build_clips(); C["idle"] = (lambda t: breathe(CALM, t, 4.0, .7), 4.0, True)
    for n, dx, dy, T in (("walk_f", 0, 1, .92), ("walk_b", 0, -1, .84), ("walk_l", -1, 0, .70), ("walk_r", 1, 0, .70)): C[n] = stroll(n, dx, dy, T)
    talk = keys([(0, OPEN), (.8, add(OPEN, hR=(.03, .03, .05))), (1.7, POINT), (2.5, add(POINT, hR=(-.01, .03, -.05))), (3.4, add(OPEN, hR=(.05, -.03, -.03), head=(0, 1, 4))), (4.8, OPEN)]); C["talk"] = (talk, 4.8, True)
    C["bless"] = (lambda t: breathe(BLESS, t, 4.0, .7), 4.0, True); C["raise"] = (lambda t: breathe(RAISE, t, 4.0, .4), 4.0, True); C["fold"] = (lambda t: breathe(FOLD, t, 4.0, .4), 4.0, True)
    C["sit"] = (lambda t: pose(breathe(SEAT, t, 4.0, .5), hip=SEAT["hip"], hL=SEAT["hL"], hR=SEAT["hR"]), 4.0, True); return C


if __name__ == "__main__":
    for p in sys.argv[sys.argv.index("--") + 1:]: bake(p, build())
