class_name HeroRig
extends Node3D
## Skinned hero: loads the rigged GLB, assigns materials, and drives a layered
## AnimationTree (locomotion -> aim layer -> action one-shots -> life states).
## Archer code only feeds it state; it never affects gameplay.

const RUN_SPEED := 8.0
const WALK_SPEED := 2.0
const LOOPS := ["idle", "aim_hold", "air", "stun", "walk_f", "walk_b", "walk_l", "walk_r", "run_f", "run_b", "run_l", "run_r"]
## What people do with their hands when they speak (tools/characters/story_clips.py). Those with a weapon
## borrow it (manners.res) for the right hand; only to fold them do they put the bow away.
const MANNERS := ["talk", "bless", "raise", "fold"]
## Whose bow, arrows and chariot serve someone who has none of their own.
const LENDS := {"abhimanyu": "arjuna"}
const UPPER := ["spine1", "spine2", "spine3", "neck", "head", "clavicle", "upperarm", "forearm", "hand", "finger"]

var skeleton: Skeleton3D = null
var player: AnimationPlayer = null
var tree: AnimationTree = null
var pose: HeroPoseModifier = null
var materials: Dictionary = {}
var arrow: Node3D = null
var _astra_arrow: Node3D = null
var bow: HeroBow = null

var _move := Vector2.ZERO
var _aim := 0.0
var _air := 0.0
var _draw := 0.0
var _state := "alive"
var _reload_left := 0.0
var _reload_total := 1.25
var _flash := 0.0
var _gesture_hold := 0.0
var _busy := 0.0  # rolling
var manner := ""  # one of MANNERS
var _manners := {}  # name -> how far it is blended in
var laid_down := false  # the bow is out of sight
var _palms := {}
var face: HeroFace = null
var mood := ""  # one of HeroFace.MOODS
var voice: AudioStreamPlayer = null  # what he is saying now
var babbling := false  # he speaks, but there is no recording
var lends_manners := false  # set before setup() where people speak


## Returns false when the hero model is missing so callers can fall back.
func setup(hero: String) -> bool:
	var path := "res://assets/models/%s.glb" % hero
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	var inst := packed.instantiate()
	for n in inst.find_children("*", "Skeleton3D", true, false):
		skeleton = n
	for n in inst.find_children("*", "AnimationPlayer", true, false):
		player = n
	if skeleton == null or player == null:
		inst.free()
		skeleton = null
		player = null
		return false
	add_child(inst)
	materials = HeroMaterials.apply(inst, hero)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).extra_cull_margin = 1.5
	for a in LOOPS + MANNERS + ["sit"]:
		if player.has_animation(a):
			player.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var armed := not player.has_animation("talk")
	if armed and lends_manners:
		player.add_animation_library("m", load("res://assets/models/manners.res"))
	_build_tree(inst)
	pose = HeroPoseModifier.new()
	skeleton.add_child(pose)
	pose.setup(skeleton)
	find_face()
	if not armed:
		return true  # comes without a weapon
	hero = LENDS.get(hero, hero)
	bow = HeroBow.new()
	skeleton.add_child(bow)
	if bow.setup(hero):
		pose.bow = bow
	else:
		push_warning("HeroRig: no bow model for " + hero)
	arrow = arrow_model(hero)
	if arrow:
		arrow.visible = false
		arrow.top_level = true
		add_child(arrow)
		pose.arrow = arrow
	return true


const IN_FLIGHT := {"pashupatastra": 1.9}  # how much larger an astra flies than it lay on the string, if not 1.35


## The arrow of an astra, glowing a little in its colour, or null for those that have none.
static func astra_arrow(id: String) -> Node3D:
	if not ResourceLoader.exists("res://assets/models/arrow_%s.glb" % id):
		return null
	return WarGear.lit("arrow_" + id, VFXSpawner.get_astra_palette(id)["primary"], 0.22)


## For an astra that is drawn on the string, its own arrow lies there.
func _nock(id: String) -> void:
	if _astra_arrow:
		_astra_arrow.queue_free()
		_astra_arrow = null
		pose.arrow = arrow
	if arrow == null or id.is_empty() or not AstraGestures.ALL[id].get("draw", false):
		return
	_astra_arrow = astra_arrow(id)
	if _astra_arrow:
		arrow.visible = false
		_astra_arrow.visible = false
		_astra_arrow.top_level = true
		add_child(_astra_arrow)
		pose.arrow = _astra_arrow


## A hero's own arrow: tip along -Z, nock at z = +0.54.
static func arrow_model(hero: String) -> Node3D:
	var path := "res://assets/models/arrow_%s.glb" % hero
	if not ResourceLoader.exists(path):
		path = "res://assets/models/arrow_arjuna.glb"
	return (load(path) as PackedScene).instantiate() if ResourceLoader.exists(path) else null


func _anim(anim_name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = anim_name
	return a


func _filter(node: AnimationNode, bow_free := false) -> void:
	node.filter_enabled = true
	var ref := player.get_animation("idle")
	for t in ref.get_track_count():
		var p := ref.track_get_path(t)
		var bone := str(p.get_concatenated_subnames())
		for u in UPPER:
			if bone.begins_with(u) and not (bow_free and bone.ends_with(".L")):
				node.set_filter_path(p, true)


func _oneshot(fade_in: float, fade_out: float, upper: bool) -> AnimationNodeOneShot:
	var o := AnimationNodeOneShot.new()
	o.fadein_time = fade_in
	o.fadeout_time = fade_out
	if upper:
		_filter(o)
	return o


func _build_tree(inst: Node) -> void:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace2D.new()
	loco.sync = true
	loco.min_space = Vector2(-1.2, -1.2)
	loco.max_space = Vector2(1.2, 1.2)
	loco.add_blend_point(_anim("idle"), Vector2.ZERO)
	var w := WALK_SPEED / RUN_SPEED
	for d in [["f", Vector2(0, 1)], ["b", Vector2(0, -1)], ["l", Vector2(-1, 0)], ["r", Vector2(1, 0)]]:
		loco.add_blend_point(_anim("walk_" + d[0]), d[1] * w)
		loco.add_blend_point(_anim("run_" + d[0]), d[1])
	bt.add_node("loco", loco)
	bt.add_node("loco_speed", AnimationNodeTimeScale.new())
	bt.connect_node("loco_speed", 0, "loco")
	bt.add_node("air_anim", _anim("air"))
	bt.add_node("air", AnimationNodeBlend2.new())
	bt.connect_node("air", 0, "loco_speed")
	bt.connect_node("air", 1, "air_anim")
	var last := "air"
	# Aim layer: the draw clip is scrubbed by the actual draw ratio.
	bt.add_node("draw_anim", _anim("draw"))
	bt.add_node("draw_seek", AnimationNodeTimeSeek.new())
	bt.connect_node("draw_seek", 0, "draw_anim")
	var aim := AnimationNodeBlend2.new()
	_filter(aim)
	bt.add_node("aim", aim)
	bt.connect_node("aim", 0, last)
	bt.connect_node("aim", 1, "draw_seek")
	last = "aim"
	for spec in [["reload", 0.12, 0.18, true], ["release", 0.02, 0.22, true], ["hit_f", 0.04, 0.18, true], ["hit_b", 0.04, 0.18, true], ["land", 0.05, 0.16, false], ["jump", 0.06, 0.10, false], ["dodge_f", 0.05, 0.12, false], ["dodge_b", 0.05, 0.12, false], ["dodge_l", 0.05, 0.12, false], ["dodge_r", 0.05, 0.12, false]]:
		var n: String = spec[0]
		bt.add_node(n + "_anim", _anim(n))
		bt.add_node(n + "_speed", AnimationNodeTimeScale.new())
		bt.connect_node(n + "_speed", 0, n + "_anim")
		bt.add_node(n, _oneshot(spec[1], spec[2], spec[3]))
		bt.connect_node(n, 0, last)
		bt.connect_node(n, 1, n + "_speed")
		last = n
	var st := AnimationNodeTransition.new()
	st.xfade_time = 0.18
	var poses := ["alive", "stun", "death", "victory"] + (["sit"] if player.has_animation("sit") else [])
	st.input_count = poses.size()
	for i in poses.size():
		st.set_input_name(i, poses[i])
		st.set_input_reset(i, i > 0)
	bt.add_node("state", st)
	bt.connect_node("state", 0, last)
	for i in poses.size() - 1:
		var nm: String = poses[i + 1]
		bt.add_node(nm + "_anim", _anim(nm))
		bt.connect_node("state", i + 1, nm + "_anim")
	last = "state"
	for m: String in MANNERS:
		var clip := m if player.has_animation(m) else "m/" + m
		if player.has_animation(clip):
			var over := AnimationNodeBlend2.new()
			_filter(over, clip != m and m != "fold")
			bt.add_node(m + "_anim", _anim(clip))
			bt.add_node(m, over)
			bt.connect_node(m, 0, last)
			bt.connect_node(m, 1, m + "_anim")
			last = m
			_manners[m] = 0.0
	bt.connect_node("output", 0, last)
	tree = AnimationTree.new()
	tree.tree_root = bt
	inst.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true


func fire(shot: String, speed := 1.0) -> void:
	if tree == null or _state == "death":
		return
	tree.set("parameters/%s_speed/scale" % shot, speed)
	tree.set("parameters/%s/request" % shot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## The hero's own movement for an astra. It leaves him AstraGestures.windup(id) seconds later.
func gesture(id: String) -> void:
	if skeleton == null or _state == "death" or not AstraGestures.ALL.has(id):
		return
	stop("reload")
	_reload_left = 0.0
	pose.gesture = id
	_nock(id)
	pose.gesture_time = 0.0
	_gesture_hold = 1.0


func _run_gesture(delta: float, drawing: bool) -> void:
	if pose.gesture.is_empty():
		return
	var before := pose.gesture_time
	pose.gesture_time += delta
	var t := pose.gesture_time
	var loosed := AstraGestures.windup(pose.gesture)
	if AstraGestures.ALL[pose.gesture].get("draw", false) and before < loosed and t >= loosed:
		pose.loose()
	# A roll, a stun or the next arrow cuts the follow-through short.
	if _state != "alive" or _busy > 0.0 or (drawing and t > loosed + 0.05):
		_gesture_hold = maxf(0.0, _gesture_hold - delta * 9.0)
	var ends := AstraGestures.length(pose.gesture)
	pose.gesture_weight = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(ends - 0.28, ends, t)) * _gesture_hold
	pose.gesture_legs = (1.0 - smoothstep(0.12, 0.5, _move.length())) * (1.0 - _air)
	if t >= ends or _gesture_hold <= 0.0:
		pose.gesture = ""
		pose.gesture_weight = 0.0
		_nock("")


func stop(shot: String) -> void:
	if tree:
		tree.set("parameters/%s/request" % shot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func set_state(s: String) -> void:
	if tree == null or s == _state or _state == "death" and s != "alive":
		return
	_state = s
	tree.set("parameters/state/transition_request", s)


func reload(seconds: float) -> void:
	_reload_left = seconds
	_reload_total = seconds
	fire("reload", 1.25 / maxf(seconds, 0.1))


func release() -> void:
	stop("reload")
	_reload_left = 0.0
	fire("release")
	pose.loose()


func dodge(local_dir: Vector3) -> void:
	var n := "dodge_f"
	if absf(local_dir.x) > absf(local_dir.z):
		n = "dodge_r" if local_dir.x > 0.0 else "dodge_l"
	elif local_dir.z > 0.0:
		n = "dodge_b"
	stop("reload")
	_reload_left = 0.0
	fire(n, 1.45)
	_busy = 0.4


func hit(local_push: Vector3) -> void:
	fire("hit_b" if local_push.z < -0.35 else "hit_f")
	_flash = 1.0


## local_velocity: metres/second in the hero's own space (x right, -z forward).
func update_state(delta: float, local_velocity: Vector3, grounded: bool, drawing: bool, draw_ratio: float, aim_dir_world: Vector3, look_world: Vector3) -> void:
	if tree == null:
		return
	var target := Vector2(local_velocity.x, -local_velocity.z) / RUN_SPEED
	_move = _move.lerp(target, 1.0 - exp(-11.0 * delta))
	var m := _move.limit_length(1.0)
	tree.set("parameters/loco/blend_position", m)
	var walk := WALK_SPEED / RUN_SPEED
	var speed := _move.length()
	tree.set("parameters/loco_speed/scale", clampf(speed / walk, 0.8, 1.0) if speed < walk else clampf(speed / maxf(m.length(), 0.01), 0.9, 1.35))
	_air = move_toward(_air, 0.0 if grounded else 1.0, delta * 7.0)
	tree.set("parameters/air/blend_amount", _air)
	for k: String in _manners:
		var able := _state == "alive" or _state == "stun" or pose.reins > 0.5 and k != "fold"
		_manners[k] = move_toward(_manners[k], 1.0 if manner == k and able and not drawing else 0.0, delta * 1.9)
		tree.set("parameters/%s/blend_amount" % k, smoothstep(0.0, 1.0, _manners[k]))
	if bow and _manners.has("fold"):
		bow.visible = _manners["fold"] < 0.25 and not laid_down and pose.tremble < 0.2  # fear lets it fall
	_aim = move_toward(_aim, 1.0 if drawing else 0.0, delta * (9.0 if drawing else 4.5))
	_draw = lerpf(_draw, draw_ratio if drawing else 0.0, 1.0 - exp(-22.0 * delta))
	tree.set("parameters/aim/blend_amount", smoothstep(0.0, 1.0, _aim))
	tree.set("parameters/draw_seek/seek_request", clampf(_draw, 0.0, 0.985))
	_reload_left = maxf(0.0, _reload_left - delta)
	var rp := 1.0 - _reload_left / _reload_total if _reload_left > 0.0 else 0.0
	pose.aim_weight = smoothstep(0.0, 1.0, _aim) if _state == "alive" else 0.0
	_busy = maxf(0.0, _busy - delta)
	_run_gesture(delta, drawing)
	var pulling: bool = pose.gesture_weight > 0.6 and AstraGestures.ALL[pose.gesture].get("draw", false) and pose.gesture_time < AstraGestures.windup(pose.gesture)
	pose.nocked = (drawing and _aim > 0.55 or pulling) and _state == "alive"
	pose.arrow_in_hand = rp > 0.36
	pose.aim_dir = aim_dir_world
	pose.look_dir = look_world
	pose.look_weight = move_toward(pose.look_weight, 0.85 if _state == "alive" or manner == "fold" else 0.0, delta * 4.0)
	_flash = maxf(0.0, _flash - delta * 6.0)
	for k in HeroMaterials.FLASHING:
		(materials[k] as StandardMaterial3D).emission_energy_multiplier = _flash * 0.6


## Where something lies that this hand holds.
func palm(side: String) -> Vector3:
	if not _palms.has(side):  # only an attachment sees what the pose modifier has done
		var at := BoneAttachment3D.new()
		at.bone_name = "hand." + side
		skeleton.add_child(at)
		var wrist := skeleton.get_bone_global_rest(skeleton.find_bone("hand." + side))
		_palms[side] = [at, wrist.affine_inverse() * wrist.origin.lerp(skeleton.get_bone_global_rest(skeleton.find_bone("finger3_1." + side)).origin, 0.92)]
	return (_palms[side][0] as Node3D).global_transform * (_palms[side][1] as Vector3)


## World position of the astra-charging hand / the bow grip, for effects.
func bone_position(bone: String) -> Vector3:
	var i := skeleton.find_bone(bone) if skeleton else -1
	return global_position + Vector3.UP * 1.4 if i < 0 else skeleton.global_transform * skeleton.get_bone_global_pose(i).origin


func find_face() -> void:
	face = HeroFace.new()
	if not face.setup(skeleton):
		face = null


## The face: lips to the voice, the rest to the mood.
func _process(delta: float) -> void:
	if face == null or not is_visible_in_tree():
		return
	var lips := Vector2.ZERO
	if is_instance_valid(voice) and voice.playing and voice.stream:
		lips = Lips.at(voice.stream.resource_path.get_file().get_basename(), voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())
	elif babbling:
		lips = Lips.babble(Time.get_ticks_msec() / 1000.0)
	face.open = lips.x
	face.wide = lips.y
	if _state == "death":
		face.mood = "grief"
	elif not mood.is_empty():
		face.mood = mood
	else:
		face.mood = "afraid" if pose.tremble > 0.3 else ("angry" if _aim > 0.5 or pose.gesture_weight > 0.5 else ("grief" if _state == "stun" else ""))
	face.update(delta, _state == "death")
