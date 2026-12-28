"""Upgraded Kurukshetra battlefield props, war arrow, and mountain ridge generator.

Deep, high-contrast PBR materials tuned for mobile gl_compatibility lighting:
- arrow              (ornate feathered war arrow, tip pointing +Y -> -Z in Godot 4)
- war_tent_red       (deep crimson & antique gold striped Kaurava war pavilion tent)
- war_tent_blue      (deep royal navy & antique gold striped Pandava war pavilion tent)
- battle_chariot     (dark seasoned timber & antique brass Kurukshetra war chariot)
- kurukshetra_palace (weathered warm sandstone fort/palace silhouette)
- banyan_tree        (gnarled dark bark, aerial prop roots, layered olive-green canopy)
- battle_rock        (weathered dark sandstone/basalt boulder cluster)
- banner_red         (deep crimson & gold Kaurava war standard)
- banner_blue        (deep navy & gold Pandava war standard)
- mountain_ridge     (rugged jagged multi-peak muted slate-blue mountain range)
"""

import math
from mathutils import Vector

from common import (
    ground_object,
    join_objects,
    make_box,
    make_cylinder,
    make_icosphere,
    make_lathe,
    make_material,
    make_ribbon,
    make_segment_between,
    make_sphere,
    make_torus,
    make_tube_along_points,
)


def build_arrow():
    """Build an ornate feathered war arrow centered near origin, pointing +Y (-> -Z in Godot)."""
    mat_shaft = make_material("arrow_shaft", (0.28, 0.16, 0.08), metallic=0.04, roughness=0.52)
    mat_gold = make_material(
        "arrow_gold", (0.82, 0.62, 0.18), metallic=0.92, roughness=0.25, emission=(0.82, 0.60, 0.16), emission_strength=0.10
    )
    mat_tip = make_material("arrow_tip", (0.76, 0.78, 0.84), metallic=0.94, roughness=0.20)
    mat_feather = make_material(
        "arrow_feather", (0.76, 0.68, 0.48), metallic=0.04, roughness=0.68
    )

    parts = [
        make_segment_between("arrow_shaft", (0.0, -0.52, 0.0), (0.0, 0.42, 0.0), 0.011, 0.010, segments=8, mat=mat_shaft),
        make_segment_between("arrow_collar", (0.0, 0.36, 0.0), (0.0, 0.43, 0.0), 0.015, 0.016, segments=8, mat=mat_gold),
    ]
    head = make_cylinder(
        "arrow_head",
        radius_bottom=0.036,
        radius_top=0.002,
        height=0.16,
        segments=4,
        location=(0.0, 0.50, 0.0),
        rotation=(math.radians(-90), math.radians(45), 0.0),
        mat=mat_tip,
        smooth=False,
    )
    head.scale = Vector((1.0, 0.36, 1.0))
    parts.append(head)
    parts.append(
        make_segment_between("arrow_head_ridge", (0.0, 0.42, 0.0), (0.0, 0.55, 0.0), 0.008, 0.002, segments=6, mat=mat_gold)
    )
    parts.append(
        make_segment_between("arrow_nock", (0.0, -0.54, 0.0), (0.0, -0.49, 0.0), 0.013, 0.013, segments=8, mat=mat_gold)
    )
    for i in range(3):
        ang = i * (2.0 * math.pi / 3.0)
        fx = math.cos(ang) * 0.026
        fz = math.sin(ang) * 0.026
        parts.append(
            make_box(f"arrow_fletch_{i}", size=(0.044, 0.16, 0.006), location=(fx, -0.41, fz), rotation=(0.0, -ang, 0.0), mat=mat_feather)
        )

    return join_objects("arrow", parts)


def build_war_tent(variant="red"):
    """Build a rich striped Kaurava (deep crimson) or Pandava (deep navy) war tent."""
    name = f"war_tent_{variant}"
    if variant == "red":
        c_main = (0.38, 0.04, 0.05)       # Deep Kaurava crimson
        c_stripe = (0.68, 0.52, 0.24)     # Weathered ochre-gold stripe
    else:
        c_main = (0.04, 0.12, 0.36)       # Deep Pandava royal navy
        c_stripe = (0.68, 0.58, 0.32)     # Antique parchment-gold stripe

    mat_main = make_material(f"{name}_main", c_main, metallic=0.04, roughness=0.84)
    mat_stripe = make_material(f"{name}_stripe", c_stripe, metallic=0.05, roughness=0.78)
    mat_wood = make_material(f"{name}_wood", (0.20, 0.11, 0.06), metallic=0.04, roughness=0.80)
    mat_gold = make_material(
        f"{name}_gold", (0.76, 0.56, 0.16), metallic=0.90, roughness=0.28, emission=(0.76, 0.56, 0.16), emission_strength=0.05
    )

    parts = [
        make_cylinder(f"{name}_base", radius_bottom=2.55, radius_top=2.45, height=0.16, segments=8, location=(0, 0, 0.08), mat=mat_wood, smooth=False)
    ]
    wall_r = 2.28
    wall_h = 2.15
    eave_z = 0.16 + wall_h
    for i in range(8):
        ang = (2.0 * math.pi * i) / 8.0
        next_ang = (2.0 * math.pi * (i + 1)) / 8.0
        mid_ang = 0.5 * (ang + next_ang)
        mat_panel = mat_main if i % 2 == 0 else mat_stripe

        r_panel = wall_r * 0.92
        p_width = 2.0 * r_panel * math.sin(math.pi / 8.0) * 1.04
        cx = math.cos(mid_ang) * r_panel * math.cos(math.pi / 8.0)
        cy = math.sin(mid_ang) * r_panel * math.cos(math.pi / 8.0)
        parts.append(
            make_box(
                f"{name}_wall_{i}",
                size=(p_width, 0.12, wall_h),
                location=(cx, cy, 0.16 + wall_h * 0.5),
                rotation=(0.0, 0.0, mid_ang - math.pi * 0.5),
                mat=mat_panel,
            )
        )
        px = math.cos(ang) * wall_r
        py = math.sin(ang) * wall_r
        parts.append(
            make_segment_between(f"{name}_pole_{i}", (px, py, 0.0), (px, py, eave_z + 0.14), 0.072, 0.058, segments=8, mat=mat_wood)
        )
        parts.append(
            make_sphere(f"{name}_pole_cap_{i}", radius=0.078, segments=8, rings=6, location=(px, py, eave_z + 0.18), mat=mat_gold)
        )
        gx = math.cos(ang) * (wall_r + 1.08)
        gy = math.sin(ang) * (wall_r + 1.08)
        parts.append(
            make_segment_between(f"{name}_rope_{i}", (px, py, eave_z - 0.10), (gx, gy, 0.05), 0.016, 0.016, segments=6, mat=mat_stripe)
        )
        parts.append(
            make_segment_between(f"{name}_stake_{i}", (gx, gy, 0.0), (gx, gy, 0.30), 0.036, 0.020, segments=6, mat=mat_wood)
        )

    parts.append(
        make_torus(f"{name}_eave_trim", major_radius=wall_r * 0.96, minor_radius=0.095, major_segments=16, minor_segments=6, location=(0, 0, eave_z), mat=mat_gold)
    )
    roof_h = 2.15
    roof_top = Vector((0.0, 0.0, eave_z + roof_h))
    for i in range(8):
        ang = (2.0 * math.pi * i) / 8.0
        next_ang = (2.0 * math.pi * (i + 1)) / 8.0
        p1 = Vector((math.cos(ang) * (wall_r + 0.14), math.sin(ang) * (wall_r + 0.14), eave_z - 0.06))
        p2 = Vector((math.cos(next_ang) * (wall_r + 0.14), math.sin(next_ang) * (wall_r + 0.14), eave_z - 0.06))
        rows = [
            [p1, p1.lerp(p2, 0.5), p2],
            [p1.lerp(roof_top, 0.52) * 0.94 + Vector((0, 0, 0.04)), p1.lerp(p2, 0.5).lerp(roof_top, 0.52) * 0.92, p2.lerp(roof_top, 0.52) * 0.94 + Vector((0, 0, 0.04))],
            [roof_top, roof_top, roof_top],
        ]
        parts.append(
            make_ribbon(f"{name}_roof_{i}", rows, thickness=0.055, mat=mat_main if i % 2 == 0 else mat_stripe, smooth=True)
        )

    parts.append(
        make_segment_between(f"{name}_spire", (0, 0, eave_z + roof_h - 0.15), (0, 0, eave_z + roof_h + 0.92), 0.065, 0.022, segments=10, mat=mat_gold)
    )
    parts.append(
        make_sphere(f"{name}_finial_orb", radius=0.14, scale=(1.0, 1.0, 1.25), segments=12, rings=8, location=(0, 0, eave_z + roof_h + 0.28), mat=mat_gold)
    )
    parts.append(
        make_box(f"{name}_top_flag", size=(0.03, 0.78, 0.36), location=(0.0, -0.40, eave_z + roof_h + 0.68), mat=mat_main)
    )

    joined = join_objects(name, parts)
    ground_object(joined, 0.0)
    return joined


def build_battle_chariot():
    """Build a dark seasoned-timber & antique-brass Kurukshetra war chariot facing +Y."""
    mat_wood = make_material("chariot_wood", (0.22, 0.12, 0.06), metallic=0.05, roughness=0.74)
    mat_wood_dark = make_material("chariot_wood_dark", (0.12, 0.06, 0.03), metallic=0.05, roughness=0.84)
    mat_brass = make_material(
        "chariot_brass", (0.74, 0.54, 0.16), metallic=0.90, roughness=0.28, emission=(0.74, 0.54, 0.16), emission_strength=0.05
    )
    mat_cloth = make_material("chariot_cloth", (0.38, 0.04, 0.05), metallic=0.04, roughness=0.82)

    parts = []
    wheel_r = 0.78
    axle_z = wheel_r
    axle_x = 1.08

    parts.append(
        make_segment_between("ch_axle", (-axle_x - 0.18, 0.0, axle_z), (axle_x + 0.18, 0.0, axle_z), 0.088, 0.088, segments=10, mat=mat_wood_dark)
    )
    for side_sign, sname in ((-1, "L"), (1, "R")):
        wx = side_sign * axle_x
        parts.append(
            make_torus(f"ch_wheel_rim_{sname}", major_radius=wheel_r - 0.05, minor_radius=0.068, major_segments=22, minor_segments=8, location=(wx, 0.0, axle_z), rotation=(0.0, math.radians(90), 0.0), mat=mat_wood)
        )
        parts.append(
            make_torus(f"ch_wheel_brass_{sname}", major_radius=wheel_r, minor_radius=0.030, major_segments=22, minor_segments=6, location=(wx, 0.0, axle_z), rotation=(0.0, math.radians(90), 0.0), mat=mat_brass)
        )
        parts.append(
            make_cylinder(f"ch_hub_{sname}", radius_bottom=0.17, radius_top=0.15, height=0.28, segments=12, location=(wx, 0.0, axle_z), rotation=(0.0, math.radians(90), 0.0), mat=mat_brass)
        )
        for s in range(10):
            ang = (2.0 * math.pi * s) / 10.0
            p2 = (wx, math.cos(ang) * (wheel_r - 0.06), axle_z + math.sin(ang) * (wheel_r - 0.06))
            parts.append(
                make_segment_between(f"ch_spoke_{sname}_{s}", (wx, 0.0, axle_z), p2, 0.038, 0.028, segments=6, mat=mat_wood_dark)
            )

    deck_z = axle_z + 0.14
    parts.append(make_box("ch_deck", size=(1.86, 2.05, 0.14), location=(0.0, 0.06, deck_z), mat=mat_wood, bevel=0.02))
    parts.append(make_box("ch_deck_trim", size=(1.94, 2.12, 0.06), location=(0.0, 0.06, deck_z + 0.05), mat=mat_brass))

    num_seg = 11
    rail_h = 1.05
    rows_outer = []
    for h_idx, zh in enumerate((deck_z + 0.06, deck_z + rail_h * 0.55, deck_z + rail_h)):
        row = []
        r_x = 0.92 + (0.06 * h_idx)
        r_y = 0.98 + (0.08 * h_idx)
        for i in range(num_seg):
            ang = math.radians(-85 + i * (170 / (num_seg - 1)))
            row.append((math.sin(ang) * r_x, 0.08 + math.cos(ang) * r_y, zh))
        rows_outer.append(row)
    parts.append(make_ribbon("ch_parapet", rows_outer, thickness=0.09, mat=mat_wood, smooth=True))
    parts.append(make_tube_along_points("ch_rail", rows_outer[-1], [0.054] * len(rows_outer[-1]), segments=8, mat=mat_brass))
    parts.append(make_sphere("ch_shield", radius=0.35, scale=(1.0, 0.25, 1.0), segments=14, rings=8, location=(0.0, 1.15, deck_z + 0.58), mat=mat_brass))
    parts.append(make_sphere("ch_shield_boss", radius=0.12, scale=(1.0, 0.5, 1.0), segments=10, rings=6, location=(0.0, 1.24, deck_z + 0.58), mat=mat_cloth))

    for sx in (-0.96, 0.96):
        parts.append(make_segment_between(f"ch_rear_post_{sx:.1f}", (sx, -0.82, deck_z), (sx, -0.82, deck_z + 1.15), 0.062, 0.052, segments=8, mat=mat_wood_dark))
        parts.append(make_sphere(f"ch_post_fin_{sx:.1f}", radius=0.085, segments=8, rings=6, location=(sx, -0.82, deck_z + 1.20), mat=mat_brass))

    parts.append(make_segment_between("ch_pole", (0.0, 0.95, axle_z + 0.05), (0.0, 3.25, axle_z + 0.28), 0.075, 0.055, segments=8, mat=mat_wood_dark))
    parts.append(make_segment_between("ch_yoke", (-0.98, 3.18, axle_z + 0.28), (0.98, 3.18, axle_z + 0.28), 0.06, 0.06, segments=8, mat=mat_brass))
    parts.append(make_segment_between("ch_flagpole", (0.68, -0.68, deck_z), (0.68, -0.68, deck_z + 2.85), 0.04, 0.025, segments=8, mat=mat_brass))

    flag_rows = []
    for r in range(3):
        zt = deck_z + 2.72 - r * 0.26
        flag_rows.append([(0.68 + 0.05 * math.sin((c / 4.0) * math.pi * 2.0), -0.68 - (c / 4.0) * 1.15, zt - 0.06 * (c / 4.0)) for c in range(5)])
    parts.append(make_ribbon("ch_pennant", flag_rows, thickness=0.022, mat=mat_cloth, smooth=True))

    joined = join_objects("battle_chariot", parts)
    ground_object(joined, 0.0)
    return joined


def build_kurukshetra_palace():
    """Build a weathered warm terracotta-sandstone distant fort/palace silhouette."""
    mat_stone = make_material("palace_stone", (0.48, 0.34, 0.22), metallic=0.02, roughness=0.90)
    mat_stone_dark = make_material("palace_stone_dark", (0.30, 0.21, 0.14), metallic=0.02, roughness=0.94)
    mat_gold = make_material(
        "palace_gold", (0.76, 0.56, 0.18), metallic=0.88, roughness=0.30, emission=(0.76, 0.56, 0.18), emission_strength=0.04
    )

    parts = [
        make_box("pl_base", size=(34.0, 12.0, 5.2), location=(0.0, 0.0, 2.6), mat=mat_stone_dark),
        make_box("pl_main_hall", size=(24.0, 9.5, 6.4), location=(0.0, -0.5, 8.2), mat=mat_stone),
        make_box("pl_upper_tier", size=(13.5, 7.0, 4.2), location=(0.0, -0.8, 13.0), mat=mat_stone),
    ]
    for i in range(-12, 13, 2):
        parts.append(make_box(f"pl_merlon_{i}", size=(1.1, 0.9, 1.1), location=(i * 1.32, 5.6, 5.7), mat=mat_stone))
    parts.append(make_box("pl_arch_outer", size=(5.6, 1.2, 5.4), location=(0.0, 5.8, 2.7), mat=mat_stone))
    parts.append(make_box("pl_arch_void", size=(3.4, 1.4, 4.2), location=(0.0, 5.85, 2.1), mat=mat_stone_dark))

    dome_profile = [(3.6, 0.0), (4.1, 1.0), (3.8, 2.3), (2.8, 3.5), (1.4, 4.4), (0.45, 5.0), (0.10, 5.8)]
    parts.append(make_lathe("pl_main_dome", dome_profile, segments=16, location=(0.0, -0.8, 15.0), mat=mat_stone))
    parts.append(make_segment_between("pl_main_spire", (0.0, -0.8, 20.6), (0.0, -0.8, 22.8), 0.16, 0.03, segments=8, mat=mat_gold))
    parts.append(make_sphere("pl_main_finial", radius=0.42, segments=10, rings=6, location=(0.0, -0.8, 21.1), mat=mat_gold))

    for sx in (-10.2, 10.2):
        parts.append(make_cylinder(f"pl_tower_{sx}", radius_bottom=2.8, radius_top=2.5, height=11.5, segments=12, location=(sx, 0.4, 5.75), mat=mat_stone))
        parts.append(make_torus(f"pl_tower_cornice_{sx}", major_radius=2.75, minor_radius=0.35, major_segments=14, minor_segments=6, location=(sx, 0.4, 11.4), mat=mat_stone_dark))
        sub_dome = [(2.4, 0.0), (2.7, 0.7), (2.2, 1.8), (1.2, 2.6), (0.15, 3.4)]
        parts.append(make_lathe(f"pl_sub_dome_{sx}", sub_dome, segments=12, location=(sx, 0.4, 11.5), mat=mat_stone))
        parts.append(make_segment_between(f"pl_sub_spire_{sx}", (sx, 0.4, 14.8), (sx, 0.4, 16.4), 0.12, 0.02, segments=8, mat=mat_gold))

    for sx in (-16.2, 16.2):
        parts.append(make_cylinder(f"pl_bastion_{sx}", radius_bottom=2.2, radius_top=2.0, height=8.2, segments=10, location=(sx, 2.4, 4.1), mat=mat_stone_dark))
        parts.append(make_cylinder(f"pl_bastion_cap_{sx}", radius_bottom=2.3, radius_top=0.2, height=2.6, segments=10, location=(sx, 2.4, 9.4), mat=mat_stone))

    joined = join_objects("kurukshetra_palace", parts)
    ground_object(joined, 0.0)
    return joined


def build_banyan_tree():
    """Build a gnarled dark-bark Kurukshetra banyan tree with layered olive-green canopy clusters."""
    mat_bark = make_material("banyan_bark", (0.16, 0.10, 0.06), metallic=0.02, roughness=0.92)
    mat_leaf_dark = make_material("banyan_leaf_dark", (0.09, 0.19, 0.06), metallic=0.0, roughness=0.84)
    mat_leaf_mid = make_material("banyan_leaf_mid", (0.14, 0.27, 0.08), metallic=0.0, roughness=0.80)
    mat_leaf_light = make_material("banyan_leaf_light", (0.21, 0.34, 0.10), metallic=0.0, roughness=0.76)

    parts = []
    # Main gnarled twisting trunk
    trunk_pts = [
        (0.0, 0.0, 0.0),
        (0.18, -0.08, 1.1),
        (-0.14, 0.16, 2.4),
        (0.10, -0.06, 3.8),
        (-0.04, 0.08, 5.2),
        (0.0, 0.0, 6.2),
    ]
    trunk_radii = [0.88, 0.62, 0.52, 0.44, 0.38, 0.28]
    parts.append(make_tube_along_points("bt_trunk", trunk_pts, trunk_radii, segments=10, mat=mat_bark))

    # Twisted buttress roots
    for i in range(6):
        ang = (2.0 * math.pi * i) / 6.0 + 0.25
        r_pts = [
            (math.cos(ang) * 0.46, math.sin(ang) * 0.46, 1.35),
            (math.cos(ang) * 1.05, math.sin(ang) * 1.05, 0.55),
            (math.cos(ang) * 1.72, math.sin(ang) * 1.72, 0.0),
        ]
        parts.append(make_tube_along_points(f"bt_root_{i}", r_pts, [0.26, 0.19, 0.10], segments=6, mat=mat_bark))

    # Sweeping gnarled boughs, hanging aerial roots & multi-layered canopy puffs
    bough_specs = [
        (3.1, 0.9, 5.8, 1.85),
        (-3.0, 1.2, 5.6, 1.80),
        (1.0, -2.9, 5.7, 1.75),
        (-1.4, -2.6, 5.4, 1.70),
        (0.3, 3.0, 6.1, 1.90),
        (2.2, -2.0, 6.5, 1.55),
        (-2.3, -1.7, 6.6, 1.55),
    ]
    leaf_mats = (mat_leaf_dark, mat_leaf_mid, mat_leaf_light)

    for i, (bx, by, bz, cr) in enumerate(bough_specs):
        start = Vector((0.0, 0.0, 3.6 + (i % 3) * 0.45))
        mid = Vector((bx * 0.52, by * 0.52, bz - 0.55))
        end = Vector((bx, by, bz))
        parts.append(make_tube_along_points(f"bt_bough_{i}", [start, mid, end], [0.30, 0.21, 0.12], segments=7, mat=mat_bark))

        # Hanging aerial prop roots (two per main bough)
        for ri, t_root in enumerate((0.48, 0.78)):
            anchor = start.lerp(end, t_root)
            if anchor.z > 3.2:
                parts.append(
                    make_segment_between(
                        f"bt_aerial_{i}_{ri}",
                        (anchor.x, anchor.y, anchor.z - 0.1),
                        (anchor.x + 0.12 * (ri - 0.5), anchor.y - 0.08, 0.0),
                        0.048,
                        0.068,
                        segments=6,
                        mat=mat_bark,
                    )
                )

        # Primary lower-tier dark olive cluster
        parts.append(
            make_icosphere(
                f"bt_canopy_low_{i}",
                radius=cr,
                scale=(1.28, 1.15, 0.56),
                subdivisions=2,
                location=(end.x * 1.04, end.y * 1.04, end.z + 0.45),
                mat=leaf_mats[i % 2],
                smooth=False,
                noise_amp=0.22,
                seed=i + 1,
            )
        )
        # Secondary upper-tier sunlit olive cluster offset upward
        parts.append(
            make_icosphere(
                f"bt_canopy_hi_{i}",
                radius=cr * 0.76,
                scale=(1.22, 1.10, 0.62),
                subdivisions=2,
                location=(end.x * 0.80 + 0.25, end.y * 0.80 - 0.2, end.z + 1.35),
                mat=leaf_mats[(i + 1) % 3],
                smooth=False,
                noise_amp=0.24,
                seed=i + 13,
            )
        )

    # Crown tiers for natural layered tree silhouette
    for idx, (lx, ly, lz, lr, lm) in enumerate((
        (0.0, 0.0, 7.2, 2.25, mat_leaf_dark),
        (0.9, 0.5, 8.1, 1.75, mat_leaf_mid),
        (-0.85, -0.45, 8.2, 1.65, mat_leaf_mid),
        (0.1, 0.15, 8.9, 1.55, mat_leaf_light),
    )):
        parts.append(
            make_icosphere(
                f"bt_crown_{idx}",
                radius=lr,
                scale=(1.25, 1.18, 0.60),
                subdivisions=2,
                location=(lx, ly, lz),
                mat=lm,
                smooth=False,
                noise_amp=0.22,
                seed=30 + idx,
            )
        )

    joined = join_objects("banyan_tree", parts)
    ground_object(joined, 0.0)
    return joined


def build_battle_rock():
    """Build a weathered dark sandstone/basalt rock cluster."""
    mat_rock = make_material("battle_rock_main", (0.34, 0.27, 0.21), metallic=0.02, roughness=0.94)
    mat_rock_dark = make_material("battle_rock_dark", (0.22, 0.18, 0.14), metallic=0.02, roughness=0.96)

    parts = [
        make_icosphere("rock_main", radius=1.08, scale=(1.28, 0.98, 0.72), subdivisions=2, location=(0.0, 0.0, 0.62), mat=mat_rock, smooth=False, noise_amp=0.22, seed=3),
        make_icosphere("rock_sub_1", radius=0.64, scale=(1.18, 0.88, 0.64), subdivisions=2, location=(0.90, 0.35, 0.34), mat=mat_rock_dark, smooth=False, noise_amp=0.24, seed=7),
        make_icosphere("rock_sub_2", radius=0.46, scale=(1.22, 1.0, 0.56), subdivisions=1, location=(-0.80, -0.40, 0.24), mat=mat_rock_dark, smooth=False, noise_amp=0.18, seed=11),
    ]

    joined = join_objects("battle_rock", parts)
    ground_object(joined, 0.0)
    return joined


def build_banner(variant="red"):
    """Build a tall deep-colored Kurukshetra war standard banner."""
    name = f"banner_{variant}"
    c_flag = (0.44, 0.04, 0.05) if variant == "red" else (0.04, 0.14, 0.42)

    mat_flag = make_material(f"{name}_flag", c_flag, metallic=0.04, roughness=0.80)
    mat_gold = make_material(
        f"{name}_gold", (0.78, 0.58, 0.18), metallic=0.92, roughness=0.26, emission=(0.78, 0.58, 0.18), emission_strength=0.08
    )
    mat_wood = make_material(f"{name}_wood", (0.18, 0.10, 0.05), metallic=0.05, roughness=0.76)

    parts = [
        make_cylinder(f"{name}_base", radius_bottom=0.28, radius_top=0.18, height=0.24, segments=8, location=(0, 0, 0.12), mat=mat_wood),
        make_segment_between(f"{name}_pole", (0, 0, 0.0), (0, 0, 4.55), 0.048, 0.032, segments=8, mat=mat_wood),
        make_cylinder(f"{name}_spear", radius_bottom=0.075, radius_top=0.005, height=0.38, segments=4, location=(0, 0, 4.74), rotation=(0, 0, math.radians(45)), mat=mat_gold, smooth=False),
        make_segment_between(f"{name}_cross", (-0.64, 0.06, 4.18), (0.64, 0.06, 4.18), 0.028, 0.028, segments=8, mat=mat_gold),
    ]
    for z in (1.2, 2.8, 4.2):
        parts.append(make_torus(f"{name}_ring_{z}", major_radius=0.052, minor_radius=0.012, major_segments=10, minor_segments=6, location=(0, 0, z), mat=mat_gold))

    rows = []
    num_r, num_c = 6, 4
    for r in range(num_r):
        t = r / (num_r - 1)
        z = 4.14 - t * 2.25
        y = 0.08 + 0.14 * math.sin(t * math.pi)
        half_w = 0.56 * (1.0 - 0.12 * t)
        row = []
        for c in range(num_c):
            u = (c / (num_c - 1)) * 2.0 - 1.0
            z_mod = z + (0.28 * (1.0 - abs(u)) if r == num_r - 1 else 0.0)
            row.append((u * half_w, y + 0.05 * math.cos(u * math.pi) * t, z_mod))
        rows.append(row)
    parts.append(make_ribbon(f"{name}_cloth", rows, thickness=0.022, mat=mat_flag, smooth=True))
    parts.append(make_sphere(f"{name}_emblem", radius=0.22, scale=(1.0, 0.2, 1.0), segments=12, rings=6, location=(0.0, 0.21, 3.25), mat=mat_gold))

    joined = join_objects(name, parts)
    ground_object(joined, 0.0)
    return joined


def build_mountain_ridge():
    """Build a rugged, jagged multi-peak Kurukshetra mountain range (slate blue-grey stone)."""
    mat_slate = make_material("ridge_slate", (0.26, 0.29, 0.34), metallic=0.02, roughness=0.94)
    mat_slate_dark = make_material("ridge_slate_dark", (0.18, 0.20, 0.25), metallic=0.02, roughness=0.96)
    mat_dust = make_material("ridge_dust", (0.34, 0.32, 0.30), metallic=0.0, roughness=0.95)

    # Create a wide jagged ridge mesh using displaced grid heightfield
    import bmesh
    import bpy

    bm = bmesh.new()
    nx, ny = 28, 12
    width = 68.0
    depth = 26.0
    verts_grid = []

    peaks = [
        (-22.0, 2.0, 14.5, 11.0),
        (-10.5, -1.5, 19.0, 12.5),
        (1.0, 1.0, 15.8, 10.5),
        (12.0, -0.5, 22.0, 13.0),
        (24.0, 2.5, 13.2, 10.0),
    ]

    for iy in range(ny):
        v = iy / (ny - 1)
        y = (v - 0.5) * depth
        row = []
        for ix in range(nx):
            u = ix / (nx - 1)
            x = (u - 0.5) * width
            # Fall off neatly to zero at front/back/sides
            edge_x = math.sin(u * math.pi) ** 0.7
            edge_y = math.sin(v * math.pi) ** 0.85

            h = 0.0
            for px, py, ph, pr in peaks:
                dx = (x - px) / pr
                dy = (y - py) / (pr * 0.78)
                d = math.sqrt(dx * dx + dy * dy)
                if d < 1.35:
                    # Sharp ridged mountain peak profile
                    ridge = max(0.0, 1.0 - d / 1.35) ** 1.45
                    h = max(h, ph * ridge)

            # Add deterministic rocky crag harmonics
            crag = (
                2.2 * abs(math.sin(x * 0.24 + y * 0.19))
                + 1.3 * math.sin(x * 0.53 - y * 0.41)
                + 0.8 * math.cos(x * 0.87 + y * 0.63)
            )
            z = max(0.0, (h + crag * 0.65) * edge_x * edge_y)
            row.append(bm.verts.new((x, y, z)))
        verts_grid.append(row)

    for iy in range(ny - 1):
        for ix in range(nx - 1):
            bm.faces.new((
                verts_grid[iy][ix],
                verts_grid[iy][ix + 1],
                verts_grid[iy + 1][ix + 1],
                verts_grid[iy + 1][ix],
            ))

    mesh = bpy.data.meshes.new("mountain_ridge_main")
    bm.to_mesh(mesh)
    bm.free()
    ridge_obj = bpy.data.objects.new("mountain_ridge_main", mesh)
    bpy.context.collection.objects.link(ridge_obj)
    ridge_obj.data.materials.append(mat_slate)
    ridge_obj.data.materials.append(mat_slate_dark)
    ridge_obj.data.materials.append(mat_dust)

    # Assign material indices by elevation / slope for layered dusty-slate realism
    for poly in ridge_obj.data.polygons:
        poly.use_smooth = False
        cz = poly.center.z
        if cz < 3.5:
            poly.material_index = 2  # dusty base
        elif poly.normal.x < -0.25 or cz > 14.0:
            poly.material_index = 1  # dark slate shadowed crags
        else:
            poly.material_index = 0  # mid slate stone

    ground_object(ridge_obj, 0.0)
    return ridge_obj
