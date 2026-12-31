# Mahayudha • 16 • Krishna and Arjuna at Kurukshetra

![Krishna teaching Arjuna](Gita.jpg)

Krishna turns from the team to address Arjuna. Arjuna stands with hands folded and Gandiva laid beside him. Four white horses stand in harness beneath the Kapidhvaja standard.

![Complete chariot](Pack-16.jpg)

## Choose a file

- Pack-16.zip is the full Godot and Blender kit. Extract it at the repository root. It includes the unchanged Gandiva GLB and import settings from Pack 14 so it can be used on its own.
- Pack-16-GLB.zip contains the complete posed composition in one portable GLB. It is a static option for viewers and other engines.
- Open art/battlefield/gita_ratha.blend for the assembly with the two 77-bone characters and four 20-bone horses. Select an armature and use Pose Mode to edit the staging. The other Blender files contain individual pieces.
- Instance res://assets/ratha/gita_ratha.tscn for the dialogue scene or res://assets/ratha/four_horse_ratha.tscn for the empty chariot with the team and two standing markers. Supply terrain, lights and your camera. The preview lighting and ground are separate.

## Staging and scale

The axle is centered at X = Z = 0, with ground at Y = 0. In Godot, local −Z points forward. Keep the root scale at 1 for metres. The assembly is 4.495 m wide, 8.429 m long and 5.045 m tall. The front extends to Z = −6.469 m. A centered passage over level ground fits through the Pack 15 gate, with about 10 cm of vertical clearance to its collision box.

For a dialogue view, place an orthographic camera near (6, 2.885, 0.45) in the chariot's local frame and aim it at (0, 2.434, 0.005). Use a horizontal width of about 2 m. The Godot wheel meshes rotate about local X at (±1.10, 0.87, 0). For forward travel, rotate them by −distance / 0.87 radians.

## Components and limits

- partha_ratha has independent wheels, chassis, parasol and a gold monkey standard.
- partha_harness includes the crossbar, traces and reins secured to the front rail. The tack is modeled for the resting pose. Link or animate it separately if you move the horses.
- partha_steed is the rigged white draught horse, instanced four times in Godot.
- partha_arjuna is a new standalone rigged archer with sapphire armor and a quiver. It does not replace arjuna.glb.
- gita_krishna and gita_arjuna are the baked poses used in the dialogue scene. The editable character rigs remain in the Blender master.

These are detailed cinematic assets. The full assembly is about one million triangles. Profile or simplify it before using many chariots on mobile. There are no animation clips, collision shapes, dialogue recordings or vehicle controls.
