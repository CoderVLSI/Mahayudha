"""Prepare the Kurukshetra bows and arrows for the game.

blender -b --python-exit-code 1 --python tools/characters/fit_bows.py -- <unzipped pack> [out dir]
Bows: thinned for phones, turned into the hand's "bow" bone frame (+Y up, +Z to the target), string split off
(HeroRig draws it to the archer's fingers). The pack's own "Draw" morph is kept. Arrows: tip along -Z, nock at z = +0.54.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils.kdtree import KDTree
from glbio import Writer, acc, load

a = sys.argv[sys.argv.index("--") + 1:]; PACK = a[0]; OUT = a[1] if len(a) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models")
SETS = {"arjuna": ("Arjuna_Gandiva", "Arjuna"), "karna": ("Karna_Vijaya", "Karna"), "bhishmacharya": ("Bhishmacharya_Bow", "Bhishmacharya"), "dronacharya": ("Dronacharya_Bow", "Dronacharya"), "kripacharya": ("Kripacharya_Bow", "Kripacharya"), "ashwatthama": ("Ashwadhama_Bow", "Ashwadhama")}
RATIO = {"Gold": .30, "Champagne": .45, "Stone": .40, "Inlay": .55, "Body": .60}


def thin(P, I, ratio):
    bpy.ops.wm.read_factory_settings(use_empty=True); me = bpy.data.meshes.new("m"); me.from_pydata(P.tolist(), [], I.tolist()); ob = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    w = ob.modifiers.new("w", "WELD"); w.merge_threshold = 1e-5; d = ob.modifiers.new("d", "DECIMATE"); d.ratio = ratio; ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = bpy.data.meshes.new_from_object(ev)
    m.use_auto_smooth = True; m.auto_smooth_angle = np.radians(42); m.polygons.foreach_set("use_smooth", [True] * len(m.polygons)); m.calc_loop_triangles(); m.calc_normals_split()
    L = np.array([t.loops for t in m.loop_triangles]).ravel(); V = np.array([v.co for v in m.vertices]); v = np.array([l.vertex_index for l in m.loops])[L]; n = np.array([l.normal for l in m.loops])[L]
    key = np.hstack([V[v], n]).round(4); u, f, r = np.unique(key, axis=0, return_index=True, return_inverse=True); return V[v][f], n[f], r.reshape(-1, 3)


def carry(P0, D0, P):
    """Morph offsets for the thinned vertices: distance-weighted from the nearest originals."""
    k = KDTree(len(P0)); [k.insert(p, i) for i, p in enumerate(P0)]; k.balance(); out = np.zeros_like(P)
    for i, p in enumerate(P):
        h = k.find_n(p, 4); w = np.array([1 / (x[2] + 1e-5) for x in h]); out[i] = (D0[[x[1] for x in h]] * w[:, None]).sum(0) / w.sum()
    return out


def mat(m): r = m["pbrMetallicRoughness"]; return {"name": "bow_" + m["name"].lower(), "doubleSided": bool(m.get("doubleSided")), "pbrMetallicRoughness": r}


for hero, (bow, arrow) in SETS.items():
    j, B = load(f"{PACK}/Bows/{bow}.glb"); w = Writer(); w.j["materials"] = []; prims = []; n0 = n1 = 0; nocks = None
    for p in j["meshes"][0]["primitives"]:
        m = j["materials"][p["material"]]; P, N = (acc(j, B, p["attributes"][k]).astype(float) for k in ("POSITION", "NORMAL")); D = acc(j, B, p["targets"][0]["POSITION"]).astype(float); I = acc(j, B, p["indices"]).reshape(-1, 3).astype(int); n0 += len(I)
        if m["name"] == "Sinew":  # string ends, at rest and at full draw
            nocks = []
            for s in (1, -1):
                y = P[:, 1] * s; k = (y > .3) & (P[:, 0] < P[y > .3, 0].min() + .004) & (y > y[(P[:, 0] < P[y > .3, 0].min() + .004)].max() - .02); nocks += [P[k].mean(0), D[k].mean(0)]
            string = m; continue
        r = RATIO.get(m["name"], 1)
        if r < 1: Q, M, I = thin(P, I, r); D = carry(P, D, Q); P, N = Q, M
        n1 += len(I); f = lambda v: np.stack([-v[:, 2], v[:, 1], v[:, 0]], 1); w.j["materials"].append(mat(m)); prims.append(w.prim(f(P), f(N), I, len(prims), morph=f(D)))
    c = lambda v: [float(-v[2]), float(v[1]), float(v[0])]
    w.j["meshes"] = [{"name": "Bow", "primitives": prims, "weights": [0], "extras": {"targetNames": ["Draw"]}}]; w.j["nodes"] = [{"name": "Bow", "mesh": 0, "children": [1, 2, 3, 4]}] + [{"name": n, "translation": c(v)} for n, v in (("NockTop", nocks[0]), ("NockTopDrawn", nocks[0] + nocks[1]), ("NockBottom", nocks[2]), ("NockBottomDrawn", nocks[2] + nocks[3]))]; w.j["scenes"] = [{"nodes": [0]}]; w.j["scene"] = 0
    w.save(f"{OUT}/bow_{hero}.glb"); print("BOW", hero, n0, "->", n1, "tris; nocks", [np.round(x, 3).tolist() for x in nocks], os.path.getsize(f"{OUT}/bow_{hero}.glb") // 1024, "KB")
    j, B = load(f"{PACK}/Arrows/{arrow}_Arrow.glb"); w = Writer(); w.j["materials"] = []; prims = []; f = lambda v: np.stack([v[:, 2], v[:, 1], -v[:, 0]], 1)
    for p in j["meshes"][0]["primitives"]:
        P, N = (acc(j, B, p["attributes"][k]).astype(float) for k in ("POSITION", "NORMAL")); w.j["materials"].append(mat(j["materials"][p["material"]])); prims.append(w.prim(f(P) + [0, 0, .54], f(N), acc(j, B, p["indices"]), len(prims)))
    w.j["meshes"] = [{"name": "Arrow", "primitives": prims}]; w.j["nodes"] = [{"name": "Arrow", "mesh": 0}]; w.j["scenes"] = [{"nodes": [0]}]; w.j["scene"] = 0; w.save(f"{OUT}/arrow_{hero}.glb")
