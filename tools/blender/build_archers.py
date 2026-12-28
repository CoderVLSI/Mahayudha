"""Upgraded stylized-AAA Mahabharata archer generator for Mahayudha.

Builds 5 distinct heroic archers facing +Y in Blender (-> -Z forward in Godot 4),
standing grounded at Z = 0, targeting ~8k-13k triangles each with deep, high-contrast
PBR materials tuned for mobile gl_compatibility lighting (no chalky/blown-out albedo).

- arjuna        (deep royal indigo/gold, towering Mukut & halo, Gandiva bow)
- karna         (deep crimson/burnished bronze-gold Kavach & Kundala, solar crest, Vijaya bow)
- bhishmacharya (slate-ivory/silver-blue elder warrior, grand white beard & mane, silver great bow)
- dronacharya   (burnt saffron/dark bronze guru armor, sacred topknot & circlet, gilded bow)
- kripacharya   (deep emerald/gold royal preceptor, crisp tall crest, curved ash bow)
"""

import math
from mathutils import Euler, Vector

from common import (
    ground_object,
    join_objects,
    make_box,
    make_cylinder,
    make_lathe,
    make_material,
    make_ribbon,
    make_segment_between,
    make_sphere,
    make_torus,
    make_tube_along_points,
)


ARCHER_SPECS = {
    "arjuna": {
        "height_scale": 1.00,
        "shoulder_scale": 1.02,
        "primary": (0.04, 0.11, 0.36),      # Deep royal indigo
        "secondary": (0.08, 0.22, 0.56),    # Rich cobalt panel trim
        "metal": (0.76, 0.56, 0.16),        # Antique burnished gold
        "metal_metallic": 0.90,
        "metal_roughness": 0.28,
        "cape": (0.05, 0.14, 0.42),         # Deep Pandava royal cape
        "cape_trim": (0.82, 0.62, 0.18),    # Gold hem border
        "skin": (0.42, 0.26, 0.17),         # Rich warm bronze skin
        "hair": (0.03, 0.03, 0.04),         # Deep jet black
        "glow": (0.18, 0.62, 0.92),         # Saturated celestial cyan
        "bow_wood": (0.10, 0.07, 0.20),     # Dark indigo-ebony Gandiva
        "bow_trim": (0.82, 0.62, 0.18),
        "bow_style": "gandiva",
        "headgear": "mukut",
        "beard": "none",
        "has_kundala": False,
        "feather_color": (0.12, 0.56, 0.82),
    },
    "karna": {
        "height_scale": 1.02,
        "shoulder_scale": 1.08,
        "primary": (0.36, 0.04, 0.05),      # Deep Anga blood crimson
        "secondary": (0.56, 0.08, 0.06),    # Rich scarlet accent
        "metal": (0.82, 0.54, 0.12),        # Burnished bronze-gold Kavach
        "metal_metallic": 0.94,
        "metal_roughness": 0.25,
        "cape": (0.42, 0.04, 0.05),         # Deep crimson cloak
        "cape_trim": (0.86, 0.58, 0.14),
        "skin": (0.45, 0.28, 0.17),         # Sun-bronzed complexion
        "hair": (0.04, 0.02, 0.02),
        "glow": (0.95, 0.44, 0.08),         # Deep solar amber
        "bow_wood": (0.24, 0.06, 0.04),     # Dark mahogany Vijaya bow
        "bow_trim": (0.86, 0.58, 0.14),
        "bow_style": "vijaya",
        "headgear": "solar_crown",
        "beard": "none",
        "has_kundala": True,
        "feather_color": (0.88, 0.30, 0.08),
    },
    "bhishmacharya": {
        "height_scale": 1.06,
        "shoulder_scale": 1.10,
        "primary": (0.30, 0.34, 0.44),      # Deep slate-blue royal armor tunic
        "secondary": (0.58, 0.62, 0.68),    # Cool weathered ivory-steel
        "metal": (0.64, 0.68, 0.76),        # Burnished dark silver-blue
        "metal_metallic": 0.92,
        "metal_roughness": 0.27,
        "cape": (0.66, 0.68, 0.72),         # Noble slate-ivory mantle (not blinding white)
        "cape_trim": (0.22, 0.28, 0.42),
        "skin": (0.48, 0.33, 0.24),         # Weathered noble bronze
        "hair": (0.76, 0.77, 0.80),         # Crisp silver-white hair & beard
        "glow": (0.36, 0.64, 0.92),         # Glacial sapphire-silver accent
        "bow_wood": (0.34, 0.38, 0.46),     # Tempered gunmetal-silver great bow
        "bow_trim": (0.74, 0.78, 0.86),
        "bow_style": "silver_tower",
        "headgear": "patriarch_crown",
        "beard": "grand",
        "has_kundala": False,
        "feather_color": (0.48, 0.64, 0.84),
    },
    "dronacharya": {
        "height_scale": 0.99,
        "shoulder_scale": 1.00,
        "primary": (0.56, 0.19, 0.04),      # Burnt sacred saffron
        "secondary": (0.34, 0.07, 0.04),    # Deep temple maroon
        "metal": (0.62, 0.40, 0.15),        # Dark temple bronze
        "metal_metallic": 0.88,
        "metal_roughness": 0.32,
        "cape": (0.62, 0.22, 0.05),         # Rich saffron angavastra
        "cape_trim": (0.74, 0.48, 0.16),
        "skin": (0.43, 0.28, 0.19),
        "hair": (0.54, 0.52, 0.50),         # Weathered iron-grey hair
        "glow": (0.92, 0.54, 0.10),         # Warm sacred amber
        "bow_wood": (0.28, 0.15, 0.06),     # Seasoned dark teak bow
        "bow_trim": (0.78, 0.52, 0.16),
        "bow_style": "gilded_recurve",
        "headgear": "guru_crest",
        "beard": "trimmed",
        "has_kundala": False,
        "feather_color": (0.86, 0.46, 0.10),
    },
    "kripacharya": {
        "height_scale": 1.01,
        "shoulder_scale": 0.98,
        "primary": (0.04, 0.24, 0.15),      # Deep royal emerald
        "secondary": (0.07, 0.38, 0.22),    # Rich jade trim
        "metal": (0.76, 0.58, 0.18),        # Burnished gold preceptor trim
        "metal_metallic": 0.90,
        "metal_roughness": 0.28,
        "cape": (0.04, 0.20, 0.12),         # Dark emerald cloak
        "cape_trim": (0.80, 0.60, 0.18),
        "skin": (0.45, 0.30, 0.20),
        "hair": (0.12, 0.11, 0.12),         # Dark iron hair
        "glow": (0.12, 0.78, 0.42),         # Rich emerald energy accent
        "bow_wood": (0.18, 0.12, 0.07),     # Dark seasoned ash bow
        "bow_trim": (0.80, 0.60, 0.18),
        "bow_style": "curved_ash",
        "headgear": "emerald_crest",
        "beard": "goatee",
        "has_kundala": False,
        "feather_color": (0.14, 0.68, 0.36),
    },
}


def _build_bow_and_nocked_arrow(name_prefix, spec, mats, l_hand, r_hand):
    """Build signature recurve great bow + taut string + nocked feathered arrow."""
    style = spec["bow_style"]
    mat_wood = mats["bow_wood"]
    mat_trim = mats["bow_trim"]
    mat_glow = mats["glow"]
    mat_string = mats["bowstring"]
    mat_feather = mats["feather"]
    mat_tip = mats["steel"]

    parts = []
    hx, hy, hz = l_hand

    if style == "gandiva":
        pts = [
            (0.06, -1.08),
            (-0.19, -0.86),
            (-0.02, -0.56),
            (0.16, -0.22),
            (0.19, 0.00),
            (0.16, 0.22),
            (-0.02, 0.56),
            (-0.19, 0.86),
            (0.06, 1.08),
        ]
        radii = [0.013, 0.024, 0.031, 0.035, 0.039, 0.035, 0.031, 0.024, 0.013]
        string_y = -0.17
        string_z = 1.02
    elif style == "vijaya":
        pts = [
            (0.12, -1.10),
            (-0.18, -0.90),
            (-0.04, -0.56),
            (0.19, -0.24),
            (0.23, 0.00),
            (0.19, 0.24),
            (-0.04, 0.56),
            (-0.18, 0.90),
            (0.12, 1.10),
        ]
        radii = [0.015, 0.028, 0.036, 0.039, 0.044, 0.039, 0.036, 0.028, 0.015]
        string_y = -0.16
        string_z = 1.00
    elif style == "silver_tower":
        pts = [
            (-0.10, -1.20),
            (-0.22, -0.88),
            (0.04, -0.56),
            (0.21, -0.22),
            (0.23, 0.00),
            (0.21, 0.22),
            (0.04, 0.56),
            (-0.22, 0.88),
            (-0.10, 1.20),
        ]
        radii = [0.014, 0.026, 0.034, 0.038, 0.042, 0.038, 0.034, 0.026, 0.014]
        string_y = -0.20
        string_z = 1.10
    elif style == "gilded_recurve":
        pts = [
            (0.06, -1.02),
            (-0.16, -0.78),
            (0.04, -0.48),
            (0.16, -0.20),
            (0.18, 0.00),
            (0.16, 0.20),
            (0.04, 0.48),
            (-0.16, 0.78),
            (0.06, 1.02),
        ]
        radii = [0.012, 0.022, 0.028, 0.032, 0.036, 0.032, 0.028, 0.022, 0.012]
        string_y = -0.15
        string_z = 0.96
    else:  # curved_ash
        pts = [
            (-0.14, -1.00),
            (-0.15, -0.72),
            (0.02, -0.42),
            (0.13, -0.16),
            (0.15, 0.00),
            (0.13, 0.16),
            (0.02, 0.42),
            (-0.15, 0.72),
            (-0.14, 1.00),
        ]
        radii = [0.011, 0.019, 0.026, 0.029, 0.033, 0.029, 0.026, 0.019, 0.011]
        string_y = -0.17
        string_z = 0.94

    tilt = Euler((0.06, -0.15, 0.0), "XYZ").to_matrix()
    world_pts = [Vector((hx, hy, hz)) + (tilt @ Vector((0.0, py - 0.14, pz))) for py, pz in pts]

    # Main carved bow body
    parts.append(
        make_tube_along_points(f"{name_prefix}_bow_body", world_pts, radii, segments=12, mat=mat_wood)
    )
    # Outer metallic spine ridge along the belly of the bow
    spine_pts = [
        Vector((hx, hy, hz)) + (tilt @ Vector((0.0, py - 0.115, pz)))
        for py, pz in pts[1:-1]
    ]
    spine_radii = [r * 0.42 for r in radii[1:-1]]
    parts.append(
        make_tube_along_points(f"{name_prefix}_bow_spine", spine_pts, spine_radii, segments=8, mat=mat_trim)
    )

    # Ornate center grip handle & guard rings
    for gz in (-0.13, -0.07, 0.0, 0.07, 0.13):
        gp = Vector((hx, hy, hz)) + (tilt @ Vector((0.0, pts[4][0] - 0.14, gz)))
        parts.append(
            make_torus(
                f"{name_prefix}_bow_grip_{gz:.2f}",
                major_radius=0.044 if gz != 0.0 else 0.048,
                minor_radius=0.011,
                major_segments=14,
                minor_segments=6,
                location=gp,
                rotation=(0.06, -0.15, 0.0),
                mat=mat_trim,
            )
        )

    # Flared gold end-caps, recurve finials & subtle gems
    for sign, pt_end, prev_pt in ((-1, world_pts[0], world_pts[1]), (1, world_pts[-1], world_pts[-2])):
        tip_dir = (pt_end - prev_pt).normalized()
        tip_end = pt_end + tip_dir * 0.14
        parts.append(
            make_segment_between(
                f"{name_prefix}_bow_cap_{sign}", prev_pt.lerp(pt_end, 0.65), pt_end, 0.026, 0.032, segments=10, mat=mat_trim
            )
        )
        parts.append(
            make_segment_between(
                f"{name_prefix}_bow_tip_{sign}", pt_end, tip_end, 0.026, 0.004, segments=10, mat=mat_trim
            )
        )
        parts.append(
            make_sphere(
                f"{name_prefix}_bow_gem_{sign}",
                radius=0.024,
                segments=10,
                rings=6,
                location=pt_end,
                mat=mat_glow,
            )
        )

    # Decorative limb collar sleeves
    for idx in (2, 6):
        parts.append(
            make_sphere(
                f"{name_prefix}_bow_collar_{idx}",
                radius=0.042,
                scale=(0.82, 1.15, 0.72),
                segments=12,
                rings=8,
                location=world_pts[idx],
                mat=mat_trim,
            )
        )

    # Drawn bowstring anchored to right draw hand (subtle ready draw)
    s_bot = Vector((hx, hy, hz)) + (tilt @ Vector((0.0, string_y - 0.14, -string_z)))
    s_top = Vector((hx, hy, hz)) + (tilt @ Vector((0.0, string_y - 0.14, string_z)))
    nock_pt = Vector((hx + 0.04, r_hand.y, hz + 0.04))
    parts.append(
        make_segment_between(f"{name_prefix}_string_bot", s_bot, nock_pt, 0.0055, 0.0055, segments=6, mat=mat_string)
    )
    parts.append(
        make_segment_between(f"{name_prefix}_string_top", s_top, nock_pt, 0.0055, 0.0055, segments=6, mat=mat_string)
    )

    # Nocked feathered war arrow poised along the bow!
    arrow_rest = Vector((hx + 0.03, hy + 0.08, hz + 0.04))
    arrow_dir = (arrow_rest - nock_pt).normalized()
    arrow_tip = arrow_rest + arrow_dir * 0.48
    parts.append(
        make_segment_between(f"{name_prefix}_nocked_shaft", nock_pt, arrow_tip, 0.009, 0.008, segments=8, mat=mat_wood)
    )
    parts.append(
        make_segment_between(
            f"{name_prefix}_nocked_collar", arrow_tip - arrow_dir * 0.04, arrow_tip, 0.013, 0.014, segments=8, mat=mat_trim
        )
    )
    parts.append(
        make_segment_between(
            f"{name_prefix}_nocked_head", arrow_tip, arrow_tip + arrow_dir * 0.13, 0.026, 0.002, segments=4, mat=mat_tip
        )
    )
    fletch_pos = nock_pt + arrow_dir * 0.10
    for fi in range(3):
        ang = fi * (2.0 * math.pi / 3.0)
        parts.append(
            make_box(
                f"{name_prefix}_nocked_fletch_{fi}",
                size=(0.042, 0.13, 0.007),
                location=fletch_pos + Vector((math.cos(ang) * 0.018, 0.0, math.sin(ang) * 0.018)),
                rotation=(0.0, -ang, 0.0),
                mat=mat_feather,
            )
        )

    return parts


def _build_headgear(name_prefix, spec, mats, head_center, hs):
    style = spec["headgear"]
    mat_metal = mats["metal"]
    mat_prim = mats["primary"]
    mat_sec = mats["secondary"]
    mat_glow = mats["glow"]
    mat_hair = mats["hair"]
    hx, hy, hz = head_center
    parts = []

    if style == "mukut":
        # Multi-tiered golden Pandava Mukut crown with peacock plume & royal halo
        profile = [
            (0.118, 0.00),
            (0.134, 0.045),
            (0.120, 0.095),
            (0.138, 0.145),
            (0.110, 0.210),
            (0.118, 0.255),
            (0.088, 0.320),
            (0.056, 0.390),
            (0.028, 0.455),
            (0.008, 0.500),
        ]
        parts.append(
            make_lathe(f"{name_prefix}_mukut", profile, segments=16, location=(hx, hy, hz + 0.072), mat=mat_metal)
        )
        for tz, tr in ((0.11, 0.136), (0.21, 0.122), (0.31, 0.094)):
            parts.append(
                make_torus(
                    f"{name_prefix}_mukut_tier_{tz:.2f}",
                    major_radius=tr,
                    minor_radius=0.013,
                    major_segments=16,
                    minor_segments=6,
                    location=(hx, hy, hz + tz),
                    mat=mat_sec,
                )
            )
        parts.append(
            make_sphere(
                f"{name_prefix}_crown_gem",
                radius=0.030,
                scale=(1.0, 0.65, 1.40),
                segments=12,
                rings=8,
                location=(hx, hy + 0.128, hz + 0.155),
                mat=mat_glow,
            )
        )
        parts.append(
            make_torus(
                f"{name_prefix}_mukut_halo",
                major_radius=0.165,
                minor_radius=0.014,
                major_segments=20,
                minor_segments=8,
                location=(hx, hy - 0.05, hz + 0.19),
                rotation=(math.radians(90), 0.0, 0.0),
                mat=mat_metal,
            )
        )
        # Crown side wing crests
        for sgn in (-1, 1):
            parts.append(
                make_box(
                    f"{name_prefix}_crown_wing_{sgn}",
                    size=(0.022, 0.12, 0.18),
                    location=(hx + sgn * 0.145, hy - 0.01, hz + 0.21),
                    rotation=(math.radians(-16), sgn * math.radians(28), 0.0),
                    mat=mat_metal,
                    bevel=0.005,
                )
            )
        parts.append(
            make_cylinder(
                f"{name_prefix}_plume",
                radius_bottom=0.026,
                radius_top=0.004,
                height=0.22,
                segments=10,
                location=(hx, hy - 0.04, hz + 0.50),
                rotation=(math.radians(-20), 0.0, 0.0),
                mat=mat_prim,
            )
        )
    elif style == "solar_crown":
        # Karna's radiant multi-tiered sun-burst crown & solar disc halo
        profile = [
            (0.124, 0.00),
            (0.142, 0.055),
            (0.124, 0.12),
            (0.132, 0.17),
            (0.092, 0.27),
            (0.032, 0.39),
        ]
        parts.append(
            make_lathe(f"{name_prefix}_solar_base", profile, segments=16, location=(hx, hy, hz + 0.068), mat=mat_metal)
        )
        parts.append(
            make_torus(
                f"{name_prefix}_solar_halo",
                major_radius=0.175,
                minor_radius=0.014,
                major_segments=20,
                minor_segments=6,
                location=(hx, hy - 0.06, hz + 0.18),
                rotation=(math.radians(90), 0.0, 0.0),
                mat=mat_sec,
            )
        )
        # 9 bold radiating solar spikes
        for i in range(9):
            ang = math.radians(-80 + i * 20)
            dx = math.sin(ang)
            dy = -0.18
            dz = math.cos(ang)
            p1 = (hx + dx * 0.10, hy + dy * 0.25, hz + 0.14 + dz * 0.08)
            ray_len = 0.26 if i % 2 == 0 else 0.19
            p2 = (hx + dx * (0.10 + ray_len * 0.72), hy + dy * 0.65, hz + 0.18 + dz * ray_len)
            parts.append(
                make_segment_between(
                    f"{name_prefix}_sun_ray_{i}",
                    p1,
                    p2,
                    0.020,
                    0.003,
                    segments=8,
                    mat=mat_glow if i == 4 else mat_metal,
                )
            )
    elif style == "patriarch_crown":
        # Bhishmacharya's grand silver-blue multi-tiered crown & sculpted flowing white mane
        profile = [
            (0.130, 0.00),
            (0.146, 0.055),
            (0.130, 0.12),
            (0.140, 0.17),
            (0.112, 0.24),
            (0.070, 0.33),
            (0.018, 0.42),
        ]
        parts.append(
            make_lathe(f"{name_prefix}_patriarch_crown", profile, segments=16, location=(hx, hy, hz + 0.07), mat=mat_metal)
        )
        for tz, tr in ((0.085, 0.142), (0.175, 0.132)):
            parts.append(
                make_torus(
                    f"{name_prefix}_crown_band_{tz:.2f}",
                    major_radius=tr,
                    minor_radius=0.016,
                    major_segments=18,
                    minor_segments=6,
                    location=(hx, hy, hz + tz),
                    mat=mat_glow if tz < 0.1 else mat_prim,
                )
            )
        # Majestic layered flowing white hair mane behind shoulders
        for idx, (mx, my, mz, sc) in enumerate((
            (0.0, -0.10, -0.04, (1.12, 0.72, 1.38)),
            (-0.10, -0.09, -0.12, (0.68, 0.56, 1.25)),
            (0.10, -0.09, -0.12, (0.68, 0.56, 1.25)),
        )):
            parts.append(
                make_sphere(
                    f"{name_prefix}_mane_{idx}",
                    radius=0.142,
                    scale=sc,
                    segments=14,
                    rings=10,
                    location=(hx + mx, hy + my, hz + mz),
                    mat=mat_hair,
                )
            )
    elif style == "guru_crest":
        # Dronacharya's sacred bronze layered circlet & tall sculpted sage topknot (jata/sikha)
        parts.append(
            make_torus(
                f"{name_prefix}_circlet_lower",
                major_radius=0.124,
                minor_radius=0.018,
                major_segments=18,
                minor_segments=8,
                location=(hx, hy, hz + 0.068),
                mat=mat_metal,
            )
        )
        parts.append(
            make_torus(
                f"{name_prefix}_circlet_upper",
                major_radius=0.118,
                minor_radius=0.012,
                major_segments=18,
                minor_segments=6,
                location=(hx, hy, hz + 0.105),
                mat=mat_sec,
            )
        )
        parts.append(
            make_sphere(
                f"{name_prefix}_topknot_base",
                radius=0.092,
                scale=(1.02, 1.0, 1.22),
                segments=14,
                rings=10,
                location=(hx, hy - 0.02, hz + 0.18),
                mat=mat_hair,
            )
        )
        parts.append(
            make_sphere(
                f"{name_prefix}_topknot_bun",
                radius=0.064,
                scale=(1.0, 0.96, 1.15),
                segments=12,
                rings=8,
                location=(hx, hy - 0.04, hz + 0.27),
                mat=mat_hair,
            )
        )
        parts.append(
            make_torus(
                f"{name_prefix}_topknot_ring",
                major_radius=0.074,
                minor_radius=0.015,
                major_segments=14,
                minor_segments=6,
                location=(hx, hy - 0.02, hz + 0.145),
                mat=mat_metal,
            )
        )
        parts.append(
            make_cylinder(
                f"{name_prefix}_crest_pin",
                radius_bottom=0.016,
                radius_top=0.004,
                height=0.22,
                segments=10,
                location=(hx, hy - 0.02, hz + 0.30),
                rotation=(math.radians(-14), 0.0, 0.0),
                mat=mat_glow,
            )
        )
    else:  # emerald_crest
        # Kripacharya's crisp tall emerald & gold multi-tiered preceptor crest
        profile = [
            (0.120, 0.00),
            (0.132, 0.06),
            (0.114, 0.14),
            (0.088, 0.22),
            (0.056, 0.31),
            (0.020, 0.40),
        ]
        parts.append(
            make_lathe(f"{name_prefix}_preceptor_crown", profile, segments=14, location=(hx, hy, hz + 0.07), mat=mat_prim)
        )
        parts.append(
            make_torus(
                f"{name_prefix}_preceptor_rim",
                major_radius=0.130,
                minor_radius=0.016,
                major_segments=18,
                minor_segments=6,
                location=(hx, hy, hz + 0.08),
                mat=mat_metal,
            )
        )
        parts.append(
            make_box(
                f"{name_prefix}_emerald_fin",
                size=(0.026, 0.18, 0.28),
                location=(hx, hy - 0.01, hz + 0.25),
                rotation=(math.radians(-15), 0.0, 0.0),
                mat=mat_metal,
                bevel=0.006,
            )
        )
        parts.append(
            make_sphere(
                f"{name_prefix}_emerald_gem",
                radius=0.028,
                scale=(0.82, 0.62, 1.38),
                segments=12,
                rings=8,
                location=(hx, hy + 0.122, hz + 0.145),
                mat=mat_glow,
            )
        )

    return parts


def build_archer(archer_id):
    """Build an upgraded stylized-AAA Mahabharata archer mesh (~8k-13k tris)."""
    spec = ARCHER_SPECS[archer_id]
    hs = spec["height_scale"]
    ss = spec["shoulder_scale"]

    mats = {
        "primary": make_material(f"{archer_id}_primary", spec["primary"], metallic=0.14, roughness=0.58),
        "secondary": make_material(f"{archer_id}_secondary", spec["secondary"], metallic=0.20, roughness=0.50),
        "metal": make_material(
            f"{archer_id}_metal",
            spec["metal"],
            metallic=spec["metal_metallic"],
            roughness=spec["metal_roughness"],
            emission=spec["metal"],
            emission_strength=0.06,
        ),
        "cape": make_material(f"{archer_id}_cape", spec["cape"], metallic=0.04, roughness=0.78),
        "cape_trim": make_material(f"{archer_id}_cape_trim", spec["cape_trim"], metallic=0.78, roughness=0.34),
        "skin": make_material(f"{archer_id}_skin", spec["skin"], metallic=0.02, roughness=0.56),
        "hair": make_material(f"{archer_id}_hair", spec["hair"], metallic=0.05, roughness=0.68),
        "glow": make_material(
            f"{archer_id}_glow",
            spec["glow"],
            metallic=0.20,
            roughness=0.22,
            emission=spec["glow"],
            emission_strength=0.75,
        ),
        "bow_wood": make_material(f"{archer_id}_bow_wood", spec["bow_wood"], metallic=0.22, roughness=0.40),
        "bow_trim": make_material(
            f"{archer_id}_bow_trim",
            spec["bow_trim"],
            metallic=0.92,
            roughness=0.24,
            emission=spec["bow_trim"],
            emission_strength=0.08,
        ),
        "bowstring": make_material(f"{archer_id}_bowstring", (0.86, 0.82, 0.72), metallic=0.08, roughness=0.48),
        "leather": make_material(f"{archer_id}_leather", (0.18, 0.10, 0.05), metallic=0.05, roughness=0.74),
        "steel": make_material(f"{archer_id}_steel", (0.76, 0.79, 0.84), metallic=0.94, roughness=0.20),
        "feather": make_material(
            f"{archer_id}_feather",
            spec["feather_color"],
            metallic=0.08,
            roughness=0.48,
            emission=spec["feather_color"],
            emission_strength=0.08,
        ),
    }

    parts = []

    # --- 1. Athletic Legs, Knee Guards, Greaves & Boots ---
    hip_z = 0.92 * hs
    knee_z = 0.48 * hs
    ankle_z = 0.09 * hs

    left_hip = Vector((-0.145 * ss, 0.02, hip_z))
    left_knee = Vector((-0.195 * ss, 0.10, knee_z))
    left_ankle = Vector((-0.23 * ss, 0.05, ankle_z))

    right_hip = Vector((0.145 * ss, -0.02, hip_z))
    right_knee = Vector((0.205 * ss, -0.06, knee_z))
    right_ankle = Vector((0.25 * ss, -0.11, ankle_z))

    for side_name, hip, knee, ankle in (
        ("L", left_hip, left_knee, left_ankle),
        ("R", right_hip, right_knee, right_ankle),
    ):
        parts.append(
            make_segment_between(f"{archer_id}_thigh_{side_name}", hip, knee, 0.122 * ss, 0.086, segments=14, mat=mats["primary"])
        )
        # Sculpted knee plate + rim
        parts.append(
            make_sphere(
                f"{archer_id}_knee_{side_name}",
                radius=0.076,
                scale=(1.0, 1.12, 0.98),
                segments=12,
                rings=8,
                location=knee + Vector((0, 0.032, 0)),
                mat=mats["metal"],
            )
        )
        parts.append(
            make_segment_between(f"{archer_id}_shin_{side_name}", knee, ankle, 0.076, 0.058, segments=12, mat=mats["metal"])
        )
        # Shin guard leather straps
        for st in (0.3, 0.7):
            sp = knee.lerp(ankle, st)
            parts.append(
                make_torus(
                    f"{archer_id}_shin_strap_{side_name}_{st:.1f}",
                    major_radius=0.068,
                    minor_radius=0.010,
                    major_segments=12,
                    minor_segments=6,
                    location=sp,
                    mat=mats["leather"],
                )
            )
        # Armored boot
        parts.append(
            make_box(
                f"{archer_id}_boot_{side_name}",
                size=(0.118, 0.25, 0.095),
                location=ankle + Vector((0.0, 0.095, -0.038)),
                mat=mats["leather"],
                bevel=0.022,
            )
        )
        parts.append(
            make_torus(
                f"{archer_id}_anklet_{side_name}",
                major_radius=0.066,
                minor_radius=0.013,
                major_segments=14,
                minor_segments=6,
                location=ankle + Vector((0, 0, 0.022)),
                mat=mats["metal"],
            )
        )

    # --- 2. Pleated Flowing Dhoti, Layered Cloth Panels & Hip Tassets ---
    dhoti_profile = [
        (0.32 * ss, 0.48 * hs),
        (0.28 * ss, 0.64 * hs),
        (0.23 * ss, 0.82 * hs),
        (0.195 * ss, 0.96 * hs),
    ]
    parts.append(make_lathe(f"{archer_id}_dhoti", dhoti_profile, segments=18, mat=mats["primary"]))

    # Sculpted vertical pleated cloth folds around the dhoti
    for i in range(8):
        ang = (2.0 * math.pi * i) / 8.0
        px = math.cos(ang) * 0.255 * ss
        py = math.sin(ang) * 0.245 * ss
        parts.append(
            make_box(
                f"{archer_id}_pleat_{i}",
                size=(0.062, 0.038, 0.44 * hs),
                location=(px, py, 0.72 * hs),
                rotation=(math.radians(6) * math.sin(ang), -math.radians(6) * math.cos(ang), ang + math.pi * 0.5),
                mat=mats["secondary"] if i % 2 == 0 else mats["primary"],
                bevel=0.010,
            )
        )

    # Front & rear royal tabard panels with gold borders
    for sgn, label in ((1, "front"), (-1, "back")):
        parts.append(
            make_box(
                f"{archer_id}_tabard_{label}",
                size=(0.22 * ss, 0.042, 0.46 * hs),
                location=(0.0, sgn * 0.22 * ss, 0.72 * hs),
                rotation=(sgn * math.radians(-8), 0.0, 0.0),
                mat=mats["secondary"],
                bevel=0.012,
            )
        )
        parts.append(
            make_box(
                f"{archer_id}_tabard_trim_{label}",
                size=(0.078 * ss, 0.052, 0.40 * hs),
                location=(0.0, sgn * 0.23 * ss, 0.70 * hs),
                rotation=(sgn * math.radians(-8), 0.0, 0.0),
                mat=mats["metal"],
                bevel=0.008,
            )
        )

    # Hip armor tassets (layered plates flanking waist)
    for sgn, sname in ((-1, "L"), (1, "R")):
        parts.append(
            make_box(
                f"{archer_id}_tasset_{sname}",
                size=(0.045, 0.22, 0.28 * hs),
                location=(sgn * 0.245 * ss, 0.0, 0.84 * hs),
                rotation=(0.0, sgn * math.radians(16), 0.0),
                mat=mats["metal"],
                bevel=0.010,
            )
        )

    # Ornate belt / Kamarbandh + hanging waist sash
    parts.append(
        make_torus(
            f"{archer_id}_belt",
            major_radius=0.205 * ss,
            minor_radius=0.040,
            major_segments=20,
            minor_segments=8,
            location=(0.0, 0.0, 0.96 * hs),
            mat=mats["metal"],
        )
    )
    parts.append(
        make_torus(
            f"{archer_id}_sash_waist",
            major_radius=0.215 * ss,
            minor_radius=0.024,
            major_segments=18,
            minor_segments=6,
            location=(0.0, 0.0, 0.92 * hs),
            rotation=(math.radians(8), math.radians(-6), 0.0),
            mat=mats["cape_trim"],
        )
    )
    parts.append(
        make_sphere(
            f"{archer_id}_belt_buckle",
            radius=0.058,
            scale=(1.15, 0.52, 1.02),
            segments=12,
            rings=8,
            location=(0.0, 0.225 * ss, 0.96 * hs),
            mat=mats["glow"],
        )
    )

    # --- 3. Sculpted Muscular Torso & Layered Kavach Chestplate ---
    torso_profile = [
        (0.17 * ss, 0.95 * hs),
        (0.195 * ss, 1.12 * hs),
        (0.258 * ss, 1.32 * hs),
        (0.268 * ss, 1.44 * hs),
        (0.142 * ss, 1.54 * hs),
    ]
    parts.append(
        make_lathe(
            f"{archer_id}_torso",
            torso_profile,
            segments=18,
            mat=mats["metal"] if archer_id == "karna" else mats["primary"],
        )
    )
    # Sculpted pectorals/chest armor plate
    parts.append(
        make_sphere(
            f"{archer_id}_kavach_chest",
            radius=0.225 * ss,
            scale=(1.14, 0.70, 0.88),
            segments=16,
            rings=10,
            location=(0.0, 0.08, 1.34 * hs),
            mat=mats["metal"],
        )
    )
    # Abdominal plate ridges
    for az, ar in ((1.06, 0.178), (1.16, 0.192)):
        parts.append(
            make_box(
                f"{archer_id}_ab_plate_{az:.2f}",
                size=(ar * 1.4 * ss, 0.06, 0.075 * hs),
                location=(0.0, ar * 0.92, az * hs),
                mat=mats["metal"],
                bevel=0.015,
            )
        )
    # Chest solar/royal medallion
    parts.append(
        make_sphere(
            f"{archer_id}_chest_medallion",
            radius=0.066,
            scale=(1.0, 0.46, 1.0),
            segments=14,
            rings=8,
            location=(0.0, 0.228 * ss, 1.34 * hs),
            mat=mats["glow"],
        )
    )
    # Diagonal leather quiver strap across chest
    parts.append(
        make_segment_between(
            f"{archer_id}_quiver_strap",
            (-0.18 * ss, 0.19, 0.98 * hs),
            (0.20 * ss, 0.16, 1.46 * hs),
            0.028,
            0.028,
            segments=8,
            mat=mats["leather"],
        )
    )
    # Ornate collar gorget
    parts.append(
        make_torus(
            f"{archer_id}_gorget",
            major_radius=0.152 * ss,
            minor_radius=0.035,
            major_segments=18,
            minor_segments=8,
            location=(0.0, 0.0, 1.50 * hs),
            mat=mats["metal"],
        )
    )

    # --- 4. Layered Shoulder Pauldrons (Kavach) ---
    for side_sign, side_name in ((-1, "L"), (1, "R")):
        sh_pos = Vector((side_sign * 0.295 * ss, 0.0, 1.42 * hs))
        # Upper dome plate
        parts.append(
            make_sphere(
                f"{archer_id}_pauldron_{side_name}",
                radius=0.145 * ss,
                scale=(1.18, 0.98, 0.84),
                segments=14,
                rings=10,
                location=sh_pos + Vector((side_sign * 0.03, 0.0, 0.025)),
                rotation=(0.0, side_sign * math.radians(18), 0.0),
                mat=mats["metal"],
            )
        )
        # Second overlapping lower lamination plate
        parts.append(
            make_sphere(
                f"{archer_id}_pauldron_sub_{side_name}",
                radius=0.125 * ss,
                scale=(1.12, 0.94, 0.56),
                segments=12,
                rings=8,
                location=sh_pos + Vector((side_sign * 0.05, 0.0, -0.065)),
                rotation=(0.0, side_sign * math.radians(26), 0.0),
                mat=mats["secondary"],
            )
        )
        # Flared royal shoulder fin spike
        parts.append(
            make_box(
                f"{archer_id}_pauldron_fin_{side_name}",
                size=(0.034, 0.19, 0.13),
                location=sh_pos + Vector((side_sign * 0.13 * ss, 0.0, 0.095)),
                rotation=(0.0, side_sign * math.radians(34), 0.0),
                mat=mats["metal"],
                bevel=0.008,
            )
        )

    # --- 5. Neck, Sculpted Head, Facial Hair & Kundala ---
    neck_z = 1.55 * hs
    head_center = Vector((0.0, 0.01, 1.69 * hs))
    parts.append(
        make_cylinder(
            f"{archer_id}_neck",
            radius_bottom=0.075,
            radius_top=0.066,
            height=0.13 * hs,
            segments=12,
            location=(0.0, 0.0, neck_z),
            mat=mats["skin"],
        )
    )
    parts.append(
        make_sphere(
            f"{archer_id}_head",
            radius=0.120,
            scale=(0.94, 1.02, 1.13),
            segments=16,
            rings=12,
            location=head_center,
            mat=mats["skin"],
        )
    )
    parts.append(
        make_box(
            f"{archer_id}_nose",
            size=(0.028, 0.048, 0.058),
            location=(0.0, 0.120, head_center.z - 0.012),
            mat=mats["skin"],
            bevel=0.008,
        )
    )
    # Brow ridge & glowing eyes
    parts.append(
        make_box(
            f"{archer_id}_brow",
            size=(0.115, 0.032, 0.020),
            location=(0.0, 0.108, head_center.z + 0.044),
            mat=mats["hair"],
            bevel=0.006,
        )
    )
    for sx in (-0.042, 0.042):
        parts.append(
            make_sphere(
                f"{archer_id}_eye_{sx:.2f}",
                radius=0.014,
                segments=8,
                rings=6,
                location=(sx, 0.108, head_center.z + 0.022),
                mat=mats["glow"],
            )
        )

    # Golden Kundala earrings for Karna
    if spec["has_kundala"]:
        for side_sign in (-1, 1):
            parts.append(
                make_torus(
                    f"{archer_id}_kundala_{side_sign}",
                    major_radius=0.048,
                    minor_radius=0.013,
                    major_segments=14,
                    minor_segments=6,
                    location=(side_sign * 0.124, 0.0, head_center.z - 0.026),
                    rotation=(0.0, math.radians(90), 0.0),
                    mat=mats["metal"],
                )
            )

    beard_style = spec["beard"]
    if beard_style == "grand":
        parts.append(
            make_cylinder(
                f"{archer_id}_beard_main",
                radius_bottom=0.034,
                radius_top=0.102,
                height=0.28,
                segments=12,
                location=(0.0, 0.078, head_center.z - 0.17),
                rotation=(math.radians(15), 0.0, 0.0),
                mat=mats["hair"],
            )
        )
        for sx in (-0.055, 0.055):
            parts.append(
                make_cylinder(
                    f"{archer_id}_beard_side_{sx:.2f}",
                    radius_bottom=0.018,
                    radius_top=0.044,
                    height=0.19,
                    segments=8,
                    location=(sx, 0.068, head_center.z - 0.12),
                    rotation=(math.radians(12), sx * -1.4, 0.0),
                    mat=mats["hair"],
                )
            )
        parts.append(
            make_box(
                f"{archer_id}_mustache",
                size=(0.145, 0.044, 0.036),
                location=(0.0, 0.110, head_center.z - 0.048),
                mat=mats["hair"],
                bevel=0.01,
            )
        )
    elif beard_style == "trimmed":
        parts.append(
            make_sphere(
                f"{archer_id}_beard",
                radius=0.076,
                scale=(0.98, 0.74, 1.18),
                segments=12,
                rings=8,
                location=(0.0, 0.078, head_center.z - 0.098),
                mat=mats["hair"],
            )
        )
        parts.append(
            make_box(
                f"{archer_id}_mustache",
                size=(0.118, 0.036, 0.026),
                location=(0.0, 0.106, head_center.z - 0.048),
                mat=mats["hair"],
                bevel=0.008,
            )
        )
    elif beard_style == "goatee":
        parts.append(
            make_cylinder(
                f"{archer_id}_beard",
                radius_bottom=0.012,
                radius_top=0.044,
                height=0.11,
                segments=10,
                location=(0.0, 0.090, head_center.z - 0.102),
                rotation=(math.radians(16), 0.0, 0.0),
                mat=mats["hair"],
            )
        )

    parts.append(
        make_sphere(
            f"{archer_id}_hair_cap",
            radius=0.124,
            scale=(0.96, 1.0, 0.96),
            segments=14,
            rings=10,
            location=(0.0, -0.025, head_center.z + 0.018),
            mat=mats["hair"],
        )
    )
    parts.extend(_build_headgear(archer_id, spec, mats, head_center, hs))

    # --- 6. Muscular Arms & Armored Bracers ---
    l_shoulder = Vector((-0.295 * ss, 0.02, 1.40 * hs))
    l_elbow = Vector((-0.27 * ss, 0.29, 1.33 * hs))
    l_hand = Vector((-0.12 * ss, 0.56, 1.36 * hs))

    r_shoulder = Vector((0.295 * ss, -0.02, 1.40 * hs))
    r_elbow = Vector((0.40 * ss, -0.15, 1.28 * hs))
    r_hand = Vector((0.18 * ss, 0.15, 1.32 * hs))

    for side_name, sh, el, ha in (
        ("L", l_shoulder, l_elbow, l_hand),
        ("R", r_shoulder, r_elbow, r_hand),
    ):
        parts.append(
            make_segment_between(f"{archer_id}_upper_arm_{side_name}", sh, el, 0.072 * ss, 0.058, segments=12, mat=mats["skin"])
        )
        mid_arm = sh.lerp(el, 0.44)
        parts.append(
            make_sphere(
                f"{archer_id}_armlet_{side_name}",
                radius=0.074,
                scale=(1.0, 1.0, 0.68),
                segments=12,
                rings=8,
                location=mid_arm,
                mat=mats["metal"],
            )
        )
        parts.append(
            make_segment_between(f"{archer_id}_bracer_{side_name}", el, ha, 0.062, 0.046, segments=12, mat=mats["metal"])
        )
        parts.append(
            make_torus(
                f"{archer_id}_bracer_rim_{side_name}",
                major_radius=0.060,
                minor_radius=0.011,
                major_segments=12,
                minor_segments=6,
                location=el.lerp(ha, 0.2),
                mat=mats["secondary"],
            )
        )
        parts.append(
            make_sphere(f"{archer_id}_hand_{side_name}", radius=0.048, segments=10, rings=8, location=ha, mat=mats["skin"])
        )

    # --- 7. Fuller Angled Quiver with 6 Feathered Arrows ---
    q_bot = Vector((-0.11, -0.22, 1.00 * hs))
    q_top = Vector((0.20, -0.21, 1.58 * hs))
    parts.append(
        make_segment_between(f"{archer_id}_quiver", q_bot, q_top, 0.076, 0.098, segments=14, mat=mats["leather"])
    )
    for qt in (0.25, 0.65, 1.0):
        parts.append(
            make_torus(
                f"{archer_id}_quiver_band_{qt:.2f}",
                major_radius=0.076 + 0.022 * qt,
                minor_radius=0.013,
                major_segments=14,
                minor_segments=6,
                location=q_bot.lerp(q_top, qt),
                rotation=(0.0, math.radians(28), 0.0),
                mat=mats["metal"],
            )
        )
    q_dir = (q_top - q_bot).normalized()
    for i in range(6):
        ang = (2.0 * math.pi * i) / 6.0
        offset = Vector((math.cos(ang) * 0.042, math.sin(ang) * 0.036, 0.0))
        a_start = q_top + offset - q_dir * 0.05
        a_end = q_top + offset + q_dir * (0.23 + (i % 2) * 0.05)
        parts.append(
            make_segment_between(f"{archer_id}_q_arrow_{i}", a_start, a_end, 0.0085, 0.0085, segments=6, mat=mats["bow_wood"])
        )
        parts.append(
            make_box(
                f"{archer_id}_q_feather_{i}",
                size=(0.048, 0.010, 0.11),
                location=a_end - q_dir * 0.05,
                rotation=(0.0, math.radians(28), ang),
                mat=mats["feather"],
            )
        )

    # --- 8. Dramatic Billowing Angled Angavastra / Royal Cape with Gold Hem ---
    cape_rows = []
    num_rows = 8
    num_cols = 7
    for r in range(num_rows):
        t = r / (num_rows - 1)
        z = (1.47 - t * 1.26) * hs
        y = -0.16 - 0.12 * t - 0.24 * (t ** 1.5) - 0.06 * math.sin(t * math.pi)
        sway_x = 0.14 * (t ** 1.3)
        half_w = (0.22 + 0.24 * t) * ss
        row = []
        for c in range(num_cols):
            u = (c / (num_cols - 1)) * 2.0 - 1.0
            x = sway_x + u * half_w
            wave = 0.055 * math.sin(u * math.pi * 2.0) * t
            row.append((x, y + wave, z))
        cape_rows.append(row)
    parts.append(
        make_ribbon(f"{archer_id}_cape", cape_rows, thickness=0.020, mat=mats["cape"], smooth=True)
    )
    # Gold hem ribbon strip at bottom of cape
    parts.append(
        make_tube_along_points(
            f"{archer_id}_cape_hem",
            cape_rows[-1],
            [0.018] * num_cols,
            segments=6,
            mat=mats["cape_trim"],
        )
    )

    # --- 9. Signature Great Bow + Drawn Nocked Arrow ---
    parts.extend(_build_bow_and_nocked_arrow(archer_id, spec, mats, l_hand, r_hand))

    joined = join_objects(archer_id, parts)
    ground_object(joined, 0.0)
    return joined
