"""Lighten the Kurukshetra_Chariots_and_Horses teams for the game.

blender -b --factory-startup -P tools/world/fit_chariots.py -- <unzipped pack> [hero ...]
Writes godot/assets/models/chariot_<hero>.glb: fixed parts joined, wheels still on their pivots, banner with its
Flutter morph and both horses with their skeletons. +Z forward, metres.
"""
import json, os, struct, sys
import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")); OUT = f"{ROOT}/godot/assets/models"
HEROES = {"arjuna": "Arjuna", "karna": "Karna", "bhishmacharya": "Bhishmacharya", "dronacharya": "Dronacharya", "kripacharya": "Kripacharya", "ashwatthama": "Ashwadhama"}
args = sys.argv[sys.argv.index("--") + 1:]


def tris(o): o.data.calc_loop_triangles(); return len(o.data.loop_triangles)


def thin(o, target):
    n = tris(o)
    if n <= target: return
    bpy.context.view_layer.objects.active = o; m = o.modifiers.new("d", "DECIMATE"); m.ratio = target / n
    while o.modifiers[0] != m: bpy.ops.object.modifier_move_up({"object": o}, modifier="d") if bpy.app.version < (3, 2) else bpy.ops.object.modifier_move_up(modifier="d")
    bpy.ops.object.modifier_apply(modifier="d")


for hero in args[1:] or HEROES:
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{args[0]}/Teams/{HEROES[hero]}_Team.glb"); ob = [o for o in bpy.data.objects if o.type == "MESH" and o.name in bpy.context.view_layer.objects]
    for o in [o for o in ob if "Icosphere" in o.name]: bpy.data.objects.remove(o); ob.remove(o)
    before = sum(tris(o) for o in ob); fixed = []
    for o in ob:
        skinned = any(m.type == "ARMATURE" for m in o.modifiers)
        if skinned: thin(o, 6500)
        elif o.data.shape_keys: continue
        else:
            thin(o, max(300, int(tris(o) * .30)))
            if not (o.name.startswith("Wheel") or (o.parent and o.parent.name.startswith("Wheel"))): fixed.append(o)
    for o in ob:  # thinning leaves degenerate faces, and with those the exporter silently drops the mesh
        if o.data.shape_keys: continue
        bpy.context.view_layer.objects.active = o
        if o.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
        o.data.validate()
        o.data.use_auto_smooth = True; o.data.auto_smooth_angle = .75
    bpy.ops.object.select_all(action="DESELECT")
    for o in fixed:
        o.data = o.data.copy(); mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw; o.select_set(True)
    bpy.context.view_layer.objects.active = fixed[0]; bpy.ops.object.join(); fixed[0].name = "Body"; fixed[0].data.validate()
    after = sum(tris(o) for o in bpy.data.objects if o.type == "MESH" and o.name in bpy.context.view_layer.objects); f = f"{OUT}/chariot_{hero}.glb"
    bpy.ops.export_scene.gltf(filepath=f, export_format="GLB", export_image_format="JPEG", export_animations=False, export_morph=True, export_skins=True); raw = open(f, "rb").read(); head = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
    assert any(m["name"].startswith("Axle") for m in head["meshes"]), "body missing from " + f
    print("CHARIOT", hero, before, "->", after, "tris", os.path.getsize(f) // 1024, "KB", [o.name for o in bpy.data.objects if o.type == "MESH"])
