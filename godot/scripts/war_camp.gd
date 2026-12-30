class_name WarCamp
extends RefCounted
## The command camp of the owner's pack 15: a place of the story by itself, and the camps seen behind the armies.

const AT := Vector3(0, 620, 0)  # high above the field, as the wheel is; the gate looks to -Z
const TABLE := AT + Vector3(0, 0.44, 5.25)
const SPOTS := [Vector3(-1.40, 0.43, 4.15), Vector3(1.40, 0.43, 4.15), Vector3(2.10, 0.43, 3.20), Vector3(2.95, 0.43, 3.55), Vector3(1.75, 0.0, 1.35), Vector3(0.85, 0.0, 1.70)]


static func _mesh(model: String, part := "") -> Mesh:
	var scene := (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
	var out: Mesh = null
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if part.is_empty() or m.name == part:
			out = m.mesh
	scene.free()
	return out


static func _many(mesh: Mesh, spots: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = WarGear.paint()
	return out


static func _at(x: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z))


## The camp itself, as the pack lays it out: gate, palisade, two towers, and the pavilion with the war table.
static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Camp"
	root.position = AT
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	plane.material = Battlefield.surface("dirt", 13.0, Color(0.62, 0.52, 0.44))
	ground.mesh = plane
	root.add_child(ground)
	for p: Array in [["camp_torana", 0.0, 0.0, -10.0, 0.0], ["camp_watchtower", -8.3, 0.0, -5.7, PI], ["camp_watchtower", 8.3, 0.0, -5.7, PI],
			["command_pavilion", 0.0, 0.0, 5.4, 0.0], ["vyuha_table", 0.0, 0.442, 5.25, 0.0], ["campaign_chest", 2.75, 0.421, 5.3, -0.21], ["water_station", -2.75, 0.421, 5.3, 0.0],
			["deepastambha", -2.46, 0.0, 1.7, 0.0], ["deepastambha", 2.46, 0.0, 1.7, 0.0], ["deepastambha", -1.9, 0.43, 6.6, 0.0], ["deepastambha", 1.9, 0.43, 6.6, 0.0],
			["armoury_stand", -6.4, 0.0, 2.4, 1.2], ["nagara", 6.2, 0.0, 1.6, -0.7]]:
		var n := WarGear.prop(p[0])
		root.add_child(n)
		n.position = Vector3(p[1], p[2], p[3])
		n.rotation.y = p[4]
	var fence: Array[Transform3D] = []
	for x: float in [-10.0, -6.0, 6.0, 10.0]:
		fence.append(_at(x, -10.0))
	for z: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		fence.append(_at(-12.0, z, PI * 0.5))
		fence.append(_at(12.0, z, -PI * 0.5))
	for x: float in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
		fence.append(_at(x, 10.0, PI))
	root.add_child(_many(_mesh("camp_stockade"), fence))
	var posts: Array[Transform3D] = []
	for x: float in [-12.0, 12.0]:
		for z: float in [-10.0, 10.0]:
			posts.append(_at(x, z))
	root.add_child(_many(_mesh("camp_post"), posts))
	# The watch: at the gate, before the pavilion and along the palisade. They look outwards, or across the way.
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var men: Array[Transform3D] = []
	for s: float in [-1.0, 1.0]:
		men.append_array([_at(s * 3.6, -11.6), _at(s * 4.3, 1.9, s * 0.2), _at(s * 4.6, -4.5, s * PI * 0.5), _at(s * 4.6, -1.5, s * PI * 0.5), _at(s * 9.6, 3.5, -s * PI * 0.5)])
	root.add_child(WarField.block(WarField.men("soldier_kaurava")["guard_near"], men, WarField.colours(), rng))
	for x: float in [-3.4, 3.4]:
		var pan := WarGear.prop("coal_brazier")
		root.add_child(pan)
		pan.position = Vector3(x, 0, -7.6)
		pan.scale = Vector3.ONE * 1.2
		AstraFX._flame(pan, Vector3(0, 0.98, 0), Vector2(0.75, 0.95), AstraFX.EMBER, AstraFX.FIRE, {"speed": 1.5, "density": 0.55})
	for l: Array in [[Vector3(0, 2.6, 2.7), 2.2, 9.0], [Vector3(0, 2.3, 6.0), 1.3, 6.0], [Vector3(0, 2.8, -8.2), 3.2, 14.0], [Vector3(-8.3, 6.0, -8.0), 2.0, 8.0], [Vector3(8.3, 6.0, -8.0), 2.0, 8.0]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.66, 0.34)
		lamp.light_energy = l[1]
		lamp.omni_range = l[2]
		lamp.position = l[0]
		root.add_child(lamp)
		var tw := lamp.create_tween().set_loops()
		tw.tween_property(lamp, "light_energy", l[1] * 0.86, 0.21)
		tw.tween_property(lamp, "light_energy", l[1] * 1.04, 0.29)
	return root


## Gate, towers and palisade far behind an army, turned to the middle of the field.
static func behind(side: Vector3, blue: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "CampBlue" if blue else "CampRed"
	root.position = side * 71.0
	root.rotation.y = atan2(side.x, side.z)
	root.scale = Vector3.ONE * 1.55
	var kind := "_blue" if blue else ""
	root.add_child(_many(_mesh("camp_far", "camp_torana" + kind), [_at(0.0, 0.0)]))
	root.add_child(_many(_mesh("camp_far", "camp_watchtower" + kind), [_at(-9.4, 2.4, PI), _at(9.4, 2.4, PI), _at(-26.0, 4.5, PI + 0.3), _at(26.0, 4.5, PI - 0.3)]))
	var fence: Array[Transform3D] = []
	for k in 6:
		for s: float in [-1.0, 1.0]:
			fence.append(_at(s * (6.0 + 4.0 * k), 0.12 * k * k, -s * 0.05 * k))
	root.add_child(_many(_mesh("camp_far", "camp_stockade"), fence))
	for m: MultiMeshInstance3D in root.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
