class_name WarChariot
extends Node3D
## A hero's own chariot, parked at the edge of the fight: the standard flies, the horses breathe,
## toss their heads and flick their tails. Forward is +Z.

const RADIUS := 3.1  # fighters are kept this far from `centre()`

var _banner: MeshInstance3D = null
var _flutter := -1
var _horses: Array = []
var _t := 0.0


func setup(hero: String) -> bool:
	var path := "res://assets/models/chariot_%s.glb" % HeroRig.LENDS.get(hero, hero)
	if not ResourceLoader.exists(path):
		return false
	add_child((load(path) as PackedScene).instantiate())
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh and mi.mesh.get_blend_shape_count() > 0:
			_banner = mi
			_flutter = 0
	for n in find_children("*", "Skeleton3D", true, false):
		var sk := n as Skeleton3D
		var h := {"sk": sk, "phase": _horses.size() * 2.1}
		for b in ["Head", "Neck", "Tail", "TailEnd", "Spine"]:
			h[b] = sk.find_bone(b)
		_horses.append(h)
	_t = randf() * 10.0
	return true


## Middle of chariot and team, on the ground.
func centre() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)


func _process(delta: float) -> void:
	_t += delta
	if _banner:
		_banner.set_blend_shape_value(_flutter, 0.5 + 0.34 * sin(_t * 2.3) + 0.16 * sin(_t * 5.1))
	for h in _horses:
		var t: float = _t + h["phase"]
		var toss := pow(maxf(0.0, sin(t * 0.55)), 14.0)  # now and then
		_turn(h, "Neck", Vector3(0.020 * sin(t * 1.1) - 0.05 * toss, 0.018 * sin(t * 0.7), 0))
		_turn(h, "Head", Vector3(0.030 * sin(t * 1.1 + 0.6) + 0.09 * toss * sin(t * 9.0), 0, 0))
		_turn(h, "Tail", Vector3(0.05 * sin(t * 0.9), 0, 0.16 * sin(t * 1.3) * (0.5 + 0.5 * sin(t * 0.31))))
		_turn(h, "TailEnd", Vector3(0, 0, 0.20 * sin(t * 1.3 - 0.8)))


func _turn(h: Dictionary, bone: String, e: Vector3) -> void:
	var i: int = h[bone]
	if i >= 0:
		var sk: Skeleton3D = h["sk"]
		sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion.from_euler(e))
