class_name HeroPoseModifier
extends SkeletonModifier3D

var tremble := 0.0  # how much fear shakes the whole body
## Runtime layer on top of the authored clips: aims the torso at the target,
## keeps the gaze on the opponent, bends the bow with the drawn string, places
## the nocked arrow, and simulates the hanging sash cloth.

const SPINE := ["spine1", "spine2", "spine3"]
const CHAINS := [["kacha", 3], ["sash", 3]]  # rear and front sash
const STIFF := 0.070
const THIGH_RADIUS := 0.125

var aim_weight := 0.0
var look_weight := 0.0
var aim_dir := Vector3.FORWARD
var look_dir := Vector3.FORWARD
var nocked := false
var arrow_in_hand := false
var arrow: Node3D = null
var bow: HeroBow = null
var wind := Vector3(0.9, 0.0, 0.5)
## Astra gesture on top of the clips; HeroRig runs the clock.
var gesture := ""
var gesture_time := 0.0
var gesture_weight := 0.0
var gesture_legs := 0.0  # 0 while running: the feet belong to the run

## A charioteer: both hands forward on the reins.
var reins := 0.0
var reins_pull := 0.5
var reins_right := 1.0  # 0: the left hand holds them all, the right one is free
var turned := 0.0  # how far he sits turned away from the horses, to his right
var twist := 0.0  # and how much further his back and head turn

## A conch at the lips, both hands round it.
const LIPS := Vector3(0, 1.632, -0.168)  # of the shared head, at rest
const LIPS_OUT := Vector3(0, 0.10, -0.995)
var blow := 0.0

var _sk: Skeleton3D
var _b := {}
var _chains: Array = []
var _pull := 0.0
var _twang := 99.0
var _twang_amp := 0.0
var _time := 0.0
var _last_usec := 0


func setup(sk: Skeleton3D) -> void:
	_sk = sk
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
	for c in CHAINS:
		var ids: Array[int] = []
		for i in c[1]:
			if _b.has("%s_%d" % [c[0], i]):
				ids.append(_b["%s_%d" % [c[0], i]])
		if ids.is_empty():
			continue
		var lens: Array[float] = []
		for i in ids.size() - 1:
			lens.append(sk.get_bone_rest(ids[i + 1]).origin.length())
		lens.append(lens[-1])
		_chains.append({"ids": ids, "len": lens, "p": PackedVector3Array(), "v": PackedVector3Array(), "phase": float(_chains.size()) * 1.3})


## Called on release: the string snaps back and rings.
func loose() -> void:
	_twang = 0.0
	_twang_amp = maxf(_pull, 0.25)


func _rotate_global(bone: int, q: Quaternion) -> void:
	var g := _sk.get_bone_global_pose(bone)
	g.basis = Basis(q) * g.basis
	_sk.set_bone_global_pose(bone, g)


func _arc(from: Vector3, to: Vector3, limit: float) -> Quaternion:
	from = from.normalized()
	to = to.normalized()
	var ax := from.cross(to)
	if ax.length() < 1e-5:
		return Quaternion.IDENTITY
	return Quaternion(ax.normalized(), minf(from.angle_to(to), limit))


func _process_modification() -> void:
	if _sk == null or not _sk.is_inside_tree():
		return
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_usec) / 1e6, 0.001, 0.05) if _last_usec > 0 else 0.016
	if Engine.is_editor_hint() or OS.has_feature("movie"):
		dt = 1.0 / 60.0
	_last_usec = now
	_time += dt
	var to_local := _sk.global_transform.basis.orthonormalized().inverse()
	if gesture_weight > 0.001:
		_solve_gesture()
	if absf(twist) > 0.001:
		for b: String in SPINE + ["neck", "head"]:
			_rotate_global(_b[b], Quaternion(Vector3.UP, -twist / 5.0))
	if reins > 0.001:
		var ahead := Quaternion(Vector3.UP, turned)  # the horses are where they were, however he turns
		for s in ["L", "R"]:
			var x := lerpf(-0.02, -0.13, reins_right) if s == "L" else 0.13
			_reach("upperarm." + s, "forearm." + s, "hand." + s, ahead * Vector3(x, 0.86 + 0.03 * reins_pull, -0.38 + 0.07 * reins_pull), Vector3(x * 6.0, -1, 0.3), reins * (reins_right if s == "R" else 1.0))
	_solve_aim(to_local)
	if blow > 0.001:
		var h: int = _b["head"]
		var face := _sk.get_bone_global_pose(h) * _sk.get_bone_global_rest(h).affine_inverse()
		for s in ["L", "R"]:
			if s == "L" and reins > 0.5:  # a driver does not let go of his horses
				continue
			var x := -1.0 if s == "L" else 1.0
			_reach("upperarm." + s, "forearm." + s, "hand." + s, face * (LIPS + LIPS_OUT * 0.10 + Vector3(0.115 * x, -0.085, 0.0)), Vector3(x * 1.2, -1, 0.1), blow)
	_solve_bow(dt)
	_solve_cloth(dt)
	if tremble > 0.001:
		_shiver()


## Fear: breath, shoulders, arms and head shake, each at its own pace.
func _shiver() -> void:
	for k: Array in [["spine2", 0.020, 7.1], ["spine3", 0.022, 8.3], ["head", 0.032, 9.7], ["upperarm.L", 0.030, 8.9], ["upperarm.R", 0.034, 9.4], ["forearm.L", 0.045, 10.6], ["forearm.R", 0.050, 11.3]]:
		var bone := _sk.find_bone(k[0])
		if bone < 0:
			continue
		var f: float = k[2] * TAU * 0.5
		var swell := 0.65 + 0.35 * sin(_time * 1.9 + f)
		var a: float = float(k[1]) * tremble * swell
		_rotate_global(bone, Quaternion.from_euler(Vector3(sin(_time * f) * a, sin(_time * f * 0.77 + 1.3) * a * 0.7, sin(_time * f * 1.13 + 2.1) * a)))


func _solve_gesture() -> void:
	var k := AstraGestures.sample(gesture, gesture_time)
	var how: Dictionary = AstraGestures.ALL[gesture]
	var w := gesture_weight
	var legs := w * gesture_legs
	if legs > 0.001:
		var feet := {}
		for s in ["L", "R"]:
			feet[s] = _sk.get_bone_global_pose(_b["foot." + s])
		var hips := _sk.get_bone_global_pose(_b["hips"])
		hips.origin += k[3] * legs
		_sk.set_bone_global_pose(_b["hips"], hips)
		for s in ["L", "R"]:
			var foot: Transform3D = feet[s]
			if s == "R":
				foot.origin += k[5] * legs
			_reach("thigh." + s, "shin." + s, "foot." + s, foot.origin, Vector3(-0.15 if s == "L" else 0.15, 0, -1), 1.0)
			var now := _sk.get_bone_global_pose(_b["foot." + s])
			now.basis = foot.basis
			_sk.set_bone_global_pose(_b["foot." + s], now)
	var bend: Vector3 = k[4] * (PI / 180.0) * w / 3.0
	var lean := Quaternion(Vector3.UP, bend.y) * Quaternion(Vector3.RIGHT, -bend.x) * Quaternion(Vector3.BACK, bend.z)
	for b in SPINE:
		_rotate_global(_b[b], lean)
	_reach("upperarm.L", "forearm.L", "hand.L", k[1], Vector3(-0.7, -1, 0.35), w)
	# Turn the wrist until the bow faces where the pose says.
	var z: Vector3 = (k[2] as Vector3).normalized()
	var y := Vector3(0.9, 0.45, 0) if how.get("flat", false) else Vector3.UP
	if absf(z.dot(y.normalized())) > 0.95:
		y = Vector3(0, 0, 1)
	var x := y.cross(z).normalized()
	var held := _sk.get_bone_global_pose(_b["bow"]).basis.orthonormalized()
	_rotate_global(_b["hand.L"], Quaternion.IDENTITY.slerp((Basis(x, z.cross(x), z) * held.inverse()).get_rotation_quaternion(), w))
	var right: Vector3 = k[0]
	if how.get("draw", false) and gesture_time < float(how["loose"]):
		# Fingers on the string, pulling.
		var grip := _sk.get_bone_global_pose(_b["bow"])
		right = grip.origin - grip.basis.z.normalized() * lerpf(0.26, 0.74, smoothstep(0.05, float(how["loose"]), gesture_time))
	_reach("upperarm.R", "forearm.R", "hand.R", right, Vector3(0.7, -1, 0.35), w)


## Two-bone reach: the tip goes to `to`, the joint bends towards `pole`.
func _reach(upper: String, lower: String, tip: String, to: Vector3, pole: Vector3, w: float) -> void:
	var a := _sk.get_bone_global_pose(_b[upper]).origin
	var b := _sk.get_bone_global_pose(_b[lower]).origin
	var c := _sk.get_bone_global_pose(_b[tip]).origin
	var l1 := a.distance_to(b)
	var l2 := b.distance_to(c)
	to = c.lerp(to, w)
	var way := to - a
	var d := clampf(way.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.995)
	way = way.normalized()
	var side := (pole - way * pole.dot(way)).normalized()
	# Near its natural bend the joint stays where the clip has it.
	var was := (b - a) - way * (b - a).dot(way)
	if was.length() > 0.02:
		side = was.normalized().slerp(side, w) if was.normalized().dot(side) > -0.9 else side
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var joint := a + way * along + side * sqrt(maxf(0.0, l1 * l1 - along * along))
	_rotate_global(_b[upper], _arc(b - a, joint - a, PI))
	b = _sk.get_bone_global_pose(_b[lower]).origin
	c = _sk.get_bone_global_pose(_b[tip]).origin
	_rotate_global(_b[lower], _arc(c - b, a + way * d - b, PI))


func _solve_aim(to_local: Basis) -> void:
	if aim_weight > 0.001:
		var fwd := _sk.get_bone_global_pose(_b["bow"]).basis.z
		var q := _arc(fwd, to_local * aim_dir, 1.1)
		var part := Quaternion.IDENTITY.slerp(q, aim_weight / 3.0)
		for s in SPINE:
			_rotate_global(_b[s], part)
	if look_weight > 0.001:
		# Heads are authored looking straight ahead (+Z of nothing: use rest-relative forward).
		var h: int = _b["head"]
		var rel := _sk.get_bone_global_pose(h).basis * _sk.get_bone_global_rest(h).basis.inverse()
		var cur := rel * Vector3.FORWARD
		_rotate_global(h, Quaternion.IDENTITY.slerp(_arc(cur, to_local * look_dir, 0.6), look_weight * 0.8))


func _solve_bow(dt: float) -> void:
	if bow == null:
		return
	var grip := _sk.get_bone_global_pose(_b["bow"]).orthonormalized()
	var hook := (_sk.get_bone_global_pose(_b["finger2_2.R"]).origin + _sk.get_bone_global_pose(_b["finger3_2.R"]).origin) * 0.5
	var rest := bow.rest_point()
	var p := rest  # string centre in bow space
	if nocked:
		# The string leaves its rest position only once the fingers have pulled past it.
		var h := grip.affine_inverse() * hook
		p = rest.lerp(h, smoothstep(-0.03, 0.08, rest.z - h.z))
		p.z = minf(p.z, rest.z)
		_pull = clampf(rest.z - p.z, 0.0, 0.6)
		_twang = 99.0
	else:
		_twang += dt
		_pull = 0.0
		if _twang < 0.45:
			p.z -= cos(_twang * 95.0) * exp(-_twang * 13.0) * _twang_amp * 0.16
	bow.transform = grip
	bow.pose_string(p)
	if arrow:
		arrow.visible = nocked or arrow_in_hand
		if arrow.visible:
			var rest_on := grip * Vector3(0.0, 0.03, 0.02)
			var from := grip * p if nocked else hook
			var dir := (rest_on - from).normalized() if nocked else (_sk.get_bone_global_pose(_b["hand.R"]).basis.y).normalized().lerp(grip.basis.z, 0.5).normalized()
			var w := _sk.global_transform
			var d := (w.basis * dir).normalized()
			var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
			arrow.global_transform = Transform3D(Basis.looking_at(d, up), w * from + d * ARROW_NOCK)


const ARROW_NOCK := 0.54  # arrow model origin sits this far ahead of its nock


func _solve_cloth(dt: float) -> void:
	var w := _sk.global_transform
	var inv := w.affine_inverse()
	var knees := [w * _sk.get_bone_global_pose(_b["shin.L"]).origin, w * _sk.get_bone_global_pose(_b["shin.R"]).origin]
	var thighs := [w * _sk.get_bone_global_pose(_b["thigh.L"]).origin, w * _sk.get_bone_global_pose(_b["thigh.R"]).origin]
	var floor_y := w.origin.y + 0.05
	for c in _chains:
		var ids: Array[int] = c["ids"]
		var n := ids.size()
		# Animated (stiff) targets: joint heads plus the chain tip.
		var tgt := PackedVector3Array()
		for i in n:
			tgt.append(w * _sk.get_bone_global_pose(ids[i]).origin)
		var last := _sk.get_bone_global_pose(ids[n - 1])
		tgt.append(w * (last.origin + last.basis.y.normalized() * float(c["len"][n - 1])))
		var p: PackedVector3Array = c["p"]
		var v: PackedVector3Array = c["v"]
		if p.is_empty() or p[0].distance_to(tgt[0]) > 2.5:
			p = tgt.duplicate()
			v = tgt.duplicate()
		var gust: float = 0.55 + 0.45 * sin(_time * 1.7 + float(c["phase"])) + 0.3 * sin(_time * 4.3 + float(c["phase"]) * 2.0)
		p[0] = tgt[0]
		v[0] = tgt[0]
		for i in range(1, n + 1):
			var cur := p[i]
			var vel := (cur - v[i]) * 0.94
			var f := float(i) / float(n)
			var acc := Vector3.DOWN * 9.0 + wind * gust * f
			var nx := cur + vel.limit_length(0.35) + acc * dt * dt
			nx = nx.lerp(tgt[i], STIFF * (1.3 - f))
			v[i] = cur
			p[i] = nx
		for it in 3:
			for i in range(1, n + 1):
				var seg: float = c["len"][i - 1]
				p[i] = p[i - 1] + (p[i] - p[i - 1]).normalized() * seg
				for k in 2:
					p[i] = _push_out(p[i], thighs[k], knees[k], THIGH_RADIUS)
				p[i].y = maxf(p[i].y, floor_y)
		c["p"] = p
		c["v"] = v
		for i in n:
			var g := _sk.get_bone_global_pose(ids[i])
			var dir := inv.basis * (p[i + 1] - p[i])
			_rotate_global(ids[i], _arc(g.basis.y, dir, PI))


func _push_out(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var q := Geometry3D.get_closest_point_to_segment(p, a, b)
	var d := p - q
	var l := d.length()
	return p if l >= r or l < 1e-4 else q + d / l * r
