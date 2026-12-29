# The throne hall of Hastinapura, for the scenes where Sanjaya tells Dhritarashtra of the war.
# All light is baked into one picture, so the phone only has to draw it.
#   blender -b -P tools/world/make_palace.py -- <work dir> [texture size] [samples]
#   python3 tools/world/finish_palace.py <work dir>        (cleans the picture, writes it into the game)
# Blender: x to the right, y towards the throne, z up. In the game: x, z = -y.
import bpy, bmesh, math, random, sys
from mathutils import Matrix, Vector
OUT, SIZE, SPP = (sys.argv[sys.argv.index("--") + 1:] + ["2048", "24"])[:3]
SIZE, SPP = int(SIZE), int(SPP)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
random.seed(4)
W, BACK, FRONT, H = 7.0, 7.0, -15.0, 7.6      # half width, throne wall, entrance, height
MATS, PARTS = {}, []


def mat(name, color, rough=.6, metal=0.0, noise=0.0, scale=6.0, second=None, bump=0.0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    b.inputs["Base Color"].default_value = (*color, 1)
    if noise:
        n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = 9; n.inputs["Distortion"].default_value = 1.2
        g = t.nodes.new("ShaderNodeTexCoord"); t.links.new(g.outputs["Object"], n.inputs["Vector"])
        r = t.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = .32; r.color_ramp.elements[1].position = .70
        r.color_ramp.elements[0].color = (*(second or [c * (1 - noise) for c in color]), 1); r.color_ramp.elements[1].color = (*color, 1)
        t.links.new(n.outputs["Fac"], r.inputs["Fac"]); t.links.new(r.outputs["Color"], b.inputs["Base Color"])
        if bump:
            u = t.nodes.new("ShaderNodeBump"); u.inputs["Strength"].default_value = bump; u.inputs["Distance"].default_value = .02
            t.links.new(n.outputs["Fac"], u.inputs["Height"]); t.links.new(u.outputs["Normal"], b.inputs["Normal"])
    MATS[name] = m; return m


STONE = lambda: mat("stone", (.62, .47, .32), .7, 0, .16, 3.0, bump=.3)
RED = lambda: mat("redstone", (.44, .23, .15), .65, 0, .18, 4.0, bump=.25)
GOLD = lambda: mat("gold", (.95, .58, .17), .34, .75, .25, 9.0)
IVORY = lambda: mat("ivory", (.78, .69, .54), .35, 0, .22, 2.2)
DARK = lambda: mat("dark", (.075, .028, .02), .25, 0, .5, 2.6, (.16, .06, .035))
CLOTH = lambda: mat("maroon", (.30, .022, .035), .85, 0, .25, 30)
BLUE = lambda: mat("blue", (.02, .06, .20), .6, 0, .3, 8)


def add(name, verts, faces, m, smooth=False):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.materials.append(m); me.validate()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); PARTS.append(o)
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()
    for p in me.polygons: p.use_smooth = smooth
    return o


def box(x0, x1, y0, y1, z0, z1, m, skip=""):
    v = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
    f = {"l": (0, 1, 3, 2), "r": (4, 6, 7, 5), "f": (0, 4, 5, 1), "b": (2, 3, 7, 6), "d": (0, 2, 6, 4), "u": (1, 5, 7, 3)}
    return add("box", v, [q for k, q in f.items() if k not in skip], m)


def quad(pts, m, flip=False):
    """One open face, looking to where it is seen from."""
    me = bpy.data.meshes.new("quad"); me.from_pydata(pts, [], [(3, 2, 1, 0) if flip else (0, 1, 2, 3)]); me.materials.append(m)
    o = bpy.data.objects.new("quad", me); sc.collection.objects.link(o); PARTS.append(o); return o


def lathe(profile, at, m, seg=20, flute=0.0, smooth=True):
    v, f = [], []
    for r, z in profile:
        for k in range(seg):
            a = 2 * math.pi * k / seg; q = r * (1 - flute * (k % 2)) if flute and .85 < z < 4.0 else r
            v.append((at[0] + q * math.cos(a), at[1] + q * math.sin(a), at[2] + z))
    for i in range(len(profile) - 1):
        for k in range(seg): f.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    return add("lathe", v, f, m, smooth)


def arch(x, y0, y1, z0, top, thick, m, axis="y", cusps=5):
    """A cusped arch in a wall panel from y0 to y1, open below; axis tells which way it runs."""
    n = 40; mid, half = (y0 + y1) / 2, (y1 - y0) / 2; pts = []
    for i in range(n + 1):
        t = math.pi * i / n; r = 1 - .10 * abs(math.sin(cusps * t))
        pts.append((mid - half * .97 * r * math.cos(t), z0 + (top - z0) * .80 * r * math.sin(t) ** .8 if 0 < i < n else z0))
    v, f = [], []
    for s in (-thick / 2, thick / 2):
        for (a, z) in pts: v += [(x + s, a, z), (x + s, a, top)]
    k = 2 * (n + 1)
    for i in range(n):
        a, b = 2 * i, 2 * i + 2
        f += [(a, b, b + 1, a + 1), (k + a, k + a + 1, k + b + 1, k + b), (a, k + a, k + b, b)]
    if axis == "x": v = [(q[1], q[0], q[2]) for q in v]
    o = add("arch", v, f, m)
    return o, pts


def tube(points, r, m, seg=6):
    v, f = [], []
    for i, p in enumerate(points):
        p = Vector(p); d = (Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(i - 1, 0)])).normalized()
        a = d.orthogonal().normalized(); b = d.cross(a)
        v += [tuple(p + (a * math.cos(2 * math.pi * k / seg) + b * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)]
    for i in range(len(points) - 1):
        for k in range(seg): f.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    return add("tube", v, f, m, True)


def drape(x, y0, y1, z, drop, m, side):
    """Cloth hung between two columns, gathered at both ends."""
    v, f = [], []; nx, nz = 40, 8
    for j in range(nz + 1):
        for i in range(nx + 1):
            s, t = i / nx, j / nz; hang = drop * (.35 + .65 * (1 - math.sin(math.pi * s)) ** 1.0 * 1.0) * t + .55 * math.sin(math.pi * s) * (1 - t) * .5
            v.append((x + side * (.05 * math.sin(s * 44 + t) * (.4 + t)), y0 + (y1 - y0) * s, z - hang))
    for j in range(nz):
        for i in range(nx): a = j * (nx + 1) + i; f.append((a, a + 1, a + nx + 2, a + nx + 1))
    add("drape", v, f, m, True)
    tube([v[nz * (nx + 1) + i] for i in range(nx + 1)], .028, GOLD(), 5)


# --- floor: dark and ivory marble squares, and the red carpet up to the throne
floor = bpy.data.materials.new("floor"); floor.use_nodes = True; t = floor.node_tree; b = t.nodes["Principled BSDF"]
g = t.nodes.new("ShaderNodeTexCoord"); c = t.nodes.new("ShaderNodeTexChecker"); c.inputs["Scale"].default_value = 1 / 1.0
n = t.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 2.2; n.inputs["Detail"].default_value = 10; n.inputs["Distortion"].default_value = 2.2
ma = t.nodes.new("ShaderNodeMixRGB"); ma.blend_type = "MULTIPLY"; ma.inputs[0].default_value = .7
c.inputs["Color1"].default_value = (.62, .50, .36, 1); c.inputs["Color2"].default_value = (.20, .075, .045, 1)
off = t.nodes.new("ShaderNodeVectorMath"); off.inputs[1].default_value = (0, 0, .5)
t.links.new(g.outputs["Object"], off.inputs[0]); t.links.new(off.outputs[0], c.inputs["Vector"]); t.links.new(g.outputs["Object"], n.inputs["Vector"])
t.links.new(c.outputs["Color"], ma.inputs[1]); t.links.new(n.outputs["Color"], ma.inputs[2]); t.links.new(ma.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = .16
quad([(-W, FRONT, 0), (W, FRONT, 0), (W, BACK, 0), (-W, BACK, 0)], floor)
box(-1.25, 1.25, FRONT, 3.4, 0, .018, CLOTH(), "dfb"); box(-1.42, -1.25, FRONT, 3.4, 0, .02, GOLD(), "dfb"); box(1.25, 1.42, FRONT, 3.4, 0, .02, GOLD(), "dfb")
for i in range(18):                                             # gold lozenges along its edges
    for s in (-1, 1):
        y = FRONT + .6 + i * 1.0; x = s * 1.02; quad([(x - .10, y, .021), (x, y - .22, .021), (x + .10, y, .021), (x, y + .22, .021)], GOLD())

# --- the dais: three steps, the carpet going up
for i in range(3):
    e = 3.0 - .35 * i; y = 3.4 + .38 * i; box(-e, e, y, BACK, .16 * i, .16 * (i + 1), IVORY(), "db"); box(-e - .02, e + .02, y - .02, BACK, .16 * i + .125, .16 * i + .15, GOLD(), "dbu")
    box(-1.25, 1.25, y - .012, y + .40, .16 * i, .16 * (i + 1) + .014, CLOTH(), "db")
box(-1.25, 1.25, 4.5, BACK - .8, .48, .494, CLOTH(), "db")
D = .48

# --- the throne: seat half a metre high, back like a rising sun
ty = 5.55
box(-.62, .62, ty - .42, ty + .42, D, D + .44, GOLD(), "d"); box(-.66, .66, ty - .46, ty + .46, D, D + .09, GOLD(), "d")
for x in (-.40, 0, .40):
    lathe([(0, -.02), (.13, 0), (.10, .03), (.05, .05), (0, .055)], (0, 0, 0), RED(), 12).matrix_world = Matrix.Translation((x, ty - .42, D + .25)) @ Matrix.Rotation(math.pi / 2, 4, "X")
v, f = [], []                                                    # cushion
for j in range(9):
    for i in range(13):
        a, q = i / 12 * 2 - 1, j / 8 * 2 - 1; v.append((a * .52, ty + q * .37, D + .42 + .085 * ((1 - a ** 6) * (1 - q ** 6)) ** .5))
for j in range(8):
    for i in range(12): k = j * 13 + i; f.append((k, k + 1, k + 14, k + 13))
add("cushion", v, f, CLOTH(), True)
back = [(-.60, .40), (-.66, 1.05), (-.60, 1.35), (-.70, 1.62), (-.46, 1.80), (-.30, 2.06), (0, 2.34), (.30, 2.06), (.46, 1.80), (.70, 1.62), (.60, 1.35), (.66, 1.05), (.60, .40)]
k = len(back); add("back", [(x, ty + .34, D + z) for x, z in back] + [(x, ty + .48, D + z) for x, z in back], [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(i, i + 1, k + i + 1, k + i) for i in range(k - 1)], GOLD())
add("padding", [(x * .74, ty + .32, D + .50 + (z - .4) * .70) for x, z in back] + [(x * .74, ty + .35, D + .50 + (z - .4) * .70) for x, z in back], [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))] + [(i, i + 1, k + i + 1, k + i) for i in range(k - 1)], CLOTH())
tube([(x, ty + .33, D + z) for x, z in back], .035, GOLD(), 8)
for s in (-1, 1):
    tube([(s * .60, ty + .36, D + .80), (s * .60, ty - .30, D + .74), (s * .60, ty - .44, D + .70), (s * .60, ty - .50, D + .60), (s * .60, ty - .44, D + .54), (s * .60, ty - .38, D + .60)], .055, GOLD(), 10)
    lathe([(.05, 0), (.045, .1), (.07, .16), (.04, .22), (.05, .30)], (s * .60, ty - .30, D + .42), GOLD(), 12)
    lathe([(0, 0), (.07, .02), (.10, .08), (.06, .17), (.02, .24), (0, .28)], (s * .66, ty + .41, D + 1.62), GOLD(), 14)
# the royal umbrella over it
lathe([(1.05, 0), (1.06, .05), (.86, .30), (.5, .48), (.12, .58), (.05, .66), (.08, .74), (0, .86)], (0, ty + .1, D + 3.05), CLOTH(), 32)
lathe([(1.07, -.10), (1.08, .06)], (0, ty + .1, D + 3.05), GOLD(), 32); lathe([(.03, 0), (.03, 1.2)], (0, ty + .55, D + 2.0), GOLD(), 8)
for i in range(32):
    a = 2 * math.pi * i / 32; lathe([(0, -.10), (.022, -.06), (.012, 0)], (1.07 * math.cos(a), ty + .1 + 1.07 * math.sin(a), D + 2.95), GOLD(), 6)
# a sun of gold on the wall behind
lathe([(0, .10), (.35, .09), (.55, .05), (.60, 0)], (0, 0, 0), GOLD(), 40).matrix_world = Matrix.Translation((0, BACK - .02, 5.0)) @ Matrix.Rotation(math.pi / 2, 4, "X")
for i in range(32):
    a = 2 * math.pi * i / 32; r = 1.62 if i % 2 else 1.18; d = .07; p = lambda q, e: (q * math.cos(a + e), BACK - .03, 5.0 + q * math.sin(a + e))
    tip = (r * math.cos(a), BACK - .03, 5.0 + r * math.sin(a)); m1 = (.8 * math.cos(a), BACK - .11, 5.0 + .8 * math.sin(a))
    add("ray", [p(.60, -d), p(.60, d), tip, m1], [(0, 3, 2), (3, 1, 2), (0, 1, 3)], GOLD())

# --- walls. Morning comes in from the left (x < 0) through carved windows.
quad([(-W, BACK, 0), (W, BACK, 0), (W, BACK, H), (-W, BACK, H)], RED())
quad([(W, FRONT, 0), (-W, FRONT, 0), (-W, FRONT, H), (W, FRONT, H)], STONE())
quad([(W, BACK, 0), (W, FRONT, 0), (W, FRONT, H), (W, BACK, H)], STONE())
bays = [(-14.4 + 3.5 * i, -14.4 + 3.5 * (i + 1)) for i in range(6)]
z0, z1 = 1.5, 5.4
quad([(-W, FRONT, 0), (-W, BACK, 0), (-W, BACK, z0), (-W, FRONT, z0)], STONE()); quad([(-W, FRONT, z1), (-W, BACK, z1), (-W, BACK, H), (-W, FRONT, H)], STONE())
last = FRONT
for y0, y1 in bays:
    a, e = y0 + .85, y1 - .85
    quad([(-W, last, z0), (-W, a, z0), (-W, a, z1), (-W, last, z1)], STONE()); last = e
    arch(-W, a, e, z0 + 2.2, z1, .3, STONE()); box(-W - .3, -W + .12, a - .1, e + .1, z0 - .12, z0, IVORY(), "l")
    for i in range(1, 6): tube([(-W - .1, a + (e - a) * i / 6, z0), (-W - .1, a + (e - a) * i / 6, z1 - .3)], .022, RED(), 5)
    for i in range(1, 12): tube([(-W - .1, a, z0 + .3 * i), (-W - .1, e, z0 + .3 * i)], .018, RED(), 5)
    arch(W - .04, a, e, z0 + 2.2, z1, .10, IVORY()); quad([(W - .06, e, z0), (W - .06, a, z0), (W - .06, a, z1), (W - .06, e, z1)], BLUE())    # blind niches opposite
    lathe([(0, 0), (.16, .02), (.10, .10), (.22, .38), (.20, .52), (.09, .66), (.13, .74), (.12, .75)], (W - .32, (a + e) / 2, 1.5), GOLD(), 20); box(W - .55, W, a - .1, e + .1, 1.38, 1.5, IVORY(), "r")
quad([(-W, last, z0), (-W, BACK, z0), (-W, BACK, z1), (-W, last, z1)], STONE())
for z, h, m in ((0, .5, RED), (.5, .06, GOLD), (5.85, .10, GOLD), (5.95, .5, BLUE), (6.45, .10, GOLD)):
    for s in (-1, 1): box(min(s * W, s * (W - .07)), max(s * W, s * (W - .07)), FRONT, BACK, z, z + h, m(), "l" if s < 0 else "r")
    box(-W, W, BACK - .07, BACK, z, z + h, m(), "b")
for s in (-1, 1):                                                # lotus rosettes in the blue band
    for i in range(22):
        y = FRONT + .5 + i
        for q in range(6):
            a = q * math.pi / 3; x = s * (W - .085); r = .17
            quad([(x, y, 6.2), (x, y + r * .6 * math.cos(a - .4), 6.2 + r * .6 * math.sin(a - .4)), (x, y + r * math.cos(a), 6.2 + r * math.sin(a)), (x, y + r * .6 * math.cos(a + .4), 6.2 + r * .6 * math.sin(a + .4))], GOLD(), s > 0)

# --- columns, arches between them, cloth, ceiling
PROFILE = [(.48, .30), (.50, .36), (.44, .42), (.50, .52), (.36, .66), (.33, .84), (.30, .9), (.27, 3.95), (.33, 4.0), (.33, 4.08), (.27, 4.14), (.44, 4.42), (.47, 4.52), (.30, 4.66), (.44, 4.78), (.46, 4.84)]
ys = [-14.4 + 3.5 * i for i in range(6)] + [6.6]
for s in (-1, 1):
    x = s * 4.15
    for y in ys:
        box(x - .52, x + .52, y - .52, y + .52, 0, .30, IVORY(), "d"); lathe(PROFILE, (x, y, 0), RED(), 32, .10)
        for r, z in ((.345, 4.04), (.49, 4.47), (.515, .37), (.325, 2.4), (.325, 2.52)): lathe([(r - .03, z - .035), (r, z), (r - .03, z + .035)], (x, y, 0), GOLD(), 28)
        box(x - .42, x + .42, y - .42, y + .42, 4.84, 5.02, IVORY(), "")
    for y0, y1 in zip(ys, ys[1:]):
        o, pts = arch(x, y0 + .30, y1 - .30, 4.9, 6.55, .34, STONE())
        for q in (-.18, .18): tube([(x + q, a, z) for a, z in pts], .03, GOLD(), 6)
        drape(x + s * .22, y0 + .35, y1 - .35, 5.55, 1.9, CLOTH(), s)
    box(x - .3, x + .3, FRONT, BACK, 6.55, H, STONE(), "ufb");
    for q in (-.31, .31): tube([(x + q, FRONT, 6.60), (x + q, BACK, 6.60)], .04, GOLD(), 6)
quad([(-W, FRONT, H), (-W, BACK, H), (W, BACK, H), (W, FRONT, H)], DARK())
for y in ys:
    box(-W, W, y - .16, y + .16, H - .36, H, RED(), "ulr")
    for q in (-.17, .17): tube([(-W, y + q, H - .36), (W, y + q, H - .36)], .03, GOLD(), 5)
for y0, y1 in zip(ys, ys[1:]):
    for x in (-2, 0, 2):
        lathe([(.62, 0), (.60, -.05), (.42, -.05), (.40, -.02), (.18, -.03), (.10, -.12), (0, -.16)], (x, (y0 + y1) / 2, H - .005), GOLD(), 24)
# --- brass lamps: standing by the dais, hanging down the hall
LAMPS = [(-2.3, 3.0, 1.52), (2.3, 3.0, 1.52), (-2.1, 5.9, 2.0), (2.1, 5.9, 2.0)] + [(s * 2.75, y, 1.52) for s in (-1, 1) for y in (-2.1, -9.1)]
for x, y, z in LAMPS:
    b0 = D if y > 4 else 0; h = z - b0
    lathe([(.24, 0), (.25, .04), (.12, .10), (.05, .18), (.035, .5 * h), (.07, .52 * h), (.035, .56 * h), (.03, .86 * h), (.05, .9 * h), (.20, .97 * h), (.22, h), (.15, h - .015), (0, h - .03)], (x, y, b0), GOLD(), 18)

sun = bpy.data.lights.new("sun", "SUN"); sun.energy = 9.0; sun.color = (1, .74, .46); sun.angle = .02
o = bpy.data.objects.new("sun", sun); o.rotation_euler = Vector((.80, .28, -.50)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o)
for x, y, z in LAMPS:
    l = bpy.data.lights.new("lamp", "POINT"); l.energy = 34; l.color = (1, .52, .20); l.shadow_soft_size = .07; o = bpy.data.objects.new("lamp", l); o.location = (x, y, z + .13); sc.collection.objects.link(o)
for x, y, z, e in ((0, 1.5, 6.2, 300), (0, -7, 6.2, 260)):       # what a painter would add: a soft light from above
    l = bpy.data.lights.new("fill", "AREA"); l.energy = e; l.size = 5; l.color = (1, .88, .74); o = bpy.data.objects.new("fill", l); o.location = (x, y, z); sc.collection.objects.link(o)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.42, .55, .85, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 3.0

bpy.ops.object.select_all(action="DESELECT")
for o in PARTS: o.select_set(True)
bpy.context.view_layer.objects.active = PARTS[0]; bpy.ops.object.make_single_user(object=True, obdata=True); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.ops.object.join(); hall = bpy.context.object; hall.name = "palace"
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); hall.data.uv_layers.new(name="bake")
bpy.ops.uv.smart_project(angle_limit=1.1, island_margin=.0006, area_weight=0.0, scale_to_bounds=False); bpy.ops.object.mode_set(mode="OBJECT")
hall.data.calc_loop_triangles(); print("PALACE triangles", len(hall.data.loop_triangles))

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 24
cam.location = (0.4, -8.5, 1.9); cam.rotation_euler = (Vector((0, 5.5, 2.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.use_denoising = False; sc.cycles.max_bounces = 5; sc.cycles.caustics_reflective = False; sc.cycles.sample_clamp_indirect = 4
sc.view_settings.view_transform = "Standard"
sc.cycles.samples = 24; sc.render.resolution_x, sc.render.resolution_y = 800, 450; sc.render.filepath = OUT + "/preview.png"; bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT + "/palace.blend")
if SPP:
    img = bpy.data.images.new("bake", SIZE, SIZE, float_buffer=True)
    for m in hall.data.materials:
        t = m.node_tree; i = t.nodes.new("ShaderNodeTexImage"); i.image = img; t.nodes.active = i
    sc.cycles.samples = SPP; sc.render.bake.view_from = "ACTIVE_CAMERA"; sc.render.bake.margin = 6
    bpy.ops.object.bake(type="COMBINED")
    import numpy as np
    a = np.empty(SIZE * SIZE * 4, np.float32); img.pixels.foreach_get(a); np.save(OUT + "/bake.npy", a.reshape(SIZE, SIZE, 4)[::-1, :, 2::-1])
one = bpy.data.materials.new("palace"); hall.data.materials.clear(); hall.data.materials.append(one)
for p in hall.data.polygons: p.material_index = 0
bpy.ops.export_scene.gltf(filepath=OUT + "/palace.glb", use_selection=True, export_materials="EXPORT", export_normals=False, export_yup=True)
print("PALACE done")
