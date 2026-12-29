class_name HeroFace
extends RefCounted
## Moves the bones of a face (tools/characters/make_faces.py): the jaw and lips follow the voice, the rest follows the mood.

const BONES := ["jaw", "lip.L", "lip.R", "brow.L", "brow.R", "lid.L", "lid.R"]
## smile, frown (brows down and together), lift (brows up), narrow (lids)
const MOODS := {
	"": [0.0, 0.0, 0.0, 0.0],
	"calm": [0.35, 0.0, 0.15, 0.10],
	"glad": [0.9, 0.0, 0.35, 0.15],
	"angry": [-0.45, 1.0, 0.0, 0.22],
	"grief": [-0.8, 0.25, 0.7, 0.30],
	"afraid": [-0.5, 0.0, 1.0, -0.15],
	"grave": [-0.15, 0.45, 0.0, 0.12],
}

var open := 0.0  # how far the mouth is open
var wide := 0.0  # -1 rounded as in "oo", 1 drawn wide as in "ee"
var mood := ""

var _sk: Skeleton3D
var _id := {}
var _rest := {}
var _now := [0.0, 0.0, 0.0, 0.0]
var _open := 0.0
var _wide := 0.0
var _blink := randf_range(0.5, 3.0)
var _t := randf() * 10.0
var _left := 1.0


func setup(sk: Skeleton3D) -> bool:
	if sk.find_bone("jaw") < 0:
		return false
	_sk = sk
	for b: String in BONES:
		_id[b] = sk.find_bone(b)
		_rest[b] = sk.get_bone_rest(_id[b])
	_left = signf(sk.get_bone_global_rest(_id["lip.L"]).origin.x)
	return true


## Moves a bone by so many metres, and turns it, in the axes of the body: x to the side, y up, -z ahead.
func _move(bone: String, by: Vector3, angle := 0.0) -> void:
	var r: Transform3D = _rest[bone]
	_sk.set_bone_pose_position(_id[bone], r.origin + r.basis * by)
	_sk.set_bone_pose_rotation(_id[bone], (r.basis * Basis(Vector3.RIGHT, angle)).get_rotation_quaternion())


func update(delta: float, closed_eyes := false) -> void:
	_t += delta
	var want: Array = MOODS.get(mood, MOODS[""])
	for i in 4:
		_now[i] = lerpf(_now[i], want[i], 1.0 - exp(-3.5 * delta))
	_open = lerpf(_open, open, 1.0 - exp(-26.0 * delta))
	_wide = lerpf(_wide, wide, 1.0 - exp(-16.0 * delta))
	_move("jaw", Vector3(0, -0.0020, 0.0) * _open, deg_to_rad(-7.0) * _open)
	var smile: float = _now[0]
	var talk := smoothstep(0.02, 0.3, _open)
	var out := 0.0030 * maxf(smile, 0.0) + 0.0040 * _wide * talk
	var up := 0.0036 * smile - 0.0016 * _open
	for s: String in ["L", "R"]:
		var x := _left if s == "L" else -_left
		_move("lip." + s, Vector3(x * out, up, 0.0010 * maxf(smile, 0.0) + 0.0022 * _wide * talk))
		var lift: float = 0.0045 * _now[2] - 0.0042 * _now[1] + 0.0012 * _open * sin(_t * 1.7)
		_move("brow." + s, Vector3(-x * 0.0022 * _now[1], lift, 0.0))
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.6, 5.0)
	var shut := 1.0 if closed_eyes else maxf(clampf(_now[3], -0.2, 1.0), sin(clampf(-_blink / 0.16, 0.0, 1.0) * PI) if _blink < 0.0 else -1.0)
	for s: String in ["L", "R"]:
		_move("lid." + s, Vector3.ZERO, deg_to_rad(-29.0) * shut)
