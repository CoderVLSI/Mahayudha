"""Shared Blender utilities for Mahayudha procedural 3D asset generation.

Supports Blender 3.6 LTS and Blender 4.x headless exports to glTF 2.0 (.glb).
Coordinate convention:
- In Blender, Z is up and +Y is forward.
- glTF exporter converts (X, Y, Z) -> (X, Z, -Y), so +Y forward in Blender
  becomes -Z forward in Godot 4 (Godot's canonical forward direction).
- Ground plane is Z = 0 in Blender (Y = 0 in Godot).
"""

import math
import os
import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


def reset_scene():
    """Remove all objects, meshes, materials, and orphan data blocks."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_principled_bsdf(mat):
    """Return the Principled BSDF node of a material, creating one if needed."""
    mat.use_nodes = True
    nt = mat.node_tree
    for node in nt.nodes:
        if node.type == "BSDF_PRINCIPLED":
            return node
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (300, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (0, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return bsdf


def make_material(
    name,
    base_color=(0.8, 0.8, 0.8, 1.0),
    metallic=0.0,
    roughness=0.5,
    emission=None,
    emission_strength=0.0,
    specular=0.5,
):
    """Create or reuse a simple PBR material compatible with Blender 3.x & 4.x."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    bsdf = get_principled_bsdf(mat)

    if len(base_color) == 3:
        rgba = (base_color[0], base_color[1], base_color[2], 1.0)
    else:
        rgba = base_color

    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = float(metallic)
    bsdf.inputs["Roughness"].default_value = float(roughness)

    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = float(specular)
    elif "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = float(specular)

    if emission is not None and emission_strength > 0.0:
        if len(emission) == 3:
            e_rgba = (emission[0], emission[1], emission[2], 1.0)
        else:
            e_rgba = emission
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = e_rgba
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = e_rgba
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = float(emission_strength)

    return mat


def _link_object(name, mesh, mat=None):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat is not None:
        if len(obj.data.materials) == 0:
            obj.data.materials.append(mat)
        else:
            obj.data.materials[0] = mat
    return obj


def set_smooth(obj, smooth=True):
    """Set polygon smooth shading without using deprecated mesh ops."""
    mesh = obj.data
    if not mesh.polygons:
        return
    vals = [smooth] * len(mesh.polygons)
    mesh.polygons.foreach_set("use_smooth", vals)
    mesh.update()


def apply_transform(obj):
    """Bake object transform directly into its mesh data."""
    if obj.type != "MESH":
        return
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    obj.data.update()


def make_box(name, size=(1.0, 1.0, 1.0), location=(0, 0, 0), rotation=(0, 0, 0), mat=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    scale_mat = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=scale_mat, verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    set_smooth(obj, bevel > 0.0)
    return obj


def make_cylinder(
    name,
    radius_bottom=0.5,
    radius_top=0.5,
    height=1.0,
    segments=16,
    location=(0, 0, 0),
    rotation=(0, 0, 0),
    mat=None,
    smooth=True,
    cap_ends=True,
):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=height,
    )
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    set_smooth(obj, smooth)
    return obj


def make_sphere(
    name,
    radius=0.5,
    scale=(1.0, 1.0, 1.0),
    segments=16,
    rings=10,
    location=(0, 0, 0),
    rotation=(0, 0, 0),
    mat=None,
    smooth=True,
):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(
        bm,
        u_segments=segments,
        v_segments=rings,
        radius=radius,
    )
    if scale != (1.0, 1.0, 1.0):
        bmesh.ops.transform(bm, matrix=Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0)), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    set_smooth(obj, smooth)
    return obj


def make_icosphere(
    name,
    radius=0.5,
    scale=(1.0, 1.0, 1.0),
    subdivisions=2,
    location=(0, 0, 0),
    rotation=(0, 0, 0),
    mat=None,
    smooth=False,
    noise_amp=0.0,
    seed=0,
):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    if noise_amp > 0.0:
        for i, v in enumerate(bm.verts):
            p = v.co
            n = (
                math.sin(p.x * 5.7 + seed * 1.3)
                * math.cos(p.y * 6.3 + seed * 2.1)
                + 0.5 * math.sin(p.z * 9.1 + seed * 0.7)
            )
            v.co = p * (1.0 + noise_amp * n)
    if scale != (1.0, 1.0, 1.0):
        bmesh.ops.transform(bm, matrix=Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0)), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    set_smooth(obj, smooth)
    return obj


def make_torus(
    name,
    major_radius=0.5,
    minor_radius=0.08,
    major_segments=20,
    minor_segments=10,
    location=(0, 0, 0),
    rotation=(0, 0, 0),
    mat=None,
):
    bm = bmesh.new()
    verts_rings = []
    for i in range(major_segments):
        theta = (2.0 * math.pi * i) / major_segments
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_segments):
            phi = (2.0 * math.pi * j) / minor_segments
            cp, sp = math.cos(phi), math.sin(phi)
            r = major_radius + minor_radius * cp
            x = r * ct
            y = r * st
            z = minor_radius * sp
            ring.append(bm.verts.new((x, y, z)))
        verts_rings.append(ring)

    for i in range(major_segments):
        ni = (i + 1) % major_segments
        for j in range(minor_segments):
            nj = (j + 1) % minor_segments
            bm.faces.new((
                verts_rings[i][j],
                verts_rings[ni][j],
                verts_rings[ni][nj],
                verts_rings[i][nj],
            ))

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    set_smooth(obj, True)
    return obj


def make_tube_along_points(name, points, radii, segments=10, mat=None, cap_ends=True):
    """Build a smooth tubular mesh swept along 3D polyline `points` with per-point `radii`."""
    assert len(points) >= 2 and len(points) == len(radii)
    bm = bmesh.new()
    rings = []
    prev_up = Vector((0.0, 0.0, 1.0))

    for idx, pt in enumerate(points):
        p = Vector(pt)
        if idx == 0:
            tangent = (Vector(points[1]) - p).normalized()
        elif idx == len(points) - 1:
            tangent = (p - Vector(points[-2])).normalized()
        else:
            tangent = (Vector(points[idx + 1]) - Vector(points[idx - 1])).normalized()

        if abs(tangent.dot(prev_up)) > 0.94:
            prev_up = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.8 else Vector((0.0, 1.0, 0.0))
        side = tangent.cross(prev_up).normalized()
        up = side.cross(tangent).normalized()
        prev_up = up

        r = radii[idx]
        ring = []
        for s in range(segments):
            ang = (2.0 * math.pi * s) / segments
            offset = side * (math.cos(ang) * r) + up * (math.sin(ang) * r)
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(segments):
            ns = (s + 1) % segments
            bm.faces.new((
                rings[i][s],
                rings[i][ns],
                rings[i + 1][ns],
                rings[i + 1][s],
            ))

    if cap_ends:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    set_smooth(obj, True)
    return obj


def make_ribbon(name, rows, thickness=0.0, mat=None, smooth=True):
    """Build a quad strip / cloth mesh from a 2D grid of Vector positions (rows x cols)."""
    bm = bmesh.new()
    vgrid = [[bm.verts.new(Vector(p)) for p in row] for row in rows]
    for r in range(len(vgrid) - 1):
        for c in range(len(vgrid[r]) - 1):
            bm.faces.new((
                vgrid[r][c],
                vgrid[r][c + 1],
                vgrid[r + 1][c + 1],
                vgrid[r + 1][c],
            ))
    if thickness > 0.0:
        bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thickness)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    set_smooth(obj, smooth)
    return obj


def make_lathe(name, profile, segments=16, location=(0, 0, 0), rotation=(0, 0, 0), mat=None, smooth=True):
    """Revolve a list of (radius, z) profile points around the Z axis."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        r_safe = max(r, 0.0005)
        ring = []
        for s in range(segments):
            ang = (2.0 * math.pi * s) / segments
            ring.append(bm.verts.new((math.cos(ang) * r_safe, math.sin(ang) * r_safe, z)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(segments):
            ns = (s + 1) % segments
            bm.faces.new((
                rings[i][s],
                rings[i][ns],
                rings[i + 1][ns],
                rings[i + 1][s],
            ))

    if profile[0][0] <= 0.005:
        bm.faces.new(list(reversed(rings[0])))
    if profile[-1][0] <= 0.005:
        bm.faces.new(rings[-1])

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = _link_object(name, mesh, mat)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    set_smooth(obj, smooth)
    return obj


def make_segment_between(name, p1, p2, r1, r2=None, segments=10, mat=None, smooth=True):
    """Create a tapered cylinder connecting p1 to p2."""
    v1 = Vector(p1)
    v2 = Vector(p2)
    diff = v2 - v1
    length = diff.length
    if length < 1e-5:
        return None
    if r2 is None:
        r2 = r1
    obj = make_cylinder(
        name,
        radius_bottom=r1,
        radius_top=r2,
        height=length,
        segments=segments,
        location=(v1 + v2) * 0.5,
        mat=mat,
        smooth=smooth,
    )
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = quat
    return obj


def join_objects(name, objects):
    """Join multiple mesh objects into a single named mesh preserving materials."""
    objs = [o for o in objects if o is not None and o.type == "MESH"]
    if not objs:
        return None
    bpy.context.view_layer.update()
    for o in objs:
        apply_transform(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    joined.data.name = name
    bpy.context.view_layer.update()
    return joined


def compute_stats(obj):
    """Return triangle count, vertex count, and world-space bounding box summary."""
    bpy.context.view_layer.update()
    mesh = obj.data
    tri_count = 0
    for poly in mesh.polygons:
        n = len(poly.vertices)
        if n >= 3:
            tri_count += n - 2
    vert_count = len(mesh.vertices)

    corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    xs = [c.x for c in corners]
    ys = [c.y for c in corners]
    zs = [c.z for c in corners]
    dims = [round(max(xs) - min(xs), 4), round(max(ys) - min(ys), 4), round(max(zs) - min(zs), 4)]
    return {
        "triangles": tri_count,
        "vertices": vert_count,
        "dimensions_blender_xyz": dims,
        "bounding_height": dims[2],
    }


def ground_object(obj, target_z=0.0):
    """Shift object vertices along Z so its lowest point sits on target_z."""
    bpy.context.view_layer.update()
    corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_z = min(c.z for c in corners)
    dz = target_z - min_z
    if abs(dz) > 1e-5:
        obj.data.transform(Matrix.Translation((0.0, 0.0, dz)))
        obj.data.update()
        bpy.context.view_layer.update()


def export_glb(filepath, obj):
    """Export a single joined object as a glTF binary (.glb) file."""
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj

    kwargs = {
        "filepath": filepath,
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": True,
        "export_materials": "EXPORT",
        "export_normals": True,
        "export_texcoords": True,
    }
    # Handle minor Blender version kwarg variations safely
    valid_props = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    filtered = {k: v for k, v in kwargs.items() if k in valid_props}
    bpy.ops.export_scene.gltf(**filtered)

    stats = compute_stats(obj)
    stats["file_bytes"] = os.path.getsize(filepath)
    return stats
