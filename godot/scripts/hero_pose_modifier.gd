class_name HeroPoseModifier
extends SkeletonModifier3D
## Runtime layer on top of the authored clips: aims the torso at the target,
## keeps the gaze on the opponent, bends the bow with the drawn string, places
## the nocked arrow, and simulates cape / sash / dhoti cloth chains.

const SPINE := ["spine1", "spine2", "spine3"]
const CHAINS := [["cape0", 4], ["cape1", 4], ["cape2", 4], ["kacha", 3], ["sash", 3]]

var aim_weight := 0.0
var look_weight := 0.0
var aim_dir := Vector3.FORWARD
var look_dir := Vector3.FORWARD
var nocked := false
var arrow_in_hand := false
var arrow: Node3D = null
var wind := Vector3(0.9, 0.0, 0.5)

var _sk: Skeleton3D
var _b := {}
var _chains: Array = []
var _string_rest := Vector3.ZERO
var _pull := 0.0
var _twang := 99.0
var _twang_amp := 0.0
var _time := 0.0
var _last_usec := 0


func setup(sk: Skeleton3D) -> void:
	_sk = sk
	for i in sk.get_bone_count():
		_b[sk.get_bone_name(i)] = i
	_string_rest = sk.get_bone_rest(_b["string"]).origin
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
		_chains.append({"ids": ids, "len": lens, "cape": (c[0] as String).begins_with("cape"), "p": PackedVector3Array(), "v": PackedVector3Array(), "phase": float(_chains.size()) * 1.3})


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
	_solve_aim(to_local)
	_solve_bow(dt)
	_solve_cloth(dt)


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
	var bow := _sk.get_bone_global_pose(_b["bow"])
	var hook := (_sk.get_bone_global_pose(_b["finger2_2.R"]).origin + _sk.get_bone_global_pose(_b["finger3_2.R"]).origin) * 0.5
	var rest := bow * _string_rest
	var target := rest
	if nocked:
		target = hook
		_pull = clampf((hook - rest).length(), 0.0, 0.75)
		_twang = 99.0
	else:
		_twang += dt
		_pull = 0.0
		if _twang < 0.45:
			var ring := cos(_twang * 95.0) * exp(-_twang * 13.0) * _twang_amp * 0.16
			target = rest + bow.basis.z * ring
			_pull = maxf(0.0, -ring)
	var bend := _pull * 0.30
	var nrm := bow.basis.x.normalized()
	_rotate_global(_b["limb_u"], Quaternion(nrm, -bend))
	_rotate_global(_b["limb_d"], Quaternion(nrm, bend))
	var s := _sk.get_bone_global_pose(_b["string"])
	s.origin = target
	_sk.set_bone_global_pose(_b["string"], s)
	if arrow:
		arrow.visible = nocked or arrow_in_hand
		if arrow.visible:
			var grip := bow.origin + bow.basis.z * 0.02 + bow.basis.y.normalized() * 0.03
			var dir := (grip - target).normalized() if nocked else (_sk.get_bone_global_pose(_b["hand.R"]).basis.y).normalized().lerp(bow.basis.z.normalized(), 0.5).normalized()
			var from := target if nocked else hook
			var w := _sk.global_transform
			var d := (w.basis * dir).normalized()
			var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
			arrow.global_transform = Transform3D(Basis.looking_at(d, up), w * from + d * ARROW_NOCK)


const ARROW_NOCK := 0.54  # arrow.glb origin sits this far ahead of its nock


func _solve_cloth(dt: float) -> void:
	var w := _sk.global_transform
	var inv := w.affine_inverse()
	var hips := w * _sk.get_bone_global_pose(_b["hips"]).origin
	var knees := [w * _sk.get_bone_global_pose(_b["shin.L"]).origin, w * _sk.get_bone_global_pose(_b["shin.R"]).origin]
	var feet := [w * _sk.get_bone_global_pose(_b["foot.L"]).origin, w * _sk.get_bone_global_pose(_b["foot.R"]).origin]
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
		var stiff: float = 0.030 if c["cape"] else 0.070
		var gust: float = 0.55 + 0.45 * sin(_time * 1.7 + float(c["phase"])) + 0.3 * sin(_time * 4.3 + float(c["phase"]) * 2.0)
		p[0] = tgt[0]
		v[0] = tgt[0]
		for i in range(1, n + 1):
			var cur := p[i]
			var vel := (cur - v[i]) * 0.94
			var f := float(i) / float(n)
			var acc := Vector3.DOWN * 9.0 + wind * gust * (2.6 if c["cape"] else 1.0) * f
			var nx := cur + vel.limit_length(0.35) + acc * dt * dt
			nx = nx.lerp(tgt[i], stiff * (1.3 - f))
			v[i] = cur
			p[i] = nx
		for it in 3:
			for i in range(1, n + 1):
				var seg: float = c["len"][i - 1]
				p[i] = p[i - 1] + (p[i] - p[i - 1]).normalized() * seg
				if c["cape"]:
					for k in 2:
						p[i] = _push_out(p[i], thighs[k], knees[k], 0.17)
						p[i] = _push_out(p[i], knees[k], feet[k], 0.15)
					p[i] = _push_out(p[i], hips, hips + Vector3.UP * 0.35, 0.23)
				else:
					for k in 2:
						p[i] = _push_out(p[i], thighs[k], knees[k], 0.115)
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
