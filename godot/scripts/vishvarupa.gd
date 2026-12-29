class_name Vishvarupa
extends Node3D
## Chapter 11 of the Gita: the form of the universe, seen by Arjuna alone. It stands in a sky of its own,
## high above the battlefield. Arjuna is at the middle, on a rock in the mist, looking along -Z at a body
## as tall as a mountain: fourteen faces, sixty-six arms, the sun and the moon beside it. Then it turns terrible
## (11.24 on): wrath() brings five faces with burning mouths that fill the sky, devour() the warriors of both armies
## who stream into them, heroes() Bhishma, Drona and Karna among them.
## Built by tools/characters/vishvarupa.py, tools/characters/kala.py and tools/world/make_cosmos.py.

const AT := Vector3(0, 900, 0)
const FEET := Vector3(0, -13.0, -88.0)  # hidden by the mist
const TALL := 32.0  # times a man
const MOUTH := Vector3(0, 25.0, -64.0)  # of the terrible face in the middle
const HUGE := 118.0  # metres of that face for one of a man's
## Beside it: where the mouth is, how large, turned by, the colour of the skin.
const OTHERS := [
	[Vector3(-37, 27, -84), 84.0, 0.36, Color(0.30, 0.045, 0.03)], [Vector3(37, 27, -84), 84.0, -0.36, Color(0.16, 0.13, 0.11)],
	[Vector3(-66, 19, -100), 66.0, 0.62, Color(0.30, 0.17, 0.05)], [Vector3(66, 19, -100), 66.0, -0.62, Color(0.13, 0.05, 0.20)],
]

var _form: ShaderMaterial
var _halo: ShaderMaterial
var _river: ShaderMaterial
var watcher: Node3D  # Arjuna: the light falls on him wherever he shrinks back to
var _lamp: OmniLight3D
var _serene: Array[MeshInstance3D] = []
var _heads: Array[MeshInstance3D] = []
var _skins: Array[ShaderMaterial] = []
var _fires: Node3D
var _tongues: Node3D
var _swept: Array[Node3D] = []
var _terror := 0.0
var _clock := 0.0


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
		var m := _mesh((pieces.find_child(n) as MeshInstance3D).mesh, _form)
		body.add_child(m)
		if n == "form":
			_serene.append(m)
	_lights()
	_mist()
	_rock()
	_rivers([(pieces.find_child("soldier_kaurava") as MeshInstance3D).mesh, (pieces.find_child("soldier_pandava") as MeshInstance3D).mesh])
	_sparks()
	_terrible()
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


## The rivers of men begin to run.
func devour() -> void:
	create_tween().tween_method(func(v: float) -> void: _river.set_shader_parameter("flow", v), 0.0, 1.0, 1.6)


## "Your mouths wide open, your great eyes burning": the gentle faces go out in a blaze, and Time looks down.
func wrath() -> void:
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: _form.set_shader_parameter("blaze", v), 0.0, 3.0, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func() -> void:
		for m in _serene:
			m.visible = false
		for m in _heads:
			m.visible = true
		_fires.visible = true).set_delay(0.7)
	tw.tween_method(func(v: float) -> void: _form.set_shader_parameter("blaze", v), 3.0, 0.0, 1.8).set_delay(0.75)
	tw.tween_method(func(v: float) -> void: _show(v), 0.0, 1.0, 1.7).set_delay(0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(v: float) -> void: _rage(v), 0.0, 1.0, 1.9).set_delay(1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "_terror", 1.0, 2.0).set_delay(0.9)
	tw.tween_method(func(v: float) -> void: _halo.set_shader_parameter("power", v), 1.0, 1.28, 3.0).set_delay(0.7)
	tw.tween_method(func(c: Color) -> void: _halo.set_shader_parameter("hot", c), Color(1.0, 0.86, 0.58), Color(1.0, 0.44, 0.16), 2.4).set_delay(0.7)


## The Compatibility renderer leaves lamps out of the first thing it draws with a shader. Alone in the sky that
## would be Arjuna himself, so specks with his materials, hidden within his chest, go before him.
func watch(who: HeroRig) -> void:
	watcher = who
	for k in HeroMaterials.FLASHING:
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.004
		var i := MeshInstance3D.new()
		i.mesh = q
		i.material_override = who.materials[k]
		who.add_child(i)
		i.position = Vector3(0, 1.25, 0)


func _show(v: float) -> void:
	for m in _skins:
		m.set_shader_parameter("show", v)


func _rage(v: float) -> void:
	for m in _skins:
		m.set_shader_parameter("rage", clampf(v, 0.0, 1.0))
	for m in _heads:
		m.set_blend_shape_value(0, v)


## Those whom Arjuna knows by name are swept in (11.26).
func heroes() -> void:
	if not _swept.is_empty():
		return
	for k in 3:
		var who: String = ["bhishmacharya", "dronacharya", "karna"][k]
		var turn := Node3D.new()
		add_child(turn)
		var rig := HeroRig.new()
		turn.add_child(rig)
		rig.setup(who)
		if rig.bow:
			rig.bow.visible = false
		rig.set_state("death")
		rig.position = Vector3(0, -0.9, 0)
		turn.scale = Vector3.ONE * 3.2
		turn.set_meta("late", [0.0, 0.16, 0.30][k])
		turn.set_meta("side", [-1.0, 0.55, -0.15][k])
		turn.set_meta("born", _clock)
		_swept.append(turn)


func _process(delta: float) -> void:
	_clock += delta
	var eye := get_viewport().get_camera_3d()
	if eye:  # from within the mouth one looks past the tongues of fire
		_tongues.visible = to_local(eye.global_position).z > MOUTH.z + 1.0
	if watcher:
		_lamp.global_position = watcher.global_position + Vector3(-0.6, 1.5, -2.7)
	if _terror > 0.0:  # firelight on the one who watches
		var f := 0.72 + 0.28 * sin(_clock * 9.1) * sin(_clock * 5.3) + 0.12 * sin(_clock * 23.0)
		_lamp.light_color = Color(1.0, 0.86, 0.66).lerp(Color(1.0, 0.42, 0.14), _terror)
		_lamp.light_energy = 5.5 + _terror * 5.0 * f
		for i in _heads.size():  # it breathes, and the jaws work
			_heads[i].set_blend_shape_value(0, _heads[i].get_blend_shape_value(0) if _terror < 0.99 else 0.94 + 0.09 * sin(_clock * 1.7 + i * 1.9))
	for t: Node3D in _swept:
		var u: float = (_clock - float(t.get_meta("born"))) / 9.5 - float(t.get_meta("late"))
		t.visible = u > 0.0 and u < 0.99
		if t.visible:
			var s: float = t.get_meta("side")
			var from := Vector3(s * 15.0, 7.0, -12.0)
			var by := Vector3(s * 19.0, 22.0, -40.0)
			var to := MOUTH + Vector3(s * 1.4, -4.0, -4.0)
			t.position = from.lerp(by, u).lerp(by.lerp(to, u), u)
			t.rotation = Vector3(_clock * 0.55 + s * 2.0, _clock * 0.4 + s, _clock * 0.8 * signf(s))


func _terrible() -> void:
	var glb := (load("res://assets/models/kala.glb") as PackedScene).instantiate()
	var noise := NoiseTexture2D.new()
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	var f := FastNoiseLite.new()
	f.frequency = 0.02
	noise.noise = f
	_fires = Node3D.new()
	_fires.visible = false
	add_child(_fires)
	_tongues = Node3D.new()
	_fires.add_child(_tongues)
	for w: Array in [[MOUTH, HUGE, 0.0, Color(0.11, 0.14, 0.28)]] + OTHERS:
		var near: bool = w[1] == HUGE
		var m := _shader("res://shaders/kala.gdshader")
		m.set_shader_parameter("noise", noise)
		m.set_shader_parameter("hue", w[3])
		m.set_shader_parameter("rage", 0.0)
		var i := _mesh((glb.find_child("kala" if near else "kala_far") as MeshInstance3D).mesh, m)
		i.visible = false
		add_child(i)
		i.position = w[0]
		i.rotation.y = PI + float(w[2])
		i.scale = Vector3.ONE * float(w[1])
		_heads.append(i)
		_skins.append(m)
		_burn(w[0], w[1], Basis(Vector3.UP, w[2]), near)
	glb.free()


## Fire out of a mouth, and a mane of it behind the head and about the neck.
func _burn(at: Vector3, big: float, turn: Basis, near: bool) -> void:
	var out := turn.z
	for k in (5 if near else 3):  # tongues that lick outwards
		var a: float = (k - (2.0 if near else 1.0)) * 0.42
		var tongue := AstraFX._flame(_tongues, at + Vector3(0, -0.074 * big, 0) - out * 0.010 * big, Vector2.ONE, Color(1.0, 0.66, 0.22), Color(0.95, 0.20, 0.02), {"smoky": 0.45, "speed": 2.1, "density": 0.35, "gain": 0.75})
		var way := (out * 1.0 + turn.x * a + Vector3.UP * (-0.22 + 0.22 * absf(sin(k * 2.4)))).normalized()
		var side := way.cross(Vector3.UP).normalized()
		tongue.basis = Basis(side * 0.060 * big, way * (0.17 + 0.06 * (k % 3)) * big, side.cross(way) * 0.060 * big)
		var tw := tongue.create_tween().set_loops()
		tw.tween_property(tongue, "scale", tongue.scale * Vector3(1.2, 1.45, 1.2), 0.7 + 0.13 * k).set_trans(Tween.TRANS_SINE)
		tw.tween_property(tongue, "scale", tongue.scale * Vector3(0.8, 0.6, 0.8), 0.9 + 0.17 * k).set_trans(Tween.TRANS_SINE)
	for k in (9 if near else 5):
		var a := lerpf(-1.5, 1.5, k / (8.0 if near else 4.0))
		var up := (Vector3.UP * cos(a) + turn.x * sin(a)).normalized()
		var mane := AstraFX._flame(_fires, at + Vector3(0, 0.06 * big, 0) - out * 0.17 * big + up * 0.06 * big, Vector2.ONE, Color(1.0, 0.62, 0.22), Color(0.85, 0.16, 0.02), {"smoky": 0.6, "speed": 1.1, "density": 0.5, "gain": 0.85})
		mane.basis = Basis(up.cross(out) * 0.24 * big, up * (0.42 + 0.07 * (k % 2)) * big, out * 0.24 * big)
	for k in (4 if near else 2):
		AstraFX._flame(_fires, at + turn.x * ((k - (1.5 if near else 0.5)) * 0.10 * big) + Vector3(0, -0.29 * big, 0) + out * 0.03 * big, Vector2(0.22, 0.21) * big, Color(1.0, 0.70, 0.30), Color(1.0, 0.24, 0.03), {"smoky": 0.5, "speed": 1.2, "density": 0.7, "gain": 0.8})
	if near:
		AstraFX._specks(_fires, Color(1.0, 0.62, 0.22), 70, 0.9, Vector2(12, 34), {"once": false, "life": 2.6, "dir": out + Vector3(0, 0.25, 0), "spread": 32.0, "gravity": Vector3(0, 5, 0), "ball": 4.0, "to": Color(1.0, 0.16, 0.02)}).position = at + Vector3(0, -6, 0)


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
	_river.set_shader_parameter("mouth", MOUTH + Vector3(0, -4.5, -1.0))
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
