"""Look definitions for the six heroes (body morphs, proportions, wardrobe)."""
M = "macrodetails_"


def macro(age, muscle, height=0.0, ideal=.75, race=(.75, .15, .10)):
    """MakeHuman macro mix. age 0 young..1 old, muscle 0 average..1 max."""
    out = {}
    for a, wa in (("young", 1 - age), ("old", age)):
        for r, wr in zip(("caucasian", "african", "asian"), race): out[f"{M}{r}-male-{a}"] = wa * wr
        for m, wm in (("maxmuscle", muscle), ("averagemuscle", 1 - muscle)):
            out[f"{M}universal-male-{a}-{m}-averageweight"] = wa * wm
            out[f"{M}proportions_male-{a}-{m}-averageweight-idealproportions"] = wa * wm * ideal
            out[f"{M}height_male-{a}-{m}-averageweight-maxheight"] = wa * wm * height
    return {k: v for k, v in out.items() if abs(v) > 1e-4}


HEROES = {
    "arjuna": dict(
        height=1.82, morphs={**macro(.0, .72, .25), "nose_nose-hump-incr": .25, "nose_nose-width1-decr": .3, "head_head-oval": .5, "chin_chin-bones-incr": .2, "eyebrows_eyebrows-trans-down": .3, "torso_torso-vshape-incr": .6, "armslegs_*-upperarm-shoulder-muscle-incr": .3},
        hair="hair_long01", brow="eyebrows_eyebrow010", crown="mukut", torso="tunic", cross_belt=True, collar=True, pauldron=2, cape=True, sash=True, earring="drop", beard=None, moustache=0, bow="gandiva"),
    "karna": dict(
        height=1.90, morphs={**macro(.05, .95, .35), "nose_nose-hump-incr": .35, "chin_chin-width-incr": .45, "chin_chin-bones-incr": .6, "chin_chin-prominent-incr": .3, "cheek_*-cheek-bones-incr": .4, "eyebrows_eyebrows-trans-down": .5, "head_head-rectangular": .4, "torso_torso-vshape-incr": .9, "torso_torso-muscle-pectoral-incr": .4, "armslegs_*-upperarm-shoulder-muscle-incr": .6},
        hair="hair_long01", brow="eyebrows_eyebrow010", crown=None, torso="cuirass", collar=False, pauldron=2, cape=True, clasp=True, earring="sun", necklace="gem", beard=None, moustache=0, bow="vijaya"),
    "bhishmacharya": dict(
        height=1.93, morphs={**macro(.72, .80, .4), "nose_nose-hump-incr": .5, "nose_nose-scale-vert-incr": .2, "cheek_*-cheek-bones-incr": .3, "head_head-rectangular": .35, "eyebrows_eyebrows-trans-down": .4, "torso_torso-vshape-incr": .7, "armslegs_*-upperarm-shoulder-muscle-incr": .4},
        hair="hair_long01", brow="eyebrows_eyebrow001", crown="mukut", torso="cuirass", collar=True, pauldron=3, cape=True, shawl=True, earring="drop", necklace="pearl", beard="grand", moustache=1.0, bow="silver"),
    "dronacharya": dict(
        height=1.80, morphs={**macro(.62, .85, .05), "nose_nose-hump-incr": .4, "nose_nose-width2-incr": .3, "head_head-square": .3, "cheek_*-cheek-bones-incr": .3, "eyebrows_eyebrows-trans-down": .5, "torso_torso-vshape-incr": .5},
        hair="hair_rehmanpolanski_hair_bun_brown", brow="eyebrows_eyebrow001", crown=None, tilak=True, torso="cuirass", collar=False, cross_belt=True, pauldron=3, shawl=True, cape=False, sash=True, clasp=True, earring="ring", necklace="rudraksha", beard="full", moustache=1.0, bow="recurve"),
    "kripacharya": dict(
        height=1.84, morphs={**macro(.40, .82, .15), "nose_nose-hump-incr": .3, "head_head-oval": .4, "chin_chin-width-incr": .2, "eyebrows_eyebrows-trans-down": .3, "torso_torso-vshape-incr": .6},
        hair="hair_rehmanpolanski_hair_bun_brown", brow="eyebrows_eyebrow010", crown="tiara", torso="cuirass", sleeves=True, collar=False, pauldron=2, mantle=True, cape=True, earring="ring", necklace="rudraksha", beard="trim", moustache=.9, bow="ash"),
    # Drona's son: born with a gem on his brow, a part-incarnation of Rudra.
    "ashwatthama": dict(
        height=1.87, morphs={**macro(.10, .90, .30), "nose_nose-hump-incr": .45, "nose_nose-width1-decr": .15, "chin_chin-bones-incr": .5, "chin_chin-prominent-incr": .2, "cheek_*-cheek-bones-incr": .6, "eyebrows_eyebrows-trans-down": .7, "head_head-diamond": .35, "torso_torso-vshape-incr": .85, "armslegs_*-upperarm-shoulder-muscle-incr": .5},
        hair="hair_long01", brow="eyebrows_eyebrow010", crown="mani", mane=True, torso="cuirass", sleeves=True, collar=True, cross_belt="x", pauldron=3, clasp=True, cape=True, sash=True, earring=None, beard="short", moustache=.8, bow="rudra"),
}
