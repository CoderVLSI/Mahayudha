"""Dhritarashtra and Sanjaya for the palace: stand-ins made from the owner's Yudhishthira until their own models arrive.

fit_story.py calls disguise(): it drops the royal pieces, dyes the cloth, and adds beard, turban and prayer beads here.
Colours are linear RGB; a dye is (colour, metallic, roughness) by material name. Metres, y up, facing -z, as the originals.
"""
import numpy as np
import trimesh

WHITE = (.56, .54, .50); GREY = (.26, .25, .24)
MAROON = ((.120, .006, .012), 0, .62); WINE = ((.050, .004, .012), 0, .70); OLDGOLD = ((.62, .30, .055), 1, .34); RUBY = ((.40, .004, .010), .1, .16)
OCHRE = ((.46, .175, .030), 0, .85); CREAM = ((.70, .62, .47), 0, .88); EARTH = ((.24, .080, .018), 0, .88)
LOOKS = {
    "dhritarashtra": {"from": "yudhishthira", "beard": .85, "hair": WHITE, "tint": (.92, .93, .97), "length": .185, "locks": 190, "drop": (),
                      "dye": {"Repoussé": WINE, "Hammered gold": MAROON, "Chased gold": OLDGOLD, "Benares": WINE, "Jasmine": MAROON, "Malachite": RUBY, "Garnet": RUBY,
                              "Amber": ((.50, .55, .57), 0, .25), "Kohl": ((.36, .40, .42), 0, .3), "Sclera": ((.66, .60, .55), 0, .3)},
                      "crown": {"Repoussé": MAROON, "Hammered gold": OLDGOLD, "Chased gold": ((.80, .47, .11), 1, .26)}},
    "sanjaya": {"from": "yudhishthira", "beard": .80, "hair": GREY, "tint": (1.10, 1.08, 1.02), "length": .085, "locks": 130, "drop": ("Dharma", "Keyura", "Kirita", "Kundala"),
                "dye": {"Repoussé": EARTH, "Hammered gold": OCHRE, "Chased gold": EARTH, "Benares": OCHRE, "Jasmine": CREAM, "Malachite": EARTH, "Garnet": ((.62, .36, .12), 0, .8)}},
}
KEEP = ("Beard", "Turban", "Beads")  # made at their final size: not thinned


def dye(who, part, name):
    k = LOOKS.get(who)
    if not k: return None
    if part.startswith("Kirita") and name in k.get("crown", {}): return k["crown"][name]
    if name in ("Midnight", "Silk black"): return k["hair"], 0, .62
    return k["dye"].get(name)


def tube(path, radius, sides=5):
    """A closed lock of hair or roll of cloth along `path`."""
    P = np.asarray(path, float); t = np.gradient(P, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); a = np.cross(t, [0, 0, 1.0]); bad = np.linalg.norm(a, axis=1) < .1; a[bad] = np.cross(t[bad], [1.0, 0, 0]); a /= np.linalg.norm(a, axis=1, keepdims=True); b = np.cross(t, a)
    th = np.arange(sides) * 2 * np.pi / sides; V = (P[:, None] + (a[:, None] * np.cos(th)[None, :, None] + b[:, None] * np.sin(th)[None, :, None]) * np.asarray(radius)[:, None, None]).reshape(-1, 3); n = len(P); i, k = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing="ij"); q = (k + 1) % sides
    A, B, C, D = i * sides + k, i * sides + q, (i + 1) * sides + k, (i + 1) * sides + q; return V, np.concatenate([np.stack([A, C, B], -1).reshape(-1, 3), np.stack([B, C, D], -1).reshape(-1, 3)])


def piece(name, parts, colours, rough, body, head=None):
    """An object like those of fit_story.gather(); bound to the bone `head`, or to whatever the nearest skin follows."""
    V = np.concatenate([p[0] for p in parts]); o = np.cumsum([0] + [len(p[0]) for p in parts]); I = np.concatenate([p[1] + k for p, k in zip(parts, o)]); m = trimesh.Trimesh(V, I, process=False); C = np.concatenate([np.broadcast_to(c, (len(p[0]), 3)) for p, c in zip(parts, colours)]); n = len(V)
    if head is None:
        from scipy.spatial import cKDTree
        q = cKDTree(body[1]).query(V)[1]; J, W = body[5][q], body[6][q]
    else: J = np.zeros((n, 4), int); J[:, 0] = head; W = np.zeros((n, 4)); W[:, 0] = 1
    return [name, V, np.array(m.vertex_normals), C.astype(float).copy(), np.tile([0, rough], (n, 1)).astype(float), J, W, I, np.zeros(n, bool)]


def front(objs, x, y):
    """The foremost surface at each (x, y)."""
    off = np.cumsum([0] + [len(o[1]) for o in objs]); R = trimesh.ray.ray_pyembree.RayMeshIntersector(trimesh.Trimesh(np.concatenate([o[1] for o in objs]), np.concatenate([o[7] + k for o, k in zip(objs, off)]), process=False), scale_to_box=False)
    s = np.stack([x, y, np.full(len(x), -1.0)], 1); h, r, _ = R.intersects_location(s, np.tile([0, 0, 1.0], (len(s), 1)), multiple_hits=False); z = np.full(len(x), 9.0); z[r] = h[:, 2]; return z


def beard(k, body, objs, head):
    rng = np.random.default_rng(4); P, N = body[1], body[2]; x = np.abs(P[:, 0]); y, z = P[:, 1], P[:, 2]
    line = np.interp(x, [0, .018, .030, .045, .058, .070, .080], [1.628, 1.630, 1.638, 1.650, 1.668, 1.695, 1.715]); able = (y < line) & (y > 1.590) & (z < .01) & (z > -.2) & (N[:, 2] < .35) & (x < .085)
    q = np.nonzero(able)[0]; pick = [q[np.argmin(P[q, 2])]]; d = np.full(len(q), 9.0)
    for _ in range(k["locks"] - 1): d = np.minimum(d, np.linalg.norm(P[q] - P[pick[-1]], axis=1)); pick.append(q[np.argmax(d)])
    parts, cols = [], []; s = np.linspace(0, 1, 9)
    for i in pick:
        p, n = P[i], N[i]; w = np.exp(-(p[0] / .046) ** 2); L = k["length"] * (.22 + .78 * w) * rng.uniform(.80, 1.05); f = rng.uniform(0, 6.28); r = .0062 * rng.uniform(.8, 1.2) * (.75 + .5 * w)
        X = p[0] * (1 - .45 * s ** 1.5 * w) + .004 * np.sin(5 * s + f) * s; Y = p[1] - .002 - L * s ** 1.15; Z = p[2] + (n[2] * .012 - .012 * w) * np.sin(np.pi * np.minimum(s * 1.2, 1) * .5) + .003 * np.cos(6 * s + f) * s
        parts.append([np.stack([X, Y, Z], 1), r * (1 - s ** 2.2) ** .8 + .0008]); cols.append(np.array(k["hair"]) * rng.uniform(.72, 1.18))
    A = np.concatenate([p[0] for p in parts]); zf = front(objs, A[:, 0], A[:, 1]).reshape(len(parts), -1)
    for p, zz in zip(parts, zf): 
        gap = np.interp(p[0][:, 1], [1.55, 1.60], [.032, .006]); z = np.minimum(p[0][:, 2], np.where(zz < 5, zz - gap, 9)); z[0] = p[0][0, 2]
        for i in range(7, 0, -1): z[i] = min(z[i], z[i + 1] + 1.1 * np.linalg.norm(p[0][i + 1, :2] - p[0][i, :2]))  # falls over the collar in a slope
        p[0][:, 2] = z
    return piece("Beard", [tube(a, b) for a, b in parts], cols, .66, body, head)


def turban(body, head):
    """Cloth wound round the head: rolls that climb and tilt, over a cap."""
    rng = np.random.default_rng(2); parts, cols = [], []; c = np.array([0, 0, -.030]); th = np.linspace(np.pi - .06, 3 * np.pi + .06, 57)
    for i in range(11):
        u = i / 10; g = np.cos(u * 1.18) ** .8; tilt = (.20 if i % 2 else -.16) * (1 - .5 * u); y = 1.782 + .112 * np.sin(u * 1.45); a, b, r = .108 * g + .012, .128 * g + .012, .021 - .004 * u
        X = c[0] + a * np.sin(th); Z = c[2] - b * np.cos(th); Y = y + tilt * X + .014 * np.cos(th) * (1 - u) + .002 * np.sin(5 * th + i)
        parts.append(tube(np.stack([X, Y, Z], 1), r * (1 + .10 * np.sin(3 * th + i)), 9)); cols.append(np.array((.72, .65, .52) if i % 4 != 2 else OCHRE[0]) * rng.uniform(.93, 1.05))
    s = trimesh.creation.uv_sphere(count=[14, 24]); V = s.vertices[:, [0, 2, 1]] * [.112, .105, .130] + [0, 1.792, -.030]; keep = (V[s.faces][:, :, 1] > 1.775).all(1); parts.append((V, s.faces[keep][:, ::-1])); cols.append(np.array((.66, .59, .47)))
    return piece("Turban", parts, cols, .9, body, head)


def beads(body, objs):
    """A string of rudraksha: round the neck, down to the breastbone."""
    t = np.linspace(-1, 1, 200); x = .100 * np.sin(t * np.pi / 2); y = 1.535 - .275 * np.cos(t * np.pi / 2) ** .75; z = front([o for o in objs if o[0] == "Body"], x, y) - .008; P = np.stack([x, y, z], 1)
    e = np.linspace(0, np.pi, 60); a, b = P[-1], P[0]; back = np.stack([.100 * np.cos(e), 1.535 + .020 * np.sin(e), (a[2] + b[2]) / 2 + (.075 - (a[2] + b[2]) / 2) * np.sin(e)], 1); P = np.concatenate([P, back[1:-1], P[:1]]); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    n = int(d[-1] / .0142); at = np.stack([np.interp(np.arange(n) / n * d[-1], d, P[:, k]) for k in range(3)], 1); s = trimesh.creation.icosphere(subdivisions=1, radius=.0076); parts = [(s.vertices + p, s.faces) for p in at]; m = int(np.argmin(at[:, 1])); parts[m] = (s.vertices * 1.7 + at[m] - [0, .004, .004], s.faces)
    return piece("Beads", parts, [np.array((.115, .032, .012)) * (.8 + .4 * (i % 3) / 2) for i in range(n)], .55, body)


def loosen(o, bones):
    """The cloth round the hips follows the thighs in front, so that they can sit down."""
    x, y, z = o[1].T; w = np.interp(y, [.80, .98], [.85, 0]) * np.interp(z, [-.04, .07], [1, 0]) * np.interp(np.abs(x), [.09, .16], [0, 1]); X = np.zeros((len(x), len(bones)))
    for i in range(4): X[np.arange(len(x)), o[5][:, i]] += o[6][:, i]
    X *= 1 - w[:, None]; X[:, bones.index("upperleg01.L")] += w * (x < 0); X[:, bones.index("upperleg01.R")] += w * (x >= 0); o[5] = np.argsort(-X, 1)[:, :4]; o[6] = np.take_along_axis(X, o[5], 1); o[6] /= o[6].sum(1, keepdims=True)


def disguise(who, objs, bones):
    k = LOOKS[who]; head = bones.index("head"); loosen(next(o for o in objs if o[0] == "Kamarband"), bones); objs = [o for o in objs if not o[0].startswith(k["drop"] or ("-",))]; body = next(o for o in objs if o[0] == "Body")
    if who == "sanjaya":
        hair = next(o for o in objs if o[0].startswith("Yamuna")); P = hair[1]; m = np.clip((P[:, 1] - 1.735) / .03, 0, 1)[:, None]; c = np.array([0, 1, -.03]) * [1, 0, 1] + [0, 0, 0]; q = (P - c) * [1, 0, 1]; r = np.linalg.norm(q / [.104, 1, .124], axis=1, keepdims=True); hair[1] = P - q * (1 - 1 / np.maximum(r, 1)) * m  # under the turban
        extra = [turban(body, head), beads(body, objs)]
    else: extra = []
    return objs + extra + [beard(k, body, objs, head)]
