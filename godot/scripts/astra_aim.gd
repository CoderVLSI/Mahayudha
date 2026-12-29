class_name AstraAim
extends Node3D
## Drawn on the ground while an astra is being aimed: the way it will fly and what it will strike.

var _ring: MeshInstance3D
var _edge: MeshInstance3D
var _paths: Array[MeshInstance3D] = []
var _id := ""


func _build(id: String, ad: Dictionary) -> void:
	_id = id
	for c in get_children():
		c.queue_free()
	_paths.clear()
	var pal := VFXSpawner.get_astra_palette(id)
	var c1: Color = pal["primary"]
	var c2: Color = pal["secondary"]
	_ring = AstraFX._disc(self, AstraFX.MANDALA, Vector3.ZERO, 1.0, c2, c1, false, {"spin": 0.6, "density": 0.3})
	_edge = AstraFX._disc(self, AstraFX.RING, Vector3.ZERO, 1.0, c2, c1, false, {"density": 0.4})
	if int(ad.get("sky_count", 0)) > 0:
		return
	for i in int(ad.get("volley_count", 1)):
		var q := PlaneMesh.new()
		q.size = Vector2(1, 1)
		_paths.append(AstraFX._put(self, q, AstraFX._mat("path", {"body": c1.lerp(c2, 0.4)})))


## `aim` comes from Archer.astra_aim().
func show_aim(id: String, ad: Dictionary, aim: Dictionary, foe: Node3D) -> void:
	if id != _id:
		_build(id, ad)
	show()
	var at := Vector3(aim["target"].x, 0.09, aim["target"].z)
	var from := Vector3(aim["origin"].x, 0.08, aim["origin"].z)
	var sky := int(ad.get("sky_count", 0)) > 0
	var radius: float = float(ad["sky_radius"]) + 1.6 if sky else maxf(1.4, float(ad.get("aoe_radius", 1.4)))
	# A locked shot leads a running foe, so the mark lies where they will be.
	var hits: bool = aim["locked"] or is_instance_valid(foe) and Vector2(foe.global_position.x - at.x, foe.global_position.z - at.z).length() <= radius
	for d in [_ring, _edge]:
		d.global_position = at
		d.scale = Vector3.ONE * radius
		d.material_override.set_shader_parameter("gain", 1.9 if hits else 0.8)
	_edge.scale *= 1.12 + 0.06 * sin(Time.get_ticks_msec() * 0.012)
	_edge.visible = hits
	for i in _paths.size():
		var way := (at - from).rotated(Vector3.UP, (i - (_paths.size() - 1) * 0.5) * 0.11)
		var long := maxf(1.0, way.length() - radius)
		var dir := way.normalized()
		# UV.y grows along +Z of the plane, so +Z points at the target.
		_paths[i].global_transform = Transform3D(Basis(Vector3.UP.cross(dir) * 0.9, Vector3.UP, dir * long), from + dir * long * 0.5)
		_paths[i].material_override.set_shader_parameter("metres", long)
		_paths[i].material_override.set_shader_parameter("strength", 1.0 if hits else 0.55)
