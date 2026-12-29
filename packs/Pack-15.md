# Mahayudha • 15 • Kurukshetra command camp

Nine individual models and an assembled Godot scene with 33 model instances and 26 simple collision boxes. The props use metres with Godot +Y up and −Z forward. The studio and sandy ground in the preview renders are for presentation.

## Place the camp

After extraction, instance res://assets/camp/kurukshetra_camp.tscn on flat terrain. Use your existing ground collider and lights. The wall centerlines span 24 × 20 m. Leave extra clearance for trim and the gate pillars. The entrance faces −Z at (0, 0, −10). The table stands inside the pavilion near (0, 0.442, 5.25). Leave the root scale at 1 for metre units.

The attached StaticBody3D provides coarse blocking for major structures, steps and furniture. Move or remove its corresponding shapes if you rearrange the meshes. Ladders and chests are decorative. The lookout towers block ground access beneath the deck. The lamp flames use an emissive material. Add lights, navigation and interactions to suit the level.

## Modules

- camp_torana spans 8 m. The clear opening is 5.70 m wide and 5.15 m high, designed for the Pack 11 chariot.
- camp_stockade repeats at 4 m intervals on X. Place camp_post at the ends or corners.
- camp_watchtower has a 4 m square footprint and a deck 4.05 m above the ground.
- command_pavilion has a 0.42 m floor, a 0.441 m carpet center and steps at the front.
- vyuha_table includes a map with a circular formation facing an advancing wedge.
- deepastambha, campaign_chest and water_station supply the lighting prop, storage and water vessels.

The individual GLBs are static and do not contain the assembled scene's collision boxes. All nine also have editable Blender sources. No other pack is required.

## Installation

Extract the archive at the repository root. The Blender sources and preview stay outside the Godot project. The GLBs and their import settings land under godot/assets/models. For a different engine, use the GLBs alone. For a different Godot folder, let Godot regenerate the .import files.

## Godot 4.7.2 import test

| File | Meshes | Bones | Triangles |
| --- | ---: | ---: | ---: |
| camp_torana | 1 | 0 | 33812 |
| command_pavilion | 1 | 0 | 33336 |
| camp_watchtower | 1 | 0 | 16256 |
| camp_stockade | 1 | 0 | 4472 |
| camp_post | 1 | 0 | 3436 |
| vyuha_table | 1 | 0 | 21062 |
| deepastambha | 1 | 0 | 14296 |
| campaign_chest | 1 | 0 | 4346 |
| water_station | 1 | 0 | 13308 |
