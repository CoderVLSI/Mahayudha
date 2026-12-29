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
	"night": {"sun": Color(0.52, 0.64, 1.0), "power": 0.65, "high": 36.0, "air": Color(0.26, 0.32, 0.54), "fill": 0.55, "fog": Color(0.05, 0.06, 0.12), "haze": 0.0075, "set": 0.0, "tone": Color(0.5, 0.5, 0.6), "night": 1.0},
	"palace": {"sun": Color(1.0, 0.88, 0.72), "power": 0.70, "high": 32.0, "air": Color(0.56, 0.52, 0.52), "fill": 0.42, "fog": Color(0.30, 0.20, 0.14), "haze": 0.0, "set": 0.3, "tone": Color.WHITE, "night": 0.0},
	"vision": {"sun": Color(1.0, 0.72, 0.36), "power": 0.9, "high": 20.0, "air": Color(0.42, 0.34, 0.56), "fill": 0.42, "fog": Color(0.10, 0.05, 0.12), "haze": 0.004, "set": 0.0, "tone": Color(0.4, 0.3, 0.5), "night": 1.0},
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


## Ranks of spearmen on one side of the field, facing the middle: one draw call.
static func army(model: String, side: Vector3, count: int, seed_value: int) -> MultiMeshInstance3D:
	var scene := (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
	var mesh: Mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # without one of its own a soldier is multiplied by black
	mm.mesh = mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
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
			mm.set_instance_transform(i, Transform3D(b, p))
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
			mm.set_instance_color(i, Color.WHITE)
			i += 1
		row += 1
	mm.visible_instance_count = i
	var mi := MultiMeshInstance3D.new()
	mi.name = model
	mi.multimesh = mm
	mi.material_override = ShaderMaterial.new()
	mi.material_override.shader = load("res://shaders/army.gdshader")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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


static func cheer(troops: Array, secs := 3.0) -> void:
	for a: MultiMeshInstance3D in troops:
		var m := a.material_override as ShaderMaterial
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


## The form of the universe, as light: rings within rings, and everything on the field drawn into it.
## The Vishvarupa: Krishna as tall as a hill, inside the light.
static func universal_form(into: Node3D, feet: Vector3, before: Vector3) -> void:
	var k := HeroRig.new()
	into.add_child(k)
	if not k.setup("krishna"):
		return
	k.pose.active = false  # the cloth is reckoned in metres of a man
	k.scale = Vector3.ONE * 9.0
	k.global_position = feet
	var to := before - feet
	k.global_rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	k.tree.set("parameters/bless/blend_amount", 1.0)
	for m: String in HeroMaterials.FLASHING:
		var mat: StandardMaterial3D = k.materials[m]
		mat.emission = Color(1.0, 0.62, 0.24)
		mat.disable_fog = true
		mat.rim_enabled = true
		mat.rim = 1.0
		var tw := k.create_tween()
		tw.tween_property(mat, "emission_energy_multiplier", 0.16, 1.6).from(2.0)


## Krishna's discus: a wheel of fire with a bright edge, turning above the hand.
static func discus() -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, 0.24, 0)  # just above the raised finger
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.74, 0.28)
	gold.metallic = 0.9
	gold.roughness = 0.22
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.56, 0.16)
	gold.emission_energy_multiplier = 1.1
	var wheel := Node3D.new()
	n.add_child(wheel)
	for r: float in [0.20, 0.055]:
		var t := TorusMesh.new()
		t.inner_radius = r - 0.022
		t.outer_radius = r + 0.012
		t.rings = 40
		t.ring_segments = 8
		t.material = gold
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.scale.y = 0.45
		wheel.add_child(mi)
	for i in 24:
		var p := PrismMesh.new()  # twelve spokes, twelve teeth
		p.size = Vector3(0.020, 0.15, 0.008) if i < 12 else Vector3(0.05, 0.055, 0.006)
		p.material = gold
		var mi := MeshInstance3D.new()
		mi.mesh = p
		var a := TAU * i / 12.0
		mi.position = Vector3(cos(a), 0, sin(a)) * (0.125 if i < 12 else 0.232)
		mi.basis = Basis(Vector3(-sin(a), 0, cos(a)), Vector3(cos(a), 0, sin(a)), Vector3(0, -1, 0))
		wheel.add_child(mi)
	wheel.create_tween().set_loops().tween_property(wheel, "rotation:y", TAU, 0.7).from(0.0)
	AstraFX._disc(n, AstraFX.GLOW, Vector3.ZERO, 0.62, Color(1.0, 0.85, 0.5), Color(1.0, 0.42, 0.1), true, {"fade": 0.8})
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.32)
	l.omni_range = 4.0
	l.light_energy = 0.7
	n.add_child(l)
	return n


static func vision(field: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	field.add_child(n)
	n.global_position = at
	var gold := Color(1.0, 0.93, 0.70)
	var ember := Color(1.0, 0.46, 0.12)
	for d in [[AstraFX.GLOW, 15.0, 0.0, 1.2], [AstraFX.FLARE, 10.0, 0.05, 1.0], [AstraFX.MANDALA, 6.4, 0.10, 1.4], [AstraFX.MANDALA, 10.5, -0.05, 1.0], [AstraFX.SPIRAL, 13.5, -0.12, 0.7]]:
		var i := AstraFX._disc(n, d[0], Vector3.ZERO, d[1], gold, ember, true, {"fade": 0.0})
		var m := i.material_override as ShaderMaterial
		i.create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 0.0, d[3], 2.4)
	# Rivers of sparks running into the light, as the warriors run into its mouths.
	var p := CPUParticles3D.new()
	p.amount = 160
	p.lifetime = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 24.0
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -9.0
	p.radial_accel_max = -4.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.42
	var q := QuadMesh.new()
	q.material = VFXSpawner._make_spark_material(Color(1.0, 0.72, 0.32))
	p.mesh = q
	n.add_child(p)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.42)
	l.omni_range = 60.0
	l.position = ALONG * 7.0 + Vector3(0, 6, 0)  # behind whoever stands in the light
	l.light_energy = 0.0
	n.add_child(l)
	l.create_tween().tween_property(l, "light_energy", 7.0, 2.4)
	return n
