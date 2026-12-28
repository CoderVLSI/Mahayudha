"""Build the five rigged heroes.  blender -b --python tools/characters/build_heroes.py -- --base <assets> [--only a,b] [--no-anim]"""
import math, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector
from geo import *
from heroes import HEROES
from mhdata import Human
from outfit import Outfit

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def arg(name, default=None):
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return a[a.index(name) + 1] if name in a and a.index(name) + 1 < len(a) else (True if name in a else default)


def extra_bones(h):
    """Bow, bowstring and cloth chains."""
    J = h.joint; k3, k5, k2, wr = J("finger3-1.L____head"), J("finger5-1.L____head"), J("finger2-1.L____head"), J("wrist.L____head")
    F = unit(k3 - wr); U = k2 - k5; U = unit(U - F * U.dot(F)); N = np.cross(F, U)  # N: lateral axis of the bow
    palm_mid = lerp(wr, k3, .80); V = h.V[:13380]; near = V[np.linalg.norm(V - palm_mid, axis=1) < .035]; d = (near - palm_mid) @ N
    th = J("finger1-2.L____head"); s = np.sign((th - palm_mid) @ N) or 1.0
    o = palm_mid + N * s * (np.abs(d).max() + .004) + F * .012
    zs, zw = J("upperarm01.L____head")[2], J("spine05____head")[2] + .07; ex = [("bow", "hand.L", o, o + U * .1), ("limb_u", "bow", o + U * .09, o + U * .5), ("limb_d", "bow", o - U * .09, o - U * .5), ("string", "bow", o - F * .06, o - F * .16)]
    zt = zs + .055; L = zt - .20
    for c in range(3):
        for i in range(4):
            v0, v1 = i / 4, (i + 1) / 4; x = lambda v: (c - 1) * (.165 + .195 * v ** .85) * .95; y = lambda v: -.135 - .075 * min(1, v * 3) - .055 * v + (.05 if c != 1 else 0)
            ex.append((f"cape{c}_{i}", "spine3" if i == 0 else f"cape{c}_{i-1}", V3(x(v0), y(v0), zt - L * v0), V3(x(v1), y(v1), zt - L * v1)))
    for ch, x0, y0, LL in (("kacha", 0, .155, .56), ("sash", 0, .175, .40)):
        for i in range(3): ex.append((f"{ch}_{i}", "hips" if i == 0 else f"{ch}_{i-1}", V3(x0, y0 + .007 * i, zw - .01 - LL * i / 3), V3(x0, y0 + .007 * (i + 1), zw - .01 - LL * (i + 1) / 3)))
    return ex, (o, F, U, N)


def body_parts(o, h, spec):
    """Skin (minus what clothing hides), eyes, brows, lashes, hair."""
    F, FU = h.F, h.FU; V = h.V; W = o.bodyW; b = o.bi; dom = W.argmax(1); torso = np.isin(dom, [b[n] for n in ("hips", "spine1", "spine2", "spine3")]); z = V[:13380, 2]
    top = o.zs - .02; hide = torso & (z < top) & (np.abs(V[:13380, 0]) < o.sx * .86); hide |= np.isin(dom, [b["thigh.L"], b["thigh.R"]]); kn = o.pos("shin.L")[2]; hide |= np.isin(dom, [b["shin.L"], b["shin.R"]]) & (z > kn - .10)
    keep = ~hide[F].all(1); f, fu = F[keep], FU[keep]
    key = {}; vv, uu, faces = [], [], []
    for a, c in zip(f, fu):
        q = []
        for i, j in zip(a, c):
            if (i, j) not in key: key[(i, j)] = len(vv); vv.append(i); uu.append(j)
            q.append(key[(i, j)])
        faces.append(q)
    uv = h.uv[uu].copy(); uv[:, 1] = 1 - uv[:, 1]; o.add(V[vv], faces, uv, "skin", W[vv]); o.parts[-1]["body"] = True

    def prox(stem, mat, shrink=None):
        p = h.proxy(stem); key = {}; vi, ui, fs = [], [], []
        for a, c in zip(p["faces"], p["face_uv"]):
            q = []
            for i, j in zip(a, c):
                if (i, j) not in key: key[(i, j)] = len(vi); vi.append(i); ui.append(j)
                if key[(i, j)] not in q: q.append(key[(i, j)])
            if len(q) > 2: fs.append(q)
        uv = p["uv"][ui].copy(); uv[:, 1] = 1 - uv[:, 1]; v = p["verts"][vi]
        if shrink: v = shrink(v)
        o.add(v, fs, uv, mat, np.pad(p["W"][vi], ((0, 0), (0, o.nb - p["W"].shape[1]))))
    prox("eyes_high-poly" if arg("--hq") else "eyes_low-poly", "eye"); prox(spec["brow"], "brow"); prox("eyelashes_eyelashes02", "lash")

    def hair(v):
        """Tuck hair under a crown and cut waist-length hair back to the shoulder blades."""
        v = v.copy(); zc = o.eye[2] + .065; lo = o.zs - .10
        if spec["hair"] == "hair_long01":
            zz = v[:, 2]; k = zz < o.eye[2] - .05; ref = o.eye[2] - .05; mn = zz.min(); v[k, 2] = ref - (ref - zz[k]) * (ref - lo) / (ref - mn); t = np.clip((ref - v[:, 2]) / (ref - lo), 0, 1)
            ph = np.arctan2(v[:, 0], v[:, 1]); v[:, 0] += .013 * t ** .7 * np.sin(v[:, 2] * 62 + ph * 5); v[:, 1] += .011 * t ** .7 * np.sin(v[:, 2] * 53 + ph * 7)
            fr = (t > .25) & (v[:, 1] > .02); v[fr, 1] = .02 + (v[fr, 1] - .02) * .55
        if spec.get("mane"):  # open the curtain: everything beside the face is raked back behind the ears
            f = np.clip((v[:, 1] - .005) / .03, 0, 1) * np.clip((o.eye[2] + .070 - v[:, 2]) / .035, 0, 1); v[:, 1] = v[:, 1] * (1 - f) + (-.005 + .12 * (v[:, 1] - .005)) * f; v[:, 0] *= 1 + .06 * f
        if spec.get("crown") == "mukut":
            c = V3(0, .05, zc); a = v[:, 2] > zc; v[a] = c + (v[a] - c) * V3(.90, .90, .55)
        return v
    prox(spec["hair"], "hair", hair)
    if spec.get("crown") == "mani":
        q = o.cast(V3(0, o.eye[1] + .15, o.eye[2] + .050), -FWD, .3)[0]; i = int(np.argmin(np.linalg.norm(V[vv] - q, axis=1))); print("mani uv:", uv[i])  # keep HeroMaterials mani_uv in step


def to_blender(name, o):
    mats = {}; vs, fs, uvs, ns, mi, Ws = [], [], [], [], [], []; n = 0
    for p in o.parts:
        N = p["N"] if "N" in p else Builder.normals(p["v"], p["f"]); m = mats.setdefault(p["mat"], len(mats)); vs.append(p["v"]); ns.append(N); Ws.append(p["W"])
        for f in p["f"]:
            q = [f[0]] + [f[i] for i in range(1, len(f)) if np.linalg.norm(p["v"][f[i]] - p["v"][f[i - 1]]) > 1e-7]
            if len(q) > 2 and np.linalg.norm(p["v"][q[0]] - p["v"][q[-1]]) < 1e-7: q = q[:-1]
            if len(q) > 2: fs.append([i + n for i in q]); mi.append(m); uvs += [p["uv"][i] for i in q]
        n += len(p["v"])
    V, N, W = np.vstack(vs), np.vstack(ns), np.vstack(Ws); me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], fs); u = me.uv_layers.new(name="UVMap"); U = np.array(uvs); U[:, 1] = 1 - U[:, 1]; u.data.foreach_set("uv", U.ravel())
    me.polygons.foreach_set("material_index", mi); me.polygons.foreach_set("use_smooth", [True] * len(fs))
    for m in mats: me.materials.append(bpy.data.materials.new(m))
    me.use_auto_smooth = True; me.normals_split_custom_set_from_vertices(N.tolist()); ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    idx = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, idx, 1); w4[w4 < .01] = 0; w4 /= w4.sum(1, keepdims=True); groups = [ob.vertex_groups.new(name=b[0]) for b in o.bones]
    for gi in range(o.nb):
        r, c = np.nonzero((idx == gi) & (w4 > 0))
        vals = np.round(w4[r, c], 3)
        for x in np.unique(vals): groups[gi].add(r[vals == x].tolist(), float(x), "REPLACE")
    print("TRIS", name, sum(len(f) - 2 for f in fs), "verts", len(V), "bones", o.nb, {k: sum(len(f) - 2 for p in o.parts if p["mat"] == k for f in p["f"]) for k in mats}); return ob


def armature(o):
    ar = bpy.data.armatures.new("Rig"); rig = bpy.data.objects.new("Rig", ar); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")
    for n, p, h, t in o.bones:
        e = ar.edit_bones.new(n); e.head = h; e.tail = t if np.linalg.norm(np.asarray(t) - h) > .004 else h + V3(0, 0, .03)
        if p: e.parent = ar.edit_bones[p]
    bf = o.bow_frame
    for n in ("bow", "limb_u", "limb_d", "string"):  # bow frame: bone +Y = up the bow, +Z = towards the target
        e = ar.edit_bones[n]; e.tail = e.head + Vector(bf[2]) * .1; e.align_roll(Vector(bf[1]))
    bpy.ops.object.mode_set(mode="OBJECT"); return rig


def main():
    base = arg("--base", os.path.join(ROOT, "tools", "characters", ".base", "package", "assets")); only = arg("--only"); out = arg("--out", os.path.join(ROOT, "godot", "assets", "models")); os.makedirs(out, exist_ok=True)
    for hero, spec in HEROES.items():
        if only and hero not in only.split(","): continue
        t = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); h = Human(base, spec["morphs"], spec["height"]); ex, bf = extra_bones(h); o = Outfit(h, spec, ex); o.bow_frame = bf
        body_parts(o, h, spec); o.dress(); ob = to_blender(hero, o); rig = armature(o); ob.parent = rig; ob.modifiers.new("Armature", "ARMATURE").object = rig
        if not arg("--no-anim"):
            import clips; clips.bake(rig, o)
        path = os.path.join(out, hero + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_animations=not arg("--no-anim"), export_animation_mode="NLA_TRACKS", export_optimize_animation_size=True, export_def_bones=False, export_tangents=False, export_materials="EXPORT", export_skins=True, export_force_sampling=True)
        print("BUILT", hero, round(time.time() - t, 1), "s", os.path.getsize(path) // 1024, "KB", flush=True)


main()
