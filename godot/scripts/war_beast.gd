class_name WarBeast
extends Node3D
## A war elephant or a horse, seen from near. It breathes, sways its trunk, flaps its ears, and walks when
## `speed` is set; `fall()` brings it down. Forward is -Z.

const HOWDAH := Vector3(0, 3.40, 0.0)  # where a rider stands
const LEGS := [["Hind.L", 0.0], ["Fore.L", 0.25], ["Hind.R", 0.5], ["Fore.R", 0.75]]

var speed := 0.0
var down := false
var _sk: Skeleton3D
var _elephant := true
var _t := 0.0
var _gait := 0.0
var _stride := 0.0  # how far the walk is blended in
var _body: Node3D


func setup(kind := "war_elephant") -> WarBeast:
	_elephant = kind == "war_elephant"
	_body = WarGear.prop(kind)
	add_child(_body)
	_sk = _body.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 2.0
	_t = randf() * 10.0
	return self


## Turns a bone about an axis of the animal, from its rest.
func _turn(bone: String, axis: Vector3, angle: float) -> void:
	var i := _sk.find_bone(bone)
	if i < 0:
		return
	var up := _sk.get_bone_parent(i)
	var b := _sk.get_bone_global_rest(up).basis.orthonormalized() if up >= 0 else Basis()
	_sk.set_bone_pose_rotation(i, Quaternion((b.inverse() * axis).normalized(), angle) * _sk.get_bone_rest(i).basis.get_rotation_quaternion())


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta * (0.25 if down else 1.0)
	if down:
		return
	position += -global_transform.basis.z * speed * delta
	_stride = move_toward(_stride, clampf(speed / 1.2, 0.0, 1.0), delta * 1.5)
	_gait = fmod(_gait + speed * delta / (2.6 if _elephant else 1.9), 1.0)
	for leg: Array in LEGS:
		var p := (_gait + float(leg[1])) * TAU
		var swing := sin(p) * 0.30 * _stride
		var lift := maxf(0.0, cos(p)) * 0.55 * _stride
		if _elephant:
			_turn(leg[0], Vector3.RIGHT, swing)
			_turn(leg[0] + "_shin", Vector3.RIGHT, -lift)
		else:
			_turn(leg[0] + "0", Vector3.RIGHT, swing)
			_turn(leg[0] + "1", Vector3.RIGHT, -lift)
			_turn(leg[0] + "2", Vector3.RIGHT, lift * 0.4)
	_body.position.y = absf(sin(_gait * TAU)) * 0.04 * _stride
	if _elephant:
		for k in 3:
			_turn("Trunk%d" % k, Vector3(0.45, 0, 1).normalized(), sin(_t * 0.9 - k * 0.7) * (0.10 + 0.05 * k))
		var flap := pow(maxf(0.0, sin(_t * 1.15)), 3.0)
		_turn("Ear1", Vector3.UP, -0.38 * flap - 0.04)
		_turn("Ear-1", Vector3.UP, 0.38 * flap + 0.04)
		_turn("Head", Vector3.RIGHT, sin(_t * 0.7) * 0.035 + sin(_gait * TAU * 2.0) * 0.03 * _stride)
	else:
		_turn("Neck", Vector3.RIGHT, sin(_t * 0.55) * 0.07)
		_turn("Head", Vector3.RIGHT, sin(_t * 0.8 + 1.0) * 0.06)
	_turn("Tail", Vector3.BACK, sin(_t * 1.7) * 0.16)


## Onto its knees, and over on its side.
func fall(secs := 1.6) -> void:
	if down:
		return
	down = true
	speed = 0.0
	var tw := create_tween()
	if secs > 0.0:
		tw.tween_method(_sink, 0.0, 1.0, secs)
	else:
		_sink(1.0)
		tw.kill()


func _sink(k: float) -> void:
	var knees := smoothstep(0.0, 0.45, k)
	var over := pow(smoothstep(0.30, 1.0, k), 1.6)
	for leg: Array in LEGS:
		var fore: bool = str(leg[0]).begins_with("Fore")
		_turn(leg[0], Vector3.RIGHT, (0.55 if fore else -0.25) * knees)
		_turn(leg[0] + "_shin", Vector3.RIGHT, (-0.95 if fore else 0.35) * knees)
	_turn("Head", Vector3.RIGHT, -0.30 * over)
	for i in 3:
		_turn("Trunk%d" % i, Vector3.RIGHT, 0.22 * over)
	_body.rotation = Vector3(-0.14 * knees * (1.0 - over), 0, 1.45 * over)
	_body.position = Vector3(1.55 * over, -0.35 * knees * (1.0 - over) + 0.98 * over, 0)
