"""Foot soldiers for the armies in the distance: the owner's heroes, posed, thinned and given spear and shield.

blender -b --python-exit-code 1 --python tools/world/make_soldiers.py
Colours are baked into the vertices (alpha 0 marks the spear, which the army shader raises), so a whole army is one draw call.
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "characters"))
import bpy
import numpy as np
from mathutils.kdtree import KDTree
from PIL import Image
from glbio import Writer

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); HERO = os.path.join(ROOT, "godot/assets/models"); TEX = os.path.join(ROOT, "godot/assets/textures/heroes")
SIDES = {"soldier_pandava": ("arjuna", (.20, .34, .62), "idle"), "soldier_kaurava": ("karna", (.58, .10, .08), "idle")}
FLAT = {"w_gold": (.62, .44, .17), "gold": (.62, .44, .17), "w_silver": (.55, .56, .58), "w_dark": (.10, .08, .07), "w_gem": (.5, .1, .1), "leather": (.25, .14, .08), "wood": (.3, .2, .12), "feather": (.6, .58, .5)}
BUDGET = 900


def tube(a, b, r0, r1, n, col, alpha):
    a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a); s = np.cross(d, [1, 0, .3]); s /= np.linalg.norm(s); t = np.cross(d, s); P, C, I = [], [], []
    for p, r in ((a, r0), (b, r1)):
        for k in range(n): P.append(p + (s * np.cos(2 * np.pi * k / n) + t * np.sin(2 * np.pi * k / n)) * r); C.append((*col, alpha))
    for k in range(n): m = (k + 1) % n; I += [(k, m, n + k), (m, n + m, n + k)]
    return np.array(P), np.array(C), np.array(I)


def disc(c, normal, r, n, col, rim):
    c, d = np.array(c, float), np.array(normal, float); d /= np.linalg.norm(d); s = np.cross(d, [0, 1, 0]); s /= np.linalg.norm(s); t = np.cross(d, s); P, C, I = [c + d * .09], [(*rim, 1)], []
    for q, h, k_ in ((.55, .06, col), (1, 0, rim)): P += [c + d * h + (s * np.cos(2 * np.pi * k / n) + t * np.sin(2 * np.pi * k / n)) * r * q for k in range(n)]; C += [(*k_, 1)] * n
    for k in range(n): m = (k + 1) % n; I += [(0, 1 + k, 1 + m), (1 + k, 1 + n + k, 1 + m), (1 + m, 1 + n + k, 1 + n + m)]
    return np.array(P), np.array(C), np.array(I)


for name, (hero, cloth, clip) in SIDES.items():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{HERO}/{hero}.glb"); arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for tr in list(arm.animation_data.nla_tracks) if arm.animation_data else []: tr.mute = True
    act = next(a for a in bpy.data.actions if a.name.split("_Arm")[0] == clip or a.name.startswith(clip)); arm.animation_data_create(); arm.animation_data.action = act; bpy.context.scene.frame_set(1)
    pics = {k: np.asarray(Image.open(f"{TEX}/{hero}_{k}.jpg").convert("RGB"), float) / 255 for k in ("body", "face")}; dg = bpy.context.evaluated_depsgraph_get(); V, C, I = [], [], []; at = 0
    hand = {b: np.array((arm.matrix_world @ arm.pose.bones[b].matrix).translation) for b in ("hand.R", "hand.L", "finger3_1.R")}
    for o in [o for o in bpy.data.objects if o.type == "MESH" and any(m.type == "ARMATURE" for m in o.modifiers)]:
        ev = o.evaluated_get(dg); me = ev.to_mesh(); me.calc_loop_triangles(); uv = me.uv_layers[0].data; M = ev.matrix_world; P = np.array([M @ v.co for v in me.vertices]); col = np.zeros((len(P), 3)); seen = np.zeros(len(P), bool); tris = []
        for t in me.loop_triangles:
            m = me.materials[t.material_index].name.split(".")[0] if me.materials else "w_gold"
            if m in ("feather",): continue
            tris.append(t.vertices[:])
            for l, v in zip(t.loops, t.vertices):
                if seen[v]: continue
                seen[v] = True; k = m[2:]
                if k in pics: im = pics[k]; u = uv[l].uv; col[v] = im[int((1 - u[1]) % 1 * (im.shape[0] - 1)), int(u[0] % 1 * (im.shape[1] - 1))]
                else: col[v] = next((c for n, c in FLAT.items() if m.startswith(n)), (.5, .4, .3))
        V.append(P); C.append(col); I.append(np.array(tris) + at); at += len(P)
    V, C, I = np.vstack(V), np.vstack(C), np.vstack(I)
    # skin and hair stay; pale and strongly coloured cloth takes the army's colour
    sat = (C.max(1) - C.min(1)) / (C.max(1) + 1e-6); cool = (C[:, 2] > C[:, 0]) | (sat < .28) & (C.max(1) > .42) | (C[:, 0] > 2.4 * C[:, 1]); low = V[:, 2] < 1.18; k = (cool & low)[:, None] * .75; C = C * (1 - k) + (np.array(cloth) * (.45 + .9 * C.max(1, keepdims=True))) * k
    me = bpy.data.meshes.new("s"); me.from_pydata(V.tolist(), [], I.tolist()); a = me.color_attributes.new("c", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.hstack([C, np.ones((len(C), 1))]).ravel().tolist()); ob = bpy.data.objects.new("s", me); bpy.context.collection.objects.link(ob)
    w = ob.modifiers.new("w", "WELD"); w.merge_threshold = .004; r = ob.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = .022; d = ob.modifiers.new("d", "DECIMATE"); d.ratio = .5
    for _ in range(4):
        bpy.context.view_layer.update(); ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = ev.to_mesh(); m.calc_loop_triangles(); n = len(m.loop_triangles)
        if abs(n - BUDGET) < 60: break
        d.ratio = max(.001, d.ratio * BUDGET / n)
    P = np.array([v.co for v in m.vertices]); T = np.array([t.vertices[:] for t in m.loop_triangles])
    tree = KDTree(len(V)); [tree.insert(v, i) for i, v in enumerate(V)]; tree.balance()
    col = np.array([np.median(C[[q[1] for q in tree.find_n(p, 24)]], 0) for p in P]); col = np.hstack([col, np.ones((len(col), 1))])
    yup = lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1); P = yup(P); h = {k: yup(v[None])[0] for k, v in hand.items()}; grip = (h["hand.R"] + h["finger3_1.R"]) / 2
    fwd = -1.0  # the heroes face -Z
    parts = [(P, col, T)]
    s = grip + [0, 0, 0]; parts += [tube([s[0], .05, s[2]], [s[0], 2.25, s[2] - .10], .016, .014, 5, (.30, .19, .10), 0), tube([s[0], 2.25, s[2] - .10], [s[0], 2.52, s[2] - .112], .038, .002, 5, (.62, .62, .60), 0)]
    l = h["hand.L"]; parts.append(disc([l[0] * 1.05, l[1] + .16, l[2] + .16 * fwd], [l[0] * .8, 0, fwd], .33, 12, cloth, (.55, .40, .17)))
    at = 0; AP, AC, AI = [], [], []
    for p, c, i in parts: AP.append(p); AC.append(c); AI.append(i + at); at += len(p)
    AP, AC, AI = np.vstack(AP), np.vstack(AC), np.vstack(AI); N = np.zeros_like(AP); f = np.cross(AP[AI[:, 1]] - AP[AI[:, 0]], AP[AI[:, 2]] - AP[AI[:, 0]])
    for k_ in range(3): np.add.at(N, AI[:, k_], f)
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9; AP[:, 1] -= P[:, 1].min(); lin = np.where(AC[:, :3] <= .04045, AC[:, :3] / 12.92, ((AC[:, :3] + .055) / 1.055) ** 2.4)
    out = Writer(); out.j["materials"] = [{"name": "army", "pbrMetallicRoughness": {}}]; pr = out.prim(AP, N, AI, 0); pr["attributes"]["COLOR_0"] = out.add(np.hstack([lin, AC[:, 3:]]).astype(np.float32), "VEC4", 34962)
    out.j.update(meshes=[{"name": name, "primitives": [pr]}], nodes=[{"name": name, "mesh": 0}], scenes=[{"nodes": [0]}], scene=0); out.save(f"{HERO}/{name}.glb"); print("SOLDIER", name, len(AI), "triangles, height", AP[:len(P), 1].max().round(2), "grip", grip.round(2), "low", AP[:, 1].min().round(2))
