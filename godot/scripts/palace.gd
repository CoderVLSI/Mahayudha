class_name Palace
extends Node3D
## The throne hall of Hastinapura, where Sanjaya tells blind Dhritarashtra what he sees. It stands high
## above the battlefield, out of its sight. Built by tools/world/make_palace.py; the throne looks along +Z.

const AT := Vector3(0, 260, 0)
const SPOTS := {"dhritarashtra": [Vector3(0, 0.48, -5.42), 0.0], "sanjaya": [Vector3(0.85, 0, -1.75), PI]}  # place, and the way they look (0 is +Z)
const LAMPS := [Vector3(-2.3, 1.52, -3.0), Vector3(2.3, 1.52, -3.0), Vector3(-2.1, 2.0, -5.9), Vector3(2.1, 2.0, -5.9), Vector3(-2.75, 1.52, 2.1), Vector3(2.75, 1.52, 2.1), Vector3(-2.75, 1.52, 9.1), Vector3(2.75, 1.52, 9.1)]


func _init() -> void:
	name = "Palace"
	position = AT
	var hall := (load("res://assets/models/palace.glb") as PackedScene).instantiate() as Node3D
	add_child(hall)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/palace.gdshader")
	m.set_shader_parameter("baked", load("res://assets/textures/world/palace.jpg"))
	for n in hall.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = m
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p: Vector3 in LAMPS:
		AstraFX._disc(self, AstraFX.GLOW, p + Vector3(0, 0.09, 0), 0.34, Color(1.0, 0.82, 0.45), Color(1.0, 0.42, 0.10), true, {"fade": 0.55})
		add_child(_flame(p))
	# The lamps shine on the people too, and the morning from the windows.
	for l in [[Vector3(-2.3, 2.3, -3.2), Color(1.0, 0.88, 0.74), 0.6, 5.5], [Vector3(2.3, 2.3, -3.0), Color(1.0, 0.86, 0.70), 0.5, 5.5]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		add_child(o)
	add_child(_dust())


## Soft dark under someone's feet: the baked floor takes no shadows.
static func shade(radius: float) -> MeshInstance3D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.62))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * radius * 2.0
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = t
	q.material = m
	var i := MeshInstance3D.new()
	i.mesh = q
	i.position.y = 0.028
	return i


static func _flame(at: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.028
	s.height = 0.15
	s.radial_segments = 8
	s.rings = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(2.6, 1.7, 0.7)
	s.material = m
	var i := MeshInstance3D.new()
	i.mesh = s
	i.position = at + Vector3(0, 0.07, 0)
	return i


## Dust in the light from the windows.
static func _dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position = Vector3(-1.5, 2.2, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.5, 2.0, 6.0)
	p.gravity = Vector3(0.012, -0.006, 0.01)
	p.initial_velocity_min = 0.01
	p.initial_velocity_max = 0.05
	p.spread = 180.0
	p.scale_amount_min = 0.006
	p.scale_amount_max = 0.016
	var q := QuadMesh.new()
	q.material = VFXSpawner._make_spark_material(Color(1.0, 0.82, 0.55))
	p.mesh = q
	return p
