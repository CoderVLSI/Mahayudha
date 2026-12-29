class_name Vishvarupa
extends Node3D
## Chapter 11 of the Gita: the form of the universe, seen by Arjuna alone. It stands in a sky of its own,
## high above the battlefield. Arjuna is at the middle, on a rock in the mist, looking along -Z at a body
## as tall as a mountain: fourteen faces, sixty-six arms, the sun and the moon beside it, and the warriors
## of both armies streaming into its mouths. Built by tools/characters/vishvarupa.py and tools/world/make_cosmos.py.

const AT := Vector3(0, 900, 0)
const FEET := Vector3(0, -13.0, -88.0)  # hidden by the mist
const TALL := 32.0  # times a man
const FACES := Vector3(0, 41.5, -84.0)  # the face in the middle

var _form: ShaderMaterial
var _halo: ShaderMaterial
var _river: ShaderMaterial
var _lamp: OmniLight3D


func _init() -> void:
	name = "Vishvarupa"
	position = AT
	var pieces := (load("res://assets/models/vishvarupa.glb") as PackedScene).instantiate()
	_sky()
	_halo = _quad("res://shaders/vision_halo.gdshader", Vector2.ONE * 176.0, Vector3(0, 38, -104))
	_halo.set_shader_parameter("rings", load("res://assets/textures/world/halo.jpg"))
	_form = _shader("res://shaders/vishvarupa.gdshader")
	var body := Node3D.new()
	add_child(body)
	body.position = FEET
	body.rotation.y = PI
	body.scale = Vector3.ONE * TALL
	for n: String in ["arms", "form"]:
		body.add_child(_mesh((pieces.find_child(n) as MeshInstance3D).mesh, _form))
	_lights()
	_mist()
	_rock()
	_rivers([(pieces.find_child("soldier_kaurava") as MeshInstance3D).mesh, (pieces.find_child("soldier_pandava") as MeshInstance3D).mesh])
	_sparks()
	pieces.free()
	for k in ["unfold", "blaze"]:
		_form.set_shader_parameter(k, 0.0 if k == "unfold" else 2.5)


## It comes: a white light, then the body, then arm after arm and face after face.
func appear() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: _form.set_shader_parameter("blaze", v), 2.5, 0.0, 3.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(v: float) -> void: _form.set_shader_parameter("unfold", v), 0.0, 1.0, 6.5).set_delay(0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float) -> void: _halo.set_shader_parameter("power", v), 0.0, 1.0, 5.0).set_delay(0.6)
	tw.tween_property(_lamp, "light_energy", 5.5, 3.0).from(0.0)


## The rivers of men begin to run, and the light grows terrible.
func devour() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: _river.set_shader_parameter("flow", v), 0.0, 1.0, 1.6)
	tw.tween_method(func(v: float) -> void: _halo.set_shader_parameter("power", v), 1.0, 1.22, 4.0)


func _shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


func _mesh(mesh: Mesh, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.extra_cull_margin = 16384.0  # the shaders move everything about
	return i


func _quad(path: String, size: Vector2, at: Vector3) -> ShaderMaterial:
	var q := QuadMesh.new()
	q.size = size
	var m := _shader(path)
	var i := _mesh(q, m)
	add_child(i)
	i.position = at
	return m


func _sky() -> void:
	var s := SphereMesh.new()
	s.radius = 330.0
	s.height = 660.0
	s.radial_segments = 32
	s.rings = 16
	var m := _shader("res://shaders/vision_sky.gdshader")
	m.set_shader_parameter("sky", load("res://assets/textures/world/cosmos.jpg"))
	m.render_priority = -10
	add_child(_mesh(s, m))


## The sun and the moon, which are its eyes, and other worlds.
func _lights() -> void:
	AstraFX._disc(self, AstraFX.GLOW, Vector3(-74, 74, -120), 21.0, Color(1.0, 0.92, 0.66), Color(1.0, 0.42, 0.08), true, {"fade": 1.3})
	AstraFX._disc(self, AstraFX.GLOW, Vector3(-74, 74, -119), 9.0, Color(1.0, 0.98, 0.85), Color(1.0, 0.80, 0.36), true, {"fade": 1.6})
	for w in [[Vector3(76, 73, -122), 8.0, Color(0.93, 0.94, 1.0), 0.05], [Vector3(-104, 22, -150), 11.0, Color(0.86, 0.44, 0.24), 0.02], [Vector3(112, 18, -160), 15.0, Color(0.36, 0.52, 0.86), -0.03], [Vector3(52, 104, -170), 5.0, Color(0.82, 0.70, 0.46), 0.04]]:
		var s := SphereMesh.new()
		s.radius = w[1]
		s.height = w[1] * 2.0
		s.radial_segments = 40
		s.rings = 20
		var m := StandardMaterial3D.new()
		m.albedo_color = w[2]
		m.albedo_texture = load("res://assets/textures/world/rock.jpg")
		m.uv1_scale = Vector3(2, 1, 1)
		m.roughness = 1.0
		m.disable_fog = true
		m.rim_enabled = true
		m.rim = 0.7
		m.emission_enabled = true
		m.emission = w[2]
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.30 if w[1] == 8.0 else 0.08
		var i := _mesh(s, m)
		i.position = w[0]
		add_child(i)
		i.create_tween().set_loops().tween_property(i, "rotation:y", TAU, TAU / absf(w[3])).from(0.0)
	AstraFX._disc(self, AstraFX.GLOW, Vector3(76, 73, -124), 17.0, Color(0.8, 0.88, 1.0), Color(0.25, 0.35, 0.8), true, {"fade": 0.7})
	_lamp = OmniLight3D.new()  # what falls on Arjuna
	_lamp.light_color = Color(1.0, 0.86, 0.66)
	_lamp.position = Vector3(-0.5, 1.45, -2.9)
	_lamp.omni_range = 14.0
	_lamp.omni_attenuation = 0.7
	add_child(_lamp)


func _mist() -> void:
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	var f := FastNoiseLite.new()
	f.frequency = 0.011
	f.fractal_octaves = 5
	noise.noise = f
	for l in [[-9.5, 1.0], [-6.2, -0.7], [-3.4, 1.5]]:
		var q := PlaneMesh.new()
		q.size = Vector2(330, 330)
		var m := _shader("res://shaders/vision_mist.gdshader")
		m.set_shader_parameter("noise", noise)
		m.set_shader_parameter("speed", l[1])
		var i := _mesh(q, m)
		i.position.y = l[0]
		add_child(i)


## The last piece of the earth, under Arjuna.
func _rock() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rings := [[0.0, 0.0], [1.1, 0.0], [2.1, -0.03], [2.9, -0.32], [3.3, -1.3], [2.7, -2.7], [2.2, -4.4], [1.2, -7.5]]
	var sides := 22
	var grid := []
	for r: Array in rings:
		var row := []
		for k in sides:
			var a := TAU * k / sides
			var w := (0.80 + 0.30 * rng.randf()) if r[0] > 2.5 else (0.93 + 0.1 * rng.randf())
			row.append(Vector3(cos(a) * r[0] * w, r[1] + (rng.randf_range(-0.22, 0.12) if r[0] > 2.5 else 0.0), sin(a) * r[0] * w))
		grid.append(row)
	for i in rings.size() - 1:
		for k in sides:
			var q := (k + 1) % sides
			for v: Vector3 in [grid[i][k], grid[i][q], grid[i + 1][k], grid[i][q], grid[i + 1][q], grid[i + 1][k]]:
				st.set_uv(Vector2(v.x, v.z + v.y) * 0.4)
				st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/world/rock.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/world/rock_n.jpg")
	m.albedo_color = Color(0.62, 0.52, 0.52)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	add_child(_mesh(st.commit(), m))


func _rivers(meshes: Array) -> void:
	_river = _shader("res://shaders/vision_river.gdshader")
	_river.set_shader_parameter("mouth", FACES + Vector3(0, -2.5, 3.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 28
	for mesh: Mesh in meshes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = 190
		for i in mm.instance_count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = _river
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(-120, -40, -140), Vector3(240, 160, 220))
		add_child(n)


func _sparks() -> void:
	var p := CPUParticles3D.new()
	p.amount = 150
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(46, 6, 44)
	p.position = Vector3(0, -4, -42)
	p.direction = Vector3(0, 1, -0.35)
	p.spread = 14.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.scale_amount_min = 0.10
	p.scale_amount_max = 0.38
	var q := QuadMesh.new()
	q.material = VFXSpawner._make_spark_material(Color(1.0, 0.72, 0.32))
	p.mesh = q
	add_child(p)
