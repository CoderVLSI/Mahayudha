class_name VFXSpawner
extends Node3D

## Emitted when a dramatic Astra cast requests a temporary sky darkening/tint.
signal sky_mood_requested(tint: Color, duration: float)

const SHADER_SIGIL := "res://shaders/magic_sigil.gdshader"
const SHADER_VORTEX := "res://shaders/energy_vortex.gdshader"
const SHADER_BEAM := "res://shaders/sky_beam.gdshader"
const SHADER_FLAME := "res://shaders/flame_plume.gdshader"
const SHADER_TRAIL := "res://shaders/arrow_trail.gdshader"

const ASTRA_PALETTES := {
	"default": {
		"primary": Color(0.88, 0.62, 0.16, 1.0),
		"secondary": Color(1.0, 0.86, 0.42, 1.0),
		"sky_tint": Color(0.45, 0.36, 0.28, 1.0),
		"sky_duration": 0.0,
	},
	"agneyastra": {
		"primary": Color(0.95, 0.24, 0.04, 1.0),
		"secondary": Color(1.0, 0.68, 0.16, 1.0),
		"sky_tint": Color(0.58, 0.20, 0.12, 1.0),
		"sky_duration": 2.4,
	},
	"varunastra": {
		"primary": Color(0.04, 0.36, 0.95, 1.0),
		"secondary": Color(0.24, 0.72, 1.0, 1.0),
		"sky_tint": Color(0.14, 0.24, 0.56, 1.0),
		"sky_duration": 2.4,
	},
	"nagastra": {
		"primary": Color(0.03, 0.74, 0.28, 1.0),
		"secondary": Color(0.32, 0.96, 0.48, 1.0),
		"sky_tint": Color(0.12, 0.36, 0.22, 1.0),
		"sky_duration": 2.6,
	},
	"indrastra": {
		"primary": Color(0.42, 0.18, 0.95, 1.0),
		"secondary": Color(0.70, 0.56, 1.0, 1.0),
		"sky_tint": Color(0.22, 0.16, 0.48, 1.0),
		"sky_duration": 2.6,
	},
	"brahmastra": {
		"primary": Color(0.96, 0.48, 0.05, 1.0),
		"secondary": Color(1.0, 0.84, 0.32, 1.0),
		"sky_tint": Color(0.26, 0.18, 0.34, 1.0),
		"sky_duration": 4.2,
	},
	"pashupatastra": {
		"primary": Color(0.82, 0.06, 0.24, 1.0),
		"secondary": Color(0.74, 0.28, 0.90, 1.0),
		"sky_tint": Color(0.38, 0.10, 0.24, 1.0),
		"sky_duration": 3.8,
	},
	"narayanastra": {
		"primary": Color(0.92, 0.62, 0.08, 1.0),
		"secondary": Color(1.0, 0.88, 0.46, 1.0),
		"sky_tint": Color(0.42, 0.28, 0.16, 1.0),
		"sky_duration": 3.4,
	},
	"vajrastra": {
		"primary": Color(0.06, 0.62, 0.95, 1.0),
		"secondary": Color(1.0, 0.82, 0.28, 1.0),
		"sky_tint": Color(0.16, 0.26, 0.48, 1.0),
		"sky_duration": 2.6,
	},
	"vayavyastra": {
		"primary": Color(0.62, 0.9, 0.86, 1.0),
		"secondary": Color(0.93, 1, 0.97, 1.0),
		"sky_tint": Color(0.28, 0.41, 0.39, 1.0),
		"sky_duration": 2.4,
	},
	"garudastra": {
		"primary": Color(1.0, 0.68, 0.16, 1.0),
		"secondary": Color(1, 0.93, 0.62, 1.0),
		"sky_tint": Color(0.45, 0.31, 0.07, 1.0),
		"sky_duration": 2.4,
	},
	"suryastra": {
		"primary": Color(1.0, 0.6, 0.1, 1.0),
		"secondary": Color(1, 0.95, 0.7, 1.0),
		"sky_tint": Color(0.45, 0.27, 0.05, 1.0),
		"sky_duration": 2.4,
	},
	"parvatastra": {
		"primary": Color(0.72, 0.56, 0.38, 1.0),
		"secondary": Color(0.95, 0.84, 0.62, 1.0),
		"sky_tint": Color(0.32, 0.25, 0.17, 1.0),
		"sky_duration": 2.4,
	},
	"sammohanastra": {
		"primary": Color(0.92, 0.45, 0.86, 1.0),
		"secondary": Color(1, 0.8, 0.96, 1.0),
		"sky_tint": Color(0.41, 0.20, 0.39, 1.0),
		"sky_duration": 2.4,
	},
	"bhargavastra": {
		"primary": Color(0.95, 0.3, 0.14, 1.0),
		"secondary": Color(1, 0.74, 0.42, 1.0),
		"sky_tint": Color(0.43, 0.14, 0.06, 1.0),
		"sky_duration": 2.4,
	},
	"vasavishakti": {
		"primary": Color(0.6, 0.8, 1.0, 1.0),
		"secondary": Color(1, 1, 0.92, 1.0),
		"sky_tint": Color(0.27, 0.36, 0.45, 1.0),
		"sky_duration": 3.6,
	},
	"brahmashirsha": {
		"primary": Color(1.0, 0.2, 0.08, 1.0),
		"secondary": Color(1, 0.7, 0.34, 1.0),
		"sky_tint": Color(0.45, 0.09, 0.04, 1.0),
		"sky_duration": 3.6,
	},
}

static var _active_instance: VFXSpawner = null
static var _shader_cache: Dictionary = {}


func _ready() -> void:
	_active_instance = self


func _exit_tree() -> void:
	if _active_instance == self:
		_active_instance = null


## Request a sky tint/darkening mood shift through the active VFXSpawner instance.
static func request_sky_mood(tint: Color, duration: float) -> void:
	if duration <= 0.0:
		return
	if _active_instance != null and is_instance_valid(_active_instance):
		_active_instance.sky_mood_requested.emit(tint, duration)


## Look up primary/secondary/sky colors for an Astra ID.
static func get_astra_palette(astra_id: String) -> Dictionary:
	var key := astra_id.to_lower().strip_edges()
	if ASTRA_PALETTES.has(key):
		return ASTRA_PALETTES[key]
	return ASTRA_PALETTES["default"]


static func _get_shader(path: String) -> Shader:
	if _shader_cache.has(path):
		return _shader_cache[path] as Shader
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is Shader:
		_shader_cache[path] = res
		return res
	return null


static func _make_root(parent: Node, node_name: String, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	if root.is_inside_tree():
		root.global_position = pos
	else:
		root.position = pos
	return root


static func _schedule_cleanup(node: Node, duration: float) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var tw := node.create_tween()
	tw.tween_interval(maxf(duration, 0.1))
	tw.tween_callback(node.queue_free)


static var _dot: GradientTexture2D = null


## Round soft particle; without it every spark and puff is a hard square.
static func _soft_dot() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.width = 48
		_dot.height = 48
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.gradient = Gradient.new()
		_dot.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		_dot.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
	return _dot


static func _make_spark_material(color: Color, additive: bool = true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.15
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_dot()
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return mat


static func _spawn_light_flash(parent: Node3D, color: Color, peak_energy: float, light_range: float, duration: float, offset: Vector3 = Vector3.ZERO) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = clampf(peak_energy, 0.0, 2.4)
	light.omni_range = clampf(light_range, 0.0, 12.0)
	light.shadow_enabled = false
	light.position = offset
	parent.add_child(light)
	if light.is_inside_tree():
		var tw := light.create_tween()
		tw.tween_property(light, "light_energy", 0.0, maxf(duration, 0.15)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _spawn_cpu_burst(parent: Node3D, color: Color, amount: int, lifetime: float, speed_min: float, speed_max: float, spread: float = 180.0, scale_amt: float = 0.22, gravity_vec: Vector3 = Vector3(0.0, -3.5, 0.0)) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.85
	p.emitting = true
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.gravity = gravity_vec
	p.scale_amount_min = scale_amt * 0.6
	p.scale_amount_max = scale_amt * 1.4

	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	quad.material = _make_spark_material(color, true)
	p.mesh = quad

	var grad := Gradient.new()
	grad.set_color(0, Color(color.r, color.g, color.b, 1.0))
	grad.set_color(1, Color(color.r, color.g, color.b, 0.0))
	p.color_ramp = grad

	parent.add_child(p)
	return p


static func spawn_sparks(parent: Node, at: Vector3, color: Color, amount: int, speed: float) -> void:
	var root := _make_root(parent, "VFX_Sparks", at)
	_spawn_cpu_burst(root, color, amount, 0.45, speed * 0.4, speed, 180.0, 0.16, Vector3(0, -12.0, 0))
	_spawn_light_flash(root, color, 0.8, 3.5, 0.18)
	_schedule_cleanup(root, 0.8)


## Mace on earth: a ring of light racing outwards, dust and thrown stones.
static func spawn_shockwave(parent: Node, at: Vector3, radius: float) -> void:
	var root := _make_root(parent, "VFX_Shockwave", at)
	var ring := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2, 2)
	ring.mesh = q
	ring.position.y = 0.05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.80, 0.52, 0.75)
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 128
	g.height = 128
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.55, 0.88, 1.0])
	g.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	m.albedo_texture = g
	ring.material_override = m
	root.add_child(ring)
	ring.scale = Vector3.ONE * 0.3
	var t := 0.32 + radius * 0.05
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius, 1.0, radius), t).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(m, "albedo_color:a", 0.0, t).set_ease(Tween.EASE_IN)
	var big := radius > 4.0
	var dust := _spawn_cpu_burst(root, Color(0.55, 0.43, 0.30, 0.5), 34 if big else 14, 1.1, 1.5, 6.5 if big else 3.2, 85.0, 2.6 if big else 1.7, Vector3(0, -2.5, 0))
	var dm := (dust.mesh as QuadMesh).material as StandardMaterial3D
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	dm.emission_enabled = false
	dm.albedo_color = Color.WHITE
	dust.color_ramp.set_color(0, Color(0.55, 0.43, 0.30, 0.5))
	var stones := _spawn_cpu_burst(root, Color(0.95, 0.88, 0.78), 18 if big else 7, 0.9, 3.0, 8.5 if big else 5.0, 50.0, 1.0, Vector3(0, -16.0, 0))
	var chip := BoxMesh.new()
	chip.size = Vector3(0.09, 0.07, 0.08)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(0.42, 0.32, 0.22)
	chip.material = cm
	stones.mesh = chip
	_schedule_cleanup(root, 1.6)


## Spawns an intricate glowing magic circle / arcane sigil flat on the battlefield ground.
static func spawn_ground_sigil(
	parent: Node,
	pos: Vector3,
	radius: float = 4.0,
	color: Color = Color(0.15, 1.0, 0.45, 1.0),
	duration: float = 2.6,
	secondary_color: Color = Color(0.92, 1.0, 0.72, 1.0)
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var root := _make_root(parent, "VFX_GroundSigil", pos + Vector3(0.0, 0.08, 0.0))

	var plane := PlaneMesh.new()
	var size := radius * 2.0
	plane.size = Vector2(size, size)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = plane
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader := _get_shader(SHADER_SIGIL)
	var mat: Material
	if shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = shader
		smat.set_shader_parameter("color_primary", color)
		smat.set_shader_parameter("color_secondary", secondary_color)
		smat.set_shader_parameter("progress", 0.0)
		smat.set_shader_parameter("intensity", 1.25)
		smat.set_shader_parameter("crack_strength", 1.0)
		mat = smat
		mesh_inst.material_override = smat
		root.add_child(mesh_inst)
		if root.is_inside_tree():
			var tw := root.create_tween()
			tw.tween_method(func(val: float) -> void:
				if is_instance_valid(smat):
					smat.set_shader_parameter("progress", val)
			, 0.0, 1.0, maxf(duration, 0.25))
			tw.parallel().tween_property(mesh_inst, "rotation:y", deg_to_rad(55.0), maxf(duration, 0.25))
			tw.tween_callback(root.queue_free)
	else:
		var fallback := StandardMaterial3D.new()
		fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
		fallback.albedo_color = Color(color.r, color.g, color.b, 0.55)
		mat = fallback
		mesh_inst.material_override = mat
		root.add_child(mesh_inst)
		_schedule_cleanup(root, duration)

	_spawn_light_flash(root, color, 1.6, minf(radius * 1.8, 10.0), duration * 0.7, Vector3(0.0, 0.9, 0.0))
	return root


## Spawns an intense vertical divine sky beam (Brahmastra, Indrastra, Agneyastra).
static func spawn_sky_beam(
	parent: Node,
	pos: Vector3,
	color_inner: Color = Color(1.0, 0.97, 0.78, 1.0),
	color_outer: Color = Color(1.0, 0.60, 0.12, 1.0),
	duration: float = 2.6,
	radius: float = 1.65,
	height: float = 42.0
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var root := _make_root(parent, "VFX_SkyBeam", pos)

	var shader := _get_shader(SHADER_BEAM)

	# Outer flickering plasma corona
	var outer_cyl := CylinderMesh.new()
	outer_cyl.top_radius = radius * 1.15
	outer_cyl.bottom_radius = radius * 1.45
	outer_cyl.height = height
	outer_cyl.radial_segments = 24
	outer_cyl.rings = 8
	outer_cyl.cap_top = false
	outer_cyl.cap_bottom = false

	var outer_inst := MeshInstance3D.new()
	outer_inst.mesh = outer_cyl
	outer_inst.position = Vector3(0.0, height * 0.5, 0.0)
	outer_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Inner blazing white-hot core pillar
	var inner_cyl := CylinderMesh.new()
	inner_cyl.top_radius = radius * 0.48
	inner_cyl.bottom_radius = radius * 0.56
	inner_cyl.height = height
	inner_cyl.radial_segments = 20
	inner_cyl.rings = 6
	inner_cyl.cap_top = false
	inner_cyl.cap_bottom = false

	var inner_inst := MeshInstance3D.new()
	inner_inst.mesh = inner_cyl
	inner_inst.position = Vector3(0.0, height * 0.5, 0.0)
	inner_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if shader != null:
		var outer_mat := ShaderMaterial.new()
		outer_mat.shader = shader
		outer_mat.set_shader_parameter("color_inner", color_inner)
		outer_mat.set_shader_parameter("color_outer", color_outer)
		outer_mat.set_shader_parameter("intensity", 1.25)
		outer_mat.set_shader_parameter("progress", 0.0)
		outer_inst.material_override = outer_mat

		var inner_mat := ShaderMaterial.new()
		inner_mat.shader = shader
		inner_mat.set_shader_parameter("color_inner", color_inner.lightened(0.22))
		inner_mat.set_shader_parameter("color_outer", color_inner)
		inner_mat.set_shader_parameter("intensity", 1.55)
		inner_mat.set_shader_parameter("streak_speed", 6.5)
		inner_mat.set_shader_parameter("progress", 0.0)
		inner_inst.material_override = inner_mat

		root.add_child(outer_inst)
		root.add_child(inner_inst)

		if root.is_inside_tree():
			var tw := root.create_tween()
			tw.tween_method(func(val: float) -> void:
				if is_instance_valid(outer_mat):
					outer_mat.set_shader_parameter("progress", val)
				if is_instance_valid(inner_mat):
					inner_mat.set_shader_parameter("progress", val)
			, 0.0, 1.0, maxf(duration, 0.3))
			tw.tween_callback(root.queue_free)
	else:
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fmat.albedo_color = Color(color_outer.r, color_outer.g, color_outer.b, 0.55)
		outer_inst.material_override = fmat
		inner_inst.material_override = fmat
		root.add_child(outer_inst)
		root.add_child(inner_inst)
		_schedule_cleanup(root, duration)

	# Rising radiant sparks around the pillar
	_spawn_cpu_burst(root, color_inner, 36, minf(duration * 0.85, 1.8), 4.0, 11.0, 32.0, 0.24, Vector3(0.0, 5.5, 0.0))
	_spawn_light_flash(root, color_outer, 2.4, 12.0, duration, Vector3(0.0, 3.0, 0.0))
	return root


## Spawns a coiling helical emerald serpent/energy vortex around origin (Nagastra / Varunastra).
static func spawn_nagastra_vortex(
	parent: Node,
	origin: Vector3,
	duration: float = 2.4,
	color_band: Color = Color(0.03, 0.74, 0.28, 1.0),
	color_core: Color = Color(0.32, 0.96, 0.48, 1.0)
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var root := _make_root(parent, "VFX_NagastraVortex", origin)

	var shader := _get_shader(SHADER_VORTEX)
	var mats: Array[ShaderMaterial] = []

	for i in range(2):
		var cyl := CylinderMesh.new()
		var scale_r := 1.0 + float(i) * 0.52
		cyl.bottom_radius = 1.05 * scale_r
		cyl.top_radius = 1.85 * scale_r
		cyl.height = 5.4 + float(i) * 1.4
		cyl.radial_segments = 28
		cyl.rings = 14
		cyl.cap_top = false
		cyl.cap_bottom = false

		var inst := MeshInstance3D.new()
		inst.mesh = cyl
		inst.position = Vector3(0.0, cyl.height * 0.42, 0.0)
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		if shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = shader
			smat.set_shader_parameter("color_core", color_core)
			smat.set_shader_parameter("color_band", color_band)
			smat.set_shader_parameter("color_edge", color_band.darkened(0.62))
			smat.set_shader_parameter("speed", 2.6 + float(i) * 0.9)
			smat.set_shader_parameter("twist", 6.5 - float(i) * 1.5)
			smat.set_shader_parameter("band_count", 3.0 + float(i))
			smat.set_shader_parameter("intensity", 1.15 - float(i) * 0.20)
			smat.set_shader_parameter("progress", 0.0)
			inst.material_override = smat
			mats.append(smat)
		else:
			var fmat := StandardMaterial3D.new()
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			fmat.albedo_color = Color(color_band.r, color_band.g, color_band.b, 0.48)
			inst.material_override = fmat

		root.add_child(inst)

	if not mats.is_empty() and root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(val: float) -> void:
			for m in mats:
				if is_instance_valid(m):
					m.set_shader_parameter("progress", val)
		, 0.0, 1.0, maxf(duration, 0.3))
		tw.parallel().tween_property(root, "rotation:y", deg_to_rad(210.0), maxf(duration, 0.3))
		tw.tween_callback(root.queue_free)
	else:
		_schedule_cleanup(root, duration)

	_spawn_cpu_burst(root, color_core, 22, minf(duration * 0.75, 1.5), 2.5, 6.0, 55.0, 0.18, Vector3(0.0, 3.0, 0.0))
	_spawn_light_flash(root, color_band, 1.8, 10.0, duration * 0.85, Vector3(0.0, 1.8, 0.0))
	return root


## Spawns stylized billowing fire or smoke plumes (for impacts and burning chariots).
static func spawn_smoke_plume(
	parent: Node,
	pos: Vector3,
	is_fire: bool = true,
	duration: float = 3.2,
	scale_factor: float = 1.0
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var root := _make_root(parent, "VFX_SmokePlume", pos)
	var shader := _get_shader(SHADER_FLAME)
	var mats: Array[ShaderMaterial] = []

	var plane_count := 3
	for i in range(plane_count):
		var quad := QuadMesh.new()
		quad.size = Vector2(3.6 * scale_factor, 6.4 * scale_factor)

		var inst := MeshInstance3D.new()
		inst.mesh = quad
		inst.position = Vector3(0.0, 2.7 * scale_factor, 0.0)
		inst.rotation.y = float(i) * (PI / float(plane_count))
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		if shader != null:
			var smat := ShaderMaterial.new()
			smat.shader = shader
			smat.set_shader_parameter("color_smoke", Color(0.09, 0.08, 0.08, 1.0))
			smat.set_shader_parameter("color_mid", Color(0.92, 0.32, 0.04, 1.0))
			smat.set_shader_parameter("color_core", Color(1.0, 0.76, 0.22, 1.0))
			smat.set_shader_parameter("fire_ratio", 0.68 if is_fire else 0.14)
			smat.set_shader_parameter("speed", 1.55 if is_fire else 0.85)
			smat.set_shader_parameter("intensity", 1.45 if is_fire else 0.95)
			smat.set_shader_parameter("progress", 0.0)
			inst.material_override = smat
			mats.append(smat)
		else:
			var fmat := StandardMaterial3D.new()
			fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			fmat.albedo_color = Color(0.92, 0.38, 0.06, 0.60) if is_fire else Color(0.12, 0.11, 0.10, 0.58)
			inst.material_override = fmat

		root.add_child(inst)

	if not mats.is_empty() and root.is_inside_tree():
		var tw := root.create_tween()
		tw.tween_method(func(val: float) -> void:
			for m in mats:
				if is_instance_valid(m):
					m.set_shader_parameter("progress", val)
		, 0.0, 1.0, maxf(duration, 0.4))
		tw.tween_callback(root.queue_free)
	else:
		_schedule_cleanup(root, duration)

	if is_fire:
		_spawn_cpu_burst(root, Color(1.0, 0.58, 0.14, 1.0), 18, minf(duration * 0.7, 1.6), 2.0, 5.0, 42.0, 0.20 * scale_factor, Vector3(0.0, 3.8, 0.0))
		_spawn_light_flash(root, Color(1.0, 0.46, 0.08, 1.0), minf(1.6 * scale_factor, 2.2), minf(8.5 * scale_factor, 12.0), duration * 0.8, Vector3(0.0, 1.8 * scale_factor, 0.0))

	return root


## High-level cast VFX dispatcher triggered when an archer invokes an Astra.
static func spawn_astra_cast(
	parent: Node,
	astra_id: String,
	origin: Vector3,
	target_pos: Vector3,
	_caster_name: String = ""
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var id := astra_id.to_lower().strip_edges()
	var pal := get_astra_palette(id)
	var primary: Color = pal["primary"]
	var secondary: Color = pal["secondary"]
	var sky_tint: Color = pal["sky_tint"]
	var sky_dur: float = float(pal["sky_duration"])

	var container := _make_root(parent, "VFX_AstraCast_%s" % id, origin)
	var ground_origin := Vector3(origin.x, 0.0, origin.z)
	var ground_target := Vector3(target_pos.x, 0.0, target_pos.z)

	if sky_dur > 0.0:
		request_sky_mood(sky_tint, sky_dur)

	match id:
		"nagastra":
			spawn_ground_sigil(parent, ground_origin, 4.4, primary, 2.8, secondary)
			spawn_nagastra_vortex(parent, ground_origin, 2.5, primary, secondary)
		"brahmastra":
			spawn_ground_sigil(parent, ground_origin, 5.0, primary, 3.2, secondary)
			spawn_ground_sigil(parent, ground_target, 9.5, primary, 3.8, secondary)
			spawn_sky_beam(parent, ground_target, secondary, primary, 3.2, 2.4, 52.0)
			spawn_smoke_plume(parent, ground_target, true, 3.6, 1.35)
		"agneyastra":
			spawn_ground_sigil(parent, ground_origin, 3.8, primary, 2.2, secondary)
			spawn_sky_beam(parent, ground_target, secondary, primary, 2.0, 1.4, 28.0)
			spawn_smoke_plume(parent, ground_target, true, 3.2, 1.15)
		"varunastra":
			spawn_ground_sigil(parent, ground_origin, 4.2, primary, 2.4, secondary)
			spawn_nagastra_vortex(parent, ground_origin, 2.1, primary, secondary)
		"indrastra":
			spawn_ground_sigil(parent, ground_origin, 4.0, primary, 2.2, secondary)
			spawn_sky_beam(parent, ground_target, secondary, primary, 1.6, 1.25, 48.0)
		"pashupatastra":
			spawn_ground_sigil(parent, ground_origin, 4.8, primary, 3.0, secondary)
			spawn_ground_sigil(parent, ground_target, 7.6, primary, 3.2, secondary)
			spawn_sky_beam(parent, ground_target, secondary, primary, 2.8, 2.0, 48.0)
			spawn_nagastra_vortex(parent, ground_origin, 2.2, primary, secondary)
		"narayanastra":
			spawn_ground_sigil(parent, ground_origin, 5.2, primary, 2.8, secondary)
			spawn_sky_beam(parent, ground_origin, secondary, primary, 2.2, 1.8, 42.0)
			spawn_sky_beam(parent, ground_target, secondary, primary, 2.4, 1.7, 42.0)
		"vajrastra":
			spawn_ground_sigil(parent, ground_origin, 3.8, primary, 2.0, secondary)
			spawn_sky_beam(parent, ground_target, secondary, primary, 1.5, 1.15, 46.0)
		"vayavyastra":
			spawn_ground_sigil(parent, ground_origin, 4.2, primary, 2.0, secondary)
			spawn_nagastra_vortex(parent, ground_origin, 1.8, primary, secondary)
		"suryastra":
			spawn_ground_sigil(parent, ground_origin, 4.0, primary, 2.0, secondary)
			spawn_sky_beam(parent, ground_origin, secondary, primary, 1.3, 1.2, 46.0)
		"parvatastra", "bhargavastra", "brahmashirsha":
			# The marked ground is the dodge warning, so it must cover the whole pattern.
			spawn_ground_sigil(parent, ground_origin, 3.4, primary, 1.8, secondary)
			spawn_ground_sigil(parent, ground_target, 6.4, primary, 2.6, secondary)
		"vasavishakti":
			spawn_ground_sigil(parent, ground_origin, 4.6, primary, 2.4, secondary)
			spawn_sky_beam(parent, ground_origin, secondary, primary, 1.6, 1.1, 48.0)
		_:
			spawn_ground_sigil(parent, ground_origin, 3.0, primary, 1.8, secondary)

	_spawn_cpu_burst(container, secondary, 20, 0.85, 3.0, 8.0, 120.0, 0.18, Vector3(0.0, -2.0, 0.0))
	_spawn_light_flash(container, primary, 1.8, 10.0, 0.85, Vector3(0.0, 1.4, 0.0))
	_schedule_cleanup(container, 1.4)
	return container


## Spawns elemental impact burst VFX when an arrow or Astra hits.
static func spawn_impact(parent: Node, astra_id: String, pos: Vector3) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var id := astra_id.to_lower().strip_edges()
	var pal := get_astra_palette(id)
	var primary: Color = pal["primary"]
	var secondary: Color = pal["secondary"]

	var is_major := id != "" and id != "default" and id != "normal"
	var root := _make_root(parent, "VFX_Impact_%s" % (id if is_major else "arrow"), pos)

	_spawn_cpu_burst(
		root,
		primary,
		28 if is_major else 12,
		0.70 if is_major else 0.42,
		3.5 if is_major else 2.2,
		9.5 if is_major else 5.5,
		180.0,
		0.22 if is_major else 0.12,
		Vector3(0.0, -6.5, 0.0)
	)
	_spawn_light_flash(root, secondary, 2.2 if is_major else 1.2, 11.0 if is_major else 6.0, 0.55 if is_major else 0.25)

	if is_major:
		var ground_pos := Vector3(pos.x, maxf(0.0, pos.y - 1.2), pos.z)
		spawn_ground_sigil(parent, ground_pos, 4.2 if id == "brahmastra" else 2.8, primary, 1.4, secondary)
		if id in ["agneyastra", "brahmastra", "pashupatastra", "suryastra", "brahmashirsha", "vasavishakti"]:
			spawn_smoke_plume(parent, pos, true, 2.2, 0.85)
		elif id == "nagastra":
			spawn_nagastra_vortex(parent, ground_pos, 1.2, primary, secondary)

	_schedule_cleanup(root, 1.2)
	return root


## Creates a reusable crossed ribbon mesh trail suitable for attaching to a projectile node.
static func create_arrow_trail(astra_id: String = "", length: float = 2.6, width: float = 0.28) -> Node3D:
	var pal := get_astra_palette(astra_id)
	var holder := Node3D.new()
	holder.name = "ArrowTrail"

	var shader := _get_shader(SHADER_TRAIL)
	var mat: Material
	if shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = shader
		smat.set_shader_parameter("color_head", pal["secondary"])
		smat.set_shader_parameter("color_tail", pal["primary"])
		smat.set_shader_parameter("intensity", 1.25 if astra_id != "" else 0.90)
		mat = smat
	else:
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fmat.albedo_color = pal["primary"]
		mat = fmat

	for i in range(2):
		var quad := QuadMesh.new()
		quad.size = Vector2(length, width)
		var inst := MeshInstance3D.new()
		inst.mesh = quad
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Align trail behind the projectile along +Z (assuming forward is -Z)
		inst.position = Vector3(0.0, 0.0, length * 0.5)
		inst.rotation.y = PI * 0.5
		if i == 1:
			inst.rotation.x = PI * 0.5
		holder.add_child(inst)

	return holder
