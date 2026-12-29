class_name WarChariot
extends Node3D
## A hero's own chariot. Parked at the edge of the fight, the standard flies, the horses breathe, toss
## their heads and flick their tails. In the battles of the story the hero stands on it (`take`), his
## charioteer holds the reins, and `steer` turns the horses where he wants to go. Forward is +Z.

const RADIUS := 3.1  # fighters are kept this far from `centre()`

var _banner: MeshInstance3D = null
var _flutter := -1
var _horses: Array = []
var _t := 0.0

const TURN := 2.7  # radians a second
const PULL := 15.0  # how fast it gathers speed
const STRIDE := 4.6  # metres in one gallop leap
const EDGE := 30.0  # here the driver starts to turn along the edge of the field
## Bone, how far into the leap this leg is, fore or hind.
const LEGS := [["Hind_L", 0.0, false], ["Hind_R", 0.14, false], ["Fore_L", 0.50, true], ["Fore_R", 0.64, true]]

var deck := 1.03  # height of the floor the warrior stands on
var speed := 0.0
var stuck := false  # the earth has taken the wheel
var driver: HeroRig = null
var holder: HeroRig = null  # in whose hands the reins are; nobody: they hang over the rail
var _straps: ImmediateMesh = null
var _stand := Vector3(0, 1.03, -0.31)  # where the warrior stands
var _wheels: Array = []
var _gait := 0.0
var _lean := 0.0
var _sunk := 0.0
var _pressed := 0.0
var _dust: CPUParticles3D = null
var _hooves: AudioStreamPlayer3D = null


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
		for leg: Array in LEGS:
			for part in ["Upper", "Cannon", "Pastern"]:
				var id: String = leg[0] + "_" + part
				var i := sk.find_bone(id)
				h[id] = i
				# A bend about the horse's own left-right axis, seen from the parent bone.
				h[id + "_axis"] = sk.get_bone_global_rest(sk.get_bone_parent(i)).basis.orthonormalized().inverse() * Vector3.RIGHT if i >= 0 else Vector3.RIGHT
		h["root"] = sk.find_bone("EquineRoot")
		_horses.append(h)
	for n in find_children("Wheel_*", "MeshInstance3D", true, false):
		_wheels.append(n)
	var spot := find_child("Warrior", true, false) as Node3D
	if spot:
		_stand = global_transform.affine_inverse() * spot.global_transform.origin if is_inside_tree() else spot.position
		deck = _stand.y
	_t = randf() * 10.0
	_straps = ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _straps
	mi.custom_aabb = AABB(Vector3(-1.2, 1.0, 0.5), Vector3(2.4, 1.6, 3.8))
	mi.material_override = _leather()
	add_child(mi)
	return true


static func _leather() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.17, 0.08)
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The four reins, from each side of each horse's bit to the hands that hold them.
func _draw_reins() -> void:
	_straps.clear_surfaces()
	_straps.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var inv := global_transform.affine_inverse()
	for k in _horses.size():
		var sk: Skeleton3D = _horses[k]["sk"]
		var head: int = _horses[k]["Head"]
		var moved := inv * sk.global_transform * sk.get_bone_global_pose(head) * sk.get_bone_global_rest(head).affine_inverse() * sk.global_transform.affine_inverse() * global_transform if head >= 0 else Transform3D()
		var out := 1.0 if k == 0 else -1.0
		for x: float in [0.47, 0.66]:
			var bit := moved * Vector3(out * x, 1.79, 4.03)
			var end := Vector3(out * 0.34, 1.67, 0.86)
			if holder and is_instance_valid(holder) and holder.pose.reins > 0.05:
				var hand := "R" if out < 0.0 and holder.pose.reins_right > 0.5 else "L"
				end = end.lerp(inv * holder.palm(hand) + Vector3(0, 0, 0.012 * (x - 0.56) * 10.0), smoothstep(0.0, 1.0, holder.pose.reins))
			var sag := 0.20 - 0.08 * sin(_gait * TAU) * clampf(speed / 6.0, 0.0, 1.0)
			var was := end
			for i in range(1, 13):
				var t := i / 12.0
				var p := end.lerp(bit, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
				for side: Vector3 in [Vector3(0.0, 0.011, 0.0), Vector3(0.007, 0.0, 0.0)]:
					var n := side.cross(p - was).normalized()
					for q: Vector3 in [was - side, was + side, p + side, was - side, p + side, p - side]:
						_straps.surface_set_normal(n)
						_straps.surface_add_vertex(q)
				was = p
	_straps.surface_end()


## Puts a charioteer on the seat, with the reins in his hands.
func take(charioteer: String) -> void:
	driver = HeroRig.new()
	add_child(driver)
	if not driver.setup(charioteer):
		driver.queue_free()
		driver = null
	else:
		driver.position = SEAT + Vector3(0, deck - 1.03, 0)
		driver.rotation.y = PI
		driver.set_state("sit")
		driver.pose.reins = 1.0
		holder = driver
	harness()


## Makes the team ready to run: dust, hoofbeats.
func harness() -> void:
	if _dust:
		return
	_dust = CPUParticles3D.new()
	_dust.amount = 26
	_dust.lifetime = 1.3
	_dust.local_coords = false
	_dust.position = Vector3(0, 0.15, -0.4)
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(1.1, 0.05, 0.5)
	_dust.direction = Vector3(0, 1, -0.6)
	_dust.spread = 40.0
	_dust.gravity = Vector3(0, 0.25, 0)
	_dust.initial_velocity_min = 0.5
	_dust.initial_velocity_max = 1.5
	_dust.scale_amount_min = 0.7
	_dust.scale_amount_max = 1.7
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	_dust.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.72, 0.58, 0.42, 0.34))
	fade.set_color(1, Color(0.72, 0.58, 0.42, 0.0))
	_dust.color_ramp = fade
	_dust.mesh = puff()
	_dust.emitting = false
	add_child(_dust)
	var beat := "res://assets/audio/sfx/hooves_loop.wav"
	if ResourceLoader.exists(beat):
		_hooves = AudioStreamPlayer3D.new()
		var s := (load(beat) as AudioStreamWAV).duplicate() as AudioStreamWAV
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		_hooves.stream = s
		_hooves.unit_size = 9.0
		_hooves.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		_hooves.position = Vector3(0, 0.4, 2.5)
		add_child(_hooves)


static func puff() -> QuadMesh:
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	mat.albedo_texture = soft
	quad.material = mat
	return quad


const SEAT := Vector3(0, 1.10, 0.66)


## Turns the horses towards `want` (length 0 to 1) and returns the velocity of the whole team.
func steer(delta: float, at: Vector3, want: Vector3, top: float, other: Vector3 = Vector3.INF) -> Vector3:
	if stuck:
		speed = move_toward(speed, 0.0, 30.0 * delta)
		return global_transform.basis.z * speed
	want.y = 0.0
	at.y = 0.0
	var ahead := global_transform.basis.z
	if want.length() > 0.05:
		want = _round(want, at.normalized(), smoothstep(EDGE - 5.0, EDGE + 2.0, at.length()), ahead)
		if other != Vector3.INF:
			var to := Vector3(other.x - at.x, 0, other.z - at.z)
			want = _round(want, to.normalized(), 1.0 - smoothstep(7.5, 11.0, to.length()), ahead)
		var off := wrapf(atan2(want.x, want.z) - rotation.y, -PI, PI)
		var turn := clampf(off * 6.0, -TURN, TURN)
		rotation.y += turn * delta
		_lean = lerpf(_lean, turn * speed * 0.0022, 1.0 - exp(-6.0 * delta))
		speed = move_toward(speed, top * want.length() * maxf(0.4, cos(off)), PULL * delta)
	else:
		speed = move_toward(speed, 0.0, PULL * delta)
		_lean = lerpf(_lean, 0.0, 1.0 - exp(-6.0 * delta))
	return global_transform.basis.z * speed


## Bends a wish that runs into something (`into`, 0 to 1 how near) so that it goes past it.
func _round(want: Vector3, towards: Vector3, into: float, ahead: Vector3) -> Vector3:
	var push := want.dot(towards)
	if into <= 0.0 or push <= 0.0:
		return want
	var side := Vector3(-towards.z, 0, towards.x)
	if side.dot(want + ahead * 0.5) < 0.0:
		side = -side
	var past := (side - towards * 0.25).normalized() * want.length()
	return want.lerp(past, into)


## A sudden spurt out of an arrow's way, as near to `dir` as the horses can jump.
func spurt(dir: Vector3) -> Vector3:
	var off := wrapf(atan2(dir.x, dir.z) - rotation.y, -PI, PI)
	if absf(off) > PI * 0.6:
		off = signf(off) * (PI - absf(off))  # backwards is not to be had: jump aside
	rotation.y += clampf(off, -0.55, 0.55)
	return global_transform.basis.z


## Keeps the floor under the warrior's feet.
func carry(rider: Vector3) -> void:
	var back := Basis(Vector3.UP, rotation.y) * Vector3(_stand.x, 0, _stand.z)
	global_position = Vector3(rider.x - back.x, global_position.y, rider.z - back.z)


## Krishna presses it into the ground, and the arrow passes over.
func press() -> void:
	_pressed = 1.6


func _roll(delta: float) -> void:
	_sunk = move_toward(_sunk, 1.0 if stuck else 0.0, delta * 1.4)
	_gait += speed * delta / STRIDE
	var go := clampf(speed / 9.0, 0.0, 1.0)
	for w: Node3D in _wheels:
		w.rotate_object_local(Vector3.RIGHT, speed * delta / 0.86)
	rotation.z = _lean + 0.10 * _sunk + 0.008 * go * sin(_t * 13.0)
	rotation.x = 0.010 * go * sin(_t * 17.0) - 0.05 * _sunk
	_pressed = maxf(0.0, _pressed - delta)
	position.y = -0.22 * _sunk - 0.42 * smoothstep(0.0, 0.5, _pressed) * smoothstep(1.6, 1.45, _pressed)
	for h in _horses:
		var sk: Skeleton3D = h["sk"]
		var beat: float = _gait + float(h["phase"]) * 0.06
		for leg: Array in LEGS:
			var a := (beat + float(leg[1])) * TAU
			var swing := sin(a)
			var lift := maxf(0.0, cos(a))  # on its way forward
			var fore: bool = leg[2]
			_bend(h, leg[0] + "_Upper", (swing * (0.62 if fore else 0.55) - 0.10) * go)
			_bend(h, leg[0] + "_Cannon", (lift * (1.25 if fore else 0.95)) * go)
			_bend(h, leg[0] + "_Pastern", (lift * 0.6 - maxf(0.0, -swing) * 0.2) * go)
		var r: int = h["root"]
		if r >= 0:
			sk.set_bone_pose_position(r, sk.get_bone_rest(r).origin + Vector3(0, 0.07 * go * (0.5 + 0.5 * sin(beat * TAU + 1.0)), 0))
			sk.set_bone_pose_rotation(r, Quaternion(Vector3.RIGHT, 0.055 * go * sin(beat * TAU)) * sk.get_bone_rest(r).basis.get_rotation_quaternion())
	if _dust:
		_dust.emitting = speed > 2.5
	if _hooves and _hooves.is_inside_tree():
		if speed > 0.8 and not _hooves.playing:
			_hooves.play(randf())
		elif speed <= 0.8 and _hooves.playing:
			_hooves.stop()
		_hooves.volume_db = lerpf(-26.0, -9.0, go)
		_hooves.pitch_scale = clampf(speed / 10.0, 0.6, 1.25)
	if driver:
		driver.pose.reins_pull = 0.5 + 0.5 * sin(_gait * TAU)
		driver.update_state(delta, Vector3.ZERO, true, false, 0.0, global_transform.basis.z, global_transform.basis.z)


func _bend(h: Dictionary, bone: String, angle: float) -> void:
	var i: int = h[bone]
	if i >= 0:
		var sk: Skeleton3D = h["sk"]
		sk.set_bone_pose_rotation(i, Quaternion((h[bone + "_axis"] as Vector3).normalized(), angle) * sk.get_bone_rest(i).basis.get_rotation_quaternion())


## Middle of chariot and team, on the ground.
func centre() -> Vector3:
	return global_transform * Vector3(0, 0, 1.6)


func _process(delta: float) -> void:
	_t += delta
	if _dust:
		_roll(delta)
	if _straps and is_visible_in_tree():
		_draw_reins()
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
