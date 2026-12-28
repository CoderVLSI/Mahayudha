"""Batch exporter for Mahayudha procedural 3D assets.

Usage:
    blender --background --python tools/blender/export_all.py
    blender --background --python tools/blender/export_all.py -- --only arjuna,karna
"""

import json
import os
import sys
import time

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from build_archers import ARCHER_SPECS, build_archer
from build_props import (
    build_arrow,
    build_banner,
    build_banyan_tree,
    build_battle_chariot,
    build_battle_rock,
    build_kurukshetra_palace,
    build_mountain_ridge,
    build_war_tent,
)
from common import export_glb, reset_scene


REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
MODELS_DIR = os.path.join(REPO_ROOT, "godot", "assets", "models")
MANIFEST_PATH = os.path.join(SCRIPT_DIR, "export_manifest.json")


BUILDERS = {
    # 5 heroic Mahabharata archers
    "arjuna": lambda: build_archer("arjuna"),
    "karna": lambda: build_archer("karna"),
    "bhishmacharya": lambda: build_archer("bhishmacharya"),
    "dronacharya": lambda: build_archer("dronacharya"),
    "kripacharya": lambda: build_archer("kripacharya"),
    # War arrow projectile
    "arrow": build_arrow,
    # Battlefield environment props
    "war_tent_red": lambda: build_war_tent("red"),
    "war_tent_blue": lambda: build_war_tent("blue"),
    "battle_chariot": build_battle_chariot,
    "kurukshetra_palace": build_kurukshetra_palace,
    "banyan_tree": build_banyan_tree,
    "battle_rock": build_battle_rock,
    "banner_red": lambda: build_banner("red"),
    "banner_blue": lambda: build_banner("blue"),
    "mountain_ridge": build_mountain_ridge,
}


def parse_only_arg():
    if "--" not in sys.argv:
        return None
    extra = sys.argv[sys.argv.index("--") + 1 :]
    if "--only" in extra:
        idx = extra.index("--only")
        if idx + 1 < len(extra):
            return [name.strip() for name in extra[idx + 1].split(",") if name.strip()]
    return None


def main():
    os.makedirs(MODELS_DIR, exist_ok=True)
    only = parse_only_arg()
    targets = only if only else list(BUILDERS.keys())

    manifest = {
        "generator": "tools/blender/export_all.py",
        "output_dir": "godot/assets/models",
        "coordinate_convention": "Godot 4 Y-up, -Z forward, grounded at Y=0 (except arrow centered)",
        "assets": [],
    }

    t0 = time.time()
    for asset_name in targets:
        if asset_name not in BUILDERS:
            print(f"[WARN] Unknown asset '{asset_name}', skipping.")
            continue
        reset_scene()
        obj = BUILDERS[asset_name]()
        out_path = os.path.join(MODELS_DIR, f"{asset_name}.glb")
        stats = export_glb(out_path, obj)
        entry = {
            "name": asset_name,
            "file": f"{asset_name}.glb",
            "category": "archer" if asset_name in ARCHER_SPECS else ("projectile" if asset_name == "arrow" else "prop"),
            "file_bytes": stats["file_bytes"],
            "file_kb": round(stats["file_bytes"] / 1024.0, 2),
            "triangles": stats["triangles"],
            "vertices": stats["vertices"],
            "bounding_height": stats["bounding_height"],
            "dimensions_xyz_godot": [
                stats["dimensions_blender_xyz"][0],
                stats["dimensions_blender_xyz"][2],
                stats["dimensions_blender_xyz"][1],
            ],
        }
        manifest["assets"].append(entry)
        print(
            f"[OK] {entry['file']:24s} | {entry['file_kb']:7.1f} KB | "
            f"{entry['triangles']:5d} tris | h={entry['bounding_height']:.2f}m"
        )

    elapsed = round(time.time() - t0, 2)
    manifest["total_assets"] = len(manifest["assets"])
    manifest["total_kb"] = round(sum(a["file_kb"] for a in manifest["assets"]), 2)
    manifest["export_seconds"] = elapsed

    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
        f.write("\n")

    print(
        f"[DONE] Exported {manifest['total_assets']} assets ({manifest['total_kb']:.1f} KB total) "
        f"in {elapsed}s -> {MANIFEST_PATH}"
    )


if __name__ == "__main__":
    main()
