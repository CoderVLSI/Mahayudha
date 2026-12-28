class_name HeroBow
extends Node3D
## The hero's own bow. Local +Y runs up the bow, +Z points at the target, origin
## in the grip. The limbs bend through the model's "Draw" shape; the string is
## two thin segments, so it always meets the archer's fingers.

const FULL_DRAW := 0.72  # string centre this far behind the grip at Draw = 1
const STRING_RADIUS := 0.0026

var _mesh: MeshInstance3D = null
var _draw_shape := -1
var _top := [Vector3.ZERO, Vector3.ZERO]  # string end at rest / fully drawn
var _bottom := [Vector3.ZERO, Vector3.ZERO]
var _segments: Array[MeshInstance3D] = []


func setup(hero: String) -> bool:
	var path := "res://assets/models/bow_%s.glb" % hero
	if not ResourceLoader.exists(path):
		return false
	var inst := (load(path) as PackedScene).instantiate()
	add_child(inst)
	_mesh = inst if inst is MeshInstance3D else inst.find_children("*", "MeshInstance3D", true, false)[0]
	_draw_shape = _mesh.find_blend_shape_by_name("Draw")
	for d in [["NockTop", _top], ["NockBottom", _bottom]]:
		d[1][0] = (inst.find_child(d[0], true, false) as Node3D).position
		d[1][1] = (inst.find_child(d[0] + "Drawn", true, false) as Node3D).position
	var cyl := CylinderMesh.new()
	cyl.top_radius = STRING_RADIUS
	cyl.bottom_radius = STRING_RADIUS
	cyl.height = 1.0
	cyl.radial_segments = 5
	cyl.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.71, 0.52)
	mat.roughness = 0.5
	cyl.material = mat
	for i in 2:
		var s := MeshInstance3D.new()
		s.mesh = cyl
		add_child(s)
		_segments.append(s)
	pose_string(rest_point())
	return true


## Where the middle of the undrawn string sits.
func rest_point() -> Vector3:
	return (_top[0] + _bottom[0]) * 0.5


## Bend the limbs and run the string through `p` (bow space).
func pose_string(p: Vector3) -> void:
	var rest := -rest_point().z
	var d := clampf((-p.z - rest) / (FULL_DRAW - rest), -0.12, 1.0)
	if _draw_shape >= 0:
		_mesh.set_blend_shape_value(_draw_shape, d)
	_span(_segments[0], (_top[0] as Vector3).lerp(_top[1], d), p)
	_span(_segments[1], (_bottom[0] as Vector3).lerp(_bottom[1], d), p)


func _span(s: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := b - a
	var x := y.cross(Vector3.FORWARD).normalized()
	s.transform = Transform3D(Basis(x, y, x.cross(y).normalized()), (a + b) * 0.5)
