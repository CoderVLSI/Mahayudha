class_name Battlefield
extends RefCounted
## Surfaces, terrain and plants of Kurukshetra, shared by the archery and mace duels.

const TEX := "res://assets/textures/world/"

static var _surfaces: Dictionary = {}


## A world-space tiling material, so models without UVs still get real stone, cloth or bark.
static func surface(tex: String, metres: float, tint := Color.WHITE, vertex_tint := false) -> StandardMaterial3D:
	var key := "%s %s %s %s" % [tex, metres, tint, vertex_tint]
	if _surfaces.has(key):
		return _surfaces[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + tex + ".jpg")
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = vertex_tint
	var n := TEX + tex + ("_n.png" if ResourceLoader.exists(TEX + tex + "_n.png") else "_n.jpg")
	m.normal_enabled = true
	m.normal_texture = load(n)
	m.roughness = 0.94
	m.metallic_specular = 0.25
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / metres
	_surfaces[key] = m
	return m


static func ground_material(clearing: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/battle_ground.gdshader")
	for t in ["dirt", "grass"]:
		m.set_shader_parameter(t, load(TEX + t + ".jpg"))
		m.set_shader_parameter(t + "_n", load(TEX + t + "_n.jpg"))
	m.set_shader_parameter("clearing", clearing)
	return m


## Foothills rising into mountains all the way round, with a valley left open for the palace (-Z).
static func mountains() -> MeshInstance3D:
	var n := FastNoiseLite.new()
	n.seed = 18
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 5
	n.frequency = 0.0105
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 220
	const RINGS := 30
	for r in RINGS + 1:
		var radius := lerpf(60.0, 215.0, pow(float(r) / RINGS, 1.15))
		for s in SEG:
			var a := TAU * s / SEG
			var p := Vector3(cos(a), 0, sin(a)) * radius
			var valley := 1.0 - smoothstep(0.34, 0.62, absf(wrapf(a + PI * 0.5, -PI, PI)))
			var rise := smoothstep(lerpf(66.0, 118.0, valley), lerpf(150.0, 190.0, valley), radius)
			var ridge := clampf(n.get_noise_2d(p.x, p.z) * 0.5 + 0.5, 0.0, 1.0)
			p.y = -0.6 + rise * (5.0 + 56.0 * pow(ridge, 1.7)) + smoothstep(62.0, 80.0, radius) * 1.2
			# Dusty scrub at the foot, bare pale rock above.
			var high := smoothstep(4.0, 26.0, p.y)
			st.set_color(Color(0.66, 0.58, 0.40).lerp(Color(0.92, 0.86, 0.80), high))
			st.add_vertex(p)
	for r in RINGS:
		for s in SEG:
			var a := r * SEG + s
			var b := r * SEG + (s + 1) % SEG
			for i in [a, a + SEG, b, b, a + SEG, b + SEG]:
				st.add_index(i)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Mountains"
	mi.mesh = st.commit()
	mi.material_override = surface("rock", 17.0, Color.WHITE, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Dry grass clumps: one draw call. Nothing grows inside `clearing`.
static func grass(count: int, clearing: float, reach: float) -> MultiMeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var d := Vector3(cos(PI * k / 3.0), 0, sin(PI * k / 3.0)) * 0.5
		var c := [-d, d, d + Vector3.UP, -d + Vector3.UP]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(c[i])
	var mesh := st.commit()
	mesh.surface_set_material(0, _card("grass_card", Color(0.80, 0.76, 0.58), 0.08))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var patches := FastNoiseLite.new()
	patches.frequency = 0.045
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in count:
		var p := Vector3.ZERO
		for t in 12:  # gather in patches
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf_range(clearing * clearing, reach * reach))
			p = Vector3(cos(a) * r, -0.03, sin(a) * r)
			if patches.get_noise_2d(p.x, p.z) > rng.randf_range(-0.1, 0.3):
				break
		var h := rng.randf_range(0.35, 0.95)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * 1.3, h, h * 1.3)), p))
		var v := rng.randf_range(0.55, 1.0)
		mm.set_instance_color(i, Color(v, v * rng.randf_range(0.88, 1.0), v * 0.85))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Grass"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _card(tex: String, tint: Color, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("card", load(TEX + tex + ".png"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sway", sway)
	return m


## Arrows left standing in the earth: a handful of draw calls however many there are.
static func planted_arrows(hero: String, count: int, inner: float, outer: float, seed_value: int) -> Node3D:
	var root := Node3D.new()
	var model := (load("res://assets/models/arrow_%s.glb" % hero) as PackedScene).instantiate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var spots: Array[Transform3D] = []
	for i in count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(inner, outer)
		var b := Basis.from_euler(Vector3(rng.randf_range(-1.35, -0.75), rng.randf() * TAU, 0.0)).scaled(Vector3.ONE * 1.25)
		spots.append(Transform3D(b, Vector3(cos(a) * r, 0.24, sin(a) * r)))
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = (n as MeshInstance3D).mesh
		mm.instance_count = count
		for i in count:
			mm.set_instance_transform(i, spots[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		root.add_child(mi)
	model.free()
	return root


## Give a plain prop real materials, judged by the names of the ones it came with.
static func dress(prop: Node3D) -> void:
	for n in prop.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var old := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if old == null:
				continue
			var name := old.resource_name
			var c := old.albedo_color
			if name.begins_with("palace_stone"):
				mi.set_surface_override_material(i, surface("stone", 5.0, Color(0.80, 0.68, 0.56) if name == "palace_stone" else Color(0.55, 0.45, 0.37)))
			elif "bark" in name:
				mi.set_surface_override_material(i, surface("bark", 1.6, Color(1.5, 1.35, 1.15)))
			elif "leaf" in name:
				mi.set_surface_override_material(i, surface("grass", 2.0, Color(0.34, 0.42, 0.22)))
				_leaves(mi, i)
			elif "wood" in name:
				mi.set_surface_override_material(i, surface("bark", 0.9, Color(1.7, 1.35, 1.0)))
			elif name.ends_with("_main") or "stripe" in name or "flag" in name or "cloth" in name:
				mi.set_surface_override_material(i, surface("canvas", 1.4, c.lightened(0.12)))


## Hang leaf cards over a smooth crown so its outline breaks up.
static func _leaves(crown: MeshInstance3D, surf: int) -> void:
	var arr := crown.mesh.surface_get_arrays(surf)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if ix.is_empty():
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1.7, 1.7)
	quad.material = _card("leaf_card", Color(0.85, 0.92, 0.70), 0.03)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = mini(420, ix.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = surf + 5
	for i in mm.instance_count:
		var t := rng.randi() % (ix.size() / 3) * 3
		var a := v[ix[t]]
		var b := v[ix[t + 1]]
		var c := v[ix[t + 2]]
		var u := rng.randf()
		var w := rng.randf() * (1.0 - u)
		var p := a + (b - a) * u + (c - a) * w
		var basis := Basis.from_euler(Vector3(rng.randf_range(-1.0, 1.0), rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.35))
		mm.set_instance_transform(i, Transform3D(basis, p))
		var l := rng.randf_range(0.5, 1.0)
		mm.set_instance_color(i, Color(l, l, l * 0.9))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	crown.add_child(mi)
