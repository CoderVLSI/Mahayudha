class_name WarField
extends RefCounted
## The war around the duel: two armies, arrow storms, and the light of each hour. Used by the battles
## of the eighteen days and by their cutscenes.

const BLUE := Vector3(-0.737154, 0.0, 0.675725)  # the Pandava side of the field
const ALONG := Vector3(0.675725, 0.0, 0.737154)  # between the armies

## sun: colour, strength, height in degrees; air: ambient colour and strength; fog: colour, density;
## then how far the sun has set, the tone laid over the sky, and night.
const LIGHTS := {
	"morning": {"sun": Color(1.0, 0.84, 0.62), "power": 1.25, "high": 15.0, "air": Color(0.48, 0.50, 0.60), "fill": 0.40, "fog": Color(0.82, 0.64, 0.46), "haze": 0.0055, "set": 0.30, "tone": Color(1.0, 0.98, 0.94), "night": 0.0},
	"noon": {"sun": Color(1.0, 0.91, 0.76), "power": 1.25, "high": 38.0, "air": Color(0.44, 0.49, 0.58), "fill": 0.36, "fog": Color(0.68, 0.59, 0.49), "haze": 0.0042, "set": 0.0, "tone": Color.WHITE, "night": 0.0},
	"dusk": {"sun": Color(1.0, 0.62, 0.34), "power": 1.55, "high": 12.0, "air": Color(0.46, 0.45, 0.60), "fill": 0.44, "fog": Color(0.72, 0.38, 0.22), "haze": 0.0055, "set": 1.0, "tone": Color.WHITE, "night": 0.0},
	"storm": {"sun": Color(0.70, 0.76, 0.90), "power": 0.75, "high": 34.0, "air": Color(0.46, 0.51, 0.62), "fill": 0.50, "fog": Color(0.33, 0.35, 0.40), "haze": 0.0085, "set": 0.0, "tone": Color(0.34, 0.38, 0.47), "night": 0.0},
	"night": {"sun": Color(0.52, 0.64, 1.0), "power": 0.95, "high": 36.0, "air": Color(0.34, 0.41, 0.66), "fill": 0.85, "fog": Color(0.05, 0.06, 0.12), "haze": 0.0075, "set": 0.0, "tone": Color(0.5, 0.5, 0.6), "night": 1.0},
	"eclipse": {"sun": Color(0.62, 0.40, 0.42), "power": 0.50, "high": 14.0, "air": Color(0.30, 0.27, 0.40), "fill": 0.42, "fog": Color(0.16, 0.08, 0.10), "haze": 0.0085, "set": 0.6, "tone": Color(0.24, 0.17, 0.22), "night": 0.35},
	"palace": {"sun": Color(1.0, 0.88, 0.72), "power": 0.70, "high": 32.0, "air": Color(0.56, 0.52, 0.52), "fill": 0.42, "fog": Color(0.30, 0.20, 0.14), "haze": 0.0, "set": 0.3, "tone": Color.WHITE, "night": 0.0},
	"tent": {"sun": Color(0.52, 0.64, 1.0), "power": 0.95, "high": 21.0, "air": Color(0.46, 0.43, 0.56), "fill": 0.95, "fog": Color(0.05, 0.06, 0.12), "haze": 0.0060, "set": 0.0, "tone": Color(0.5, 0.5, 0.6), "night": 1.0},
	"cosmos": {"sun": Color(1.0, 0.80, 0.52), "power": 0.45, "high": 24.0, "air": Color(0.44, 0.34, 0.62), "fill": 0.50, "fog": Color(0.10, 0.05, 0.12), "haze": 0.0, "set": 0.0, "tone": Color(0.4, 0.3, 0.5), "night": 1.0},
}


## Light the field for an hour of the day, or for the way from one to another.
static func light(field: Node, a: String, b := "", t := 0.0) -> void:
	var x: Dictionary = LIGHTS[a]
	var y: Dictionary = LIGHTS[b] if not b.is_empty() else x
	var sun: DirectionalLight3D = field.sun_light
	sun.light_color = (x["sun"] as Color).lerp(y["sun"], t)
	sun.light_energy = lerpf(x["power"], y["power"], t)
	sun.rotation_degrees.x = -lerpf(x["high"], y["high"], t)
	field._base_sun_color = sun.light_color
	field._base_sun_energy = sun.light_energy
	var env: Environment = field.world_env.environment
	env.ambient_light_color = (x["air"] as Color).lerp(y["air"], t)
	env.ambient_light_energy = lerpf(x["fill"], y["fill"], t)
	field._base_ambient_energy = env.ambient_light_energy
	env.fog_light_color = (x["fog"] as Color).lerp(y["fog"], t)
	env.fog_density = lerpf(x["haze"], y["haze"], t)
	field._aim_sky()
	if field.sky_material is ShaderMaterial:
		var sky := field.sky_material as ShaderMaterial
		sky.set_shader_parameter("sunset", lerpf(x["set"], y["set"], t))
		sky.set_shader_parameter("night", lerpf(x["night"], y["night"], t))
		sky.set_shader_parameter("tone", (x["tone"] as Color).lerp(y["tone"], t))
		sky.set_shader_parameter("sun_color", Color(1.0, 0.90, 0.62).lerp(Color(1.0, 0.72, 0.36), lerpf(x["set"], y["set"], t)))


## The meshes of an army's men by name: guard, archer, swordsman, and the same with _near for those close to the camera.
static func men(model: String) -> Dictionary:
	var scene := (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
	var out := {}
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out[String(m.name)] = m.mesh
	scene.free()
	return out


## What a soldier can do: row and length in the table of tools/world/make_soldiers.py, which prints this.
enum {STAND, CHEER, RUN, BOUT_A, BOUT_B, WIN, DIE, LIE, SHOOT}
const MOVES: Array[Vector2] = [Vector2(0, 84), Vector2(84, 84), Vector2(168, 16), Vector2(184, 180), Vector2(364, 180), Vector2(544, 240), Vector2(784, 240), Vector2(1024, 3), Vector2(1027, 103)]


## The paint of one army; its men take their moves from the table.
static func colours() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/army.gdshader")
	m.set_shader_parameter("moves", load("res://assets/models/soldier_moves.res"))
	m.set_shader_parameter("table", PackedVector2Array(MOVES))
	return m


## `spots` full of men of one kind: one draw call. A spot is a transform, or [transform, move, moment, metres to run].
static func block(mesh: Mesh, spots: Array, paint: Material, rng: RandomNumberGenerator, move := -1) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # without one of its own a soldier is multiplied by black
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var s: Array = spots[i] if spots[i] is Array else [spots[i], move, rng.randf(), 0.0]
		mm.set_instance_transform(i, s[0])
		mm.set_instance_custom_data(i, Color(s[2], rng.randf(), s[1], s[3]))
		mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = paint
	mi.extra_cull_margin = 8.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The ranks of one side, facing the middle: guards in front, then companies of swordsmen and guards, the archers behind.
static func army(model: String, side: Vector3, count: int, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = model
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spots := {}
	var i := 0
	var row := 0
	while i < count and row < 14:
		var r := 39.0 + row * 2.1
		var files := int(r * 1.16 / 1.55)
		for k in files:
			if i >= count:
				break
			if k % 9 == 8:  # lanes between the companies
				continue
			var a := (float(k) / (files - 1) - 0.5) * 1.16
			var p := side.rotated(Vector3.UP, a) * (r + rng.randf_range(-0.22, 0.22)) + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
			var b := Basis.looking_at(-p.normalized().rotated(Vector3.UP, rng.randf_range(-0.12, 0.12)), Vector3.UP).scaled(Vector3.ONE * rng.randf_range(0.94, 1.06))
			var kind := "archer" if row >= 4 else "swordsman" if (k / 9 + row) % 2 == 1 else "guard"
			if row == 0:
				kind += "_near"
			if not spots.has(kind):
				spots[kind] = []
			spots[kind].append(Transform3D(b, p))
			i += 1
		row += 1
	var paint := colours()
	var meshes := men(model)
	WarGear.ranks(root, side, 39.0 + row * 2.1 + 2.6, clampi(count / 40, 3, 5), meshes, paint, rng)
	root.set_meta("paint", paint)
	var ranks := Node3D.new()
	ranks.name = "Men"
	root.add_child(ranks)
	for kind: String in spots:
		ranks.add_child(block(meshes[kind], spots[kind], paint, rng, STAND))
	return root


## Both armies with their standards.
static func armies(field: Node3D, count: int) -> Array:
	var out := []
	for s in [["soldier_pandava", BLUE, "banner_blue", 3], ["soldier_kaurava", -BLUE, "banner_red", 7]]:
		var a := army(s[0], s[1], count, s[3])
		field.add_child(a)
		out.append(a)
		for k in 4:
			var flag := (load("res://assets/models/%s.glb" % s[2]) as PackedScene).instantiate() as Node3D
			field.add_child(flag)
			flag.position = (s[1] as Vector3).rotated(Vector3.UP, (k - 1.5) * 0.30) * (43.0 + (k % 2) * 5.0)
			flag.rotation.y = atan2(-flag.position.x, -flag.position.z) + 0.5
			flag.scale = Vector3.ONE * 1.15
			Battlefield.dress(flag)
	return out


## The battle itself, all round the middle: men of both sides sword to sword, others running in, archers shooting
## over them, and those who have fallen. `inner` and `outer` are its edges, `keep` are [place, radius] to leave free.
static func melee(field: Node3D, bouts: int, inner: float, outer: float, keep: Array = [], detail := 24.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Melee"
	field.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var meshes := [men("soldier_pandava"), men("soldier_kaurava")]
	var paint := colours()
	root.set_meta("paint", paint)
	var spots := {}
	var put := func(army: int, kind: String, p: Vector3, yaw: float, move: int, when: float, run := 0.0) -> void:
		if kind != "archer" and p.length() < detail:
			kind += "_near"
		var part := int(floor((atan2(p.x, p.z) + PI) / TAU * 5.999))  # what is behind the camera is not drawn
		var key := [army, kind, part]
		if not spots.has(key):
			spots[key] = []
		spots[key].append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.95, 1.05)), p), move, when, run])
	var taken: Array[Vector3] = []
	var tries := 0
	while taken.size() < bouts and tries < bouts * 30:
		tries += 1
		var a := rng.randf() * TAU
		var p := Vector3(sin(a), 0, cos(a)) * sqrt(lerpf(inner * inner, outer * outer, rng.randf()))
		var free := true
		for k: Array in keep:
			free = free and p.distance_to(k[0]) > float(k[1])
		for q in taken:
			free = free and p.distance_to(q) > 2.9
		if not free:
			continue
		taken.append(p)
		# Each comes from his own side.
		var from := BLUE.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var yaw := atan2(from.x, from.z)
		var when := rng.randf()
		var kinds := ["swordsman" if rng.randf() < 0.6 else "guard", "swordsman" if rng.randf() < 0.6 else "guard"]
		var fate := rng.randf()
		if fate < 0.66:
			var turned := rng.randf() < 0.5
			put.call(0, kinds[0], p + from * 0.80, yaw, BOUT_A if turned else BOUT_B, when)
			put.call(1, kinds[1], p - from * 0.80, yaw + PI, BOUT_B if turned else BOUT_A, when)
		else:
			var lost := int(fate < 0.83)
			put.call(lost, kinds[0], p + from * (0.85 if lost == 0 else -0.85), yaw + PI * lost, DIE, when)
			put.call(1 - lost, kinds[1], p - from * (0.85 if lost == 0 else -0.85), yaw + PI * (1 - lost), WIN, when)
		if rng.randf() < 0.30:
			put.call(rng.randi() % 2, "guard", p + from.rotated(Vector3.UP, 1.5) * 1.6, rng.randf() * TAU, LIE, 0.0)
	for army in 2:
		var side := BLUE * (1.0 - 2.0 * army)
		for k in bouts / 6:  # still coming
			var p := side.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * (outer + 3.0)
			put.call(army, "swordsman" if k % 2 else "guard", p, atan2(p.x, p.z) + rng.randf_range(-0.2, 0.2), RUN, rng.randf(), (outer - inner) * rng.randf_range(0.6, 0.95))
		for k in bouts / 2:
			var p := side.rotated(Vector3.UP, (float(k) / (bouts / 2) - 0.5) * 1.5) * (outer + 3.5 + 1.7 * (k % 2) + rng.randf())
			put.call(army, "archer", p, atan2(p.x, p.z), SHOOT, rng.randf())
	for key: Array in spots:
		root.add_child(block(meshes[key[0]][key[1]], spots[key], paint, rng))
	for k in 5:  # what thousands of feet stir up
		var a := TAU * (k + 0.5) / 5.0
		root.add_child(_dust(Vector3(sin(a), 0, cos(a)) * (inner * 0.35 + outer * 0.65)))
	return root


## One sound of the battle round about; returns after how many seconds the next one comes.
static func din(audio: Node) -> float:
	if audio:
		var s: Array = [["hit_shield", 0.75, -20.0], ["hit_shield", 1.1, -23.0], ["mace_swing", 1.3, -22.0], ["arrow_whoosh", 0.9, -20.0], ["hit_impact", 0.8, -24.0]].pick_random()
		audio.play_sfx(s[0], s[1] * randf_range(0.9, 1.1), s[2] - randf() * 5.0)
	return randf_range(0.18, 0.75)


## Men make room for these two, wherever they are.
static func give_way(paint: ShaderMaterial, who: Array) -> void:
	var c := PackedVector4Array()
	for n: Node3D in who:
		if is_instance_valid(n):
			var wagon: WarChariot = n.get("mount")
			var p: Vector3 = wagon.centre() if wagon else n.global_position
			c.append(Vector4(p.x, p.z, 4.6 if wagon else 2.6, 0.0))
	c.resize(2)
	paint.set_shader_parameter("clear", c)


## Those who will not get up again, and nobody else.
static func fallen(field: Node3D, count: int, keep: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "Fallen"
	field.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for model: String in ["soldier_pandava", "soldier_kaurava"]:
		var meshes := men(model)
		var paint := colours()
		var spots := {"guard": [], "swordsman": [], "archer": []}
		for i in count:
			var a := rng.randf() * TAU
			var p := Vector3(sin(a), 0, cos(a)) * sqrt(rng.randf_range(13.0 * 13.0, 40.0 * 40.0))
			if keep.all(func(k: Array) -> bool: return p.distance_to(k[0]) > float(k[1])):
				spots[spots.keys()[rng.randi() % 3]].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), LIE, 0.0, 0.0])
		for kind: String in spots:
			root.add_child(block(meshes[kind], spots[kind], paint, rng))
	return root


static func _dust(at: Vector3) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.position = at + Vector3(0, 0.5, 0)
	d.amount = 12
	d.lifetime = 6.0
	d.preprocess = 6.0
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.emission_box_extents = Vector3(10, 0.4, 10)
	d.direction = Vector3(0.6, 0.5, 0.2)
	d.gravity = Vector3.ZERO
	d.initial_velocity_min = 0.2
	d.initial_velocity_max = 0.8
	d.scale_amount_min = 3.0
	d.scale_amount_max = 6.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.70, 0.56, 0.41, 0.0))
	fade.add_point(0.35, Color(0.70, 0.56, 0.41, 0.17))
	fade.set_color(fade.get_point_count() - 1, Color(0.70, 0.56, 0.41, 0.0))
	d.color_ramp = fade
	d.mesh = WarChariot.puff()
	return d


static func cheer(troops: Array, secs := 3.0) -> void:
	for a: Node3D in troops:
		var m := a.get_meta("paint") as ShaderMaterial
		var tw := a.create_tween()
		tw.tween_method(func(t: float) -> void: m.set_shader_parameter("cheer", smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.7, 1.0, t))), 0.0, 1.0, secs)


## Arrows by the hundred, over the field from one army to the other.
static func volley(field: Node3D, from_side: Vector3, count := 220, fire := false) -> void:
	var q := BoxMesh.new()
	q.size = Vector3(0.035, 0.035, 1.05)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-70, -5, -70), Vector3(140, 60, 140))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/volley.gdshader")
	m.set_shader_parameter("from", from_side * 41.0 + Vector3(0, 1.6, 0))
	m.set_shader_parameter("to", from_side * -36.0)
	m.set_shader_parameter("across", ALONG)
	m.set_shader_parameter("width", 34.0)
	if fire:
		m.set_shader_parameter("tint", Color(1.0, 0.55, 0.18))
	mi.material_override = m
	field.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void: m.set_shader_parameter("age", t), 0.0, 4.8, 4.8)
	tw.tween_callback(mi.queue_free)
	field.get_node("/root/AudioManager").play_sfx("astra_bhargavastra" if fire else "bow_release", 0.8, -3.0)


## Krishna's discus: a wheel of fire with a bright edge, turning above the hand.
static func discus() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, 0.24, 0)  # just above the raised finger
	var wheel := Node3D.new()
	n.add_child(wheel)
	var blade := WarGear.lit("sudarshana", Color(1.0, 0.56, 0.16), 0.55)
	blade.rotation.x = PI * 0.5
	blade.scale = Vector3.ONE * 0.95
	wheel.add_child(blade)
	wheel.create_tween().set_loops().tween_property(wheel, "rotation:y", TAU, 0.7).from(0.0)
	AstraFX._disc(n, AstraFX.GLOW, Vector3.ZERO, 0.62, Color(1.0, 0.85, 0.5), Color(1.0, 0.42, 0.1), true, {"fade": 0.8})
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.32)
	l.omni_range = 4.0
	l.light_energy = 0.7
	n.add_child(l)
	return n
