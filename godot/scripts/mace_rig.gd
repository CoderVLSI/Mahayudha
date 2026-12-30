class_name MaceRig
extends HeroRig
## Skinned melee hero: same body pipeline as HeroRig, with the mace clip set.
## The mace rides in the right fist; the clips keep the left hand on its shaft.

const MACE_LOOPS := ["m_idle", "block", "air", "stun", "m_walk_f", "m_walk_b", "m_walk_l", "m_walk_r", "m_run_f", "m_run_b", "m_run_l", "m_run_r"]
const MACE_RUN := 6.5
const GRIP_TILT := deg_to_rad(32.0)  # must match TILT in tools/characters/mace_clips.py
## name, fade in, fade out
const ACTIONS := [["land", 0.05, 0.16], ["m_hit_l", 0.03, 0.14], ["m_hit_r", 0.03, 0.14], ["block_hit", 0.02, 0.12], ["parry", 0.03, 0.14],
	["light1", 0.07, 0.16], ["light2", 0.07, 0.16], ["light3", 0.07, 0.18], ["heavy", 0.09, 0.2], ["leap", 0.07, 0.2], ["quake", 0.1, 0.22], ["vajra", 0.1, 0.2],
	["dodge_f", 0.05, 0.12], ["dodge_b", 0.05, 0.12], ["dodge_l", 0.05, 0.12], ["dodge_r", 0.05, 0.12], ["stagger", 0.04, 0.18]]

var mace: Node3D = null
var head_height := 0.7
var current := ""

var _block := 0.0
var aura := false  # diamond body: skin and armour glow
var _glow := 0.0


func setup(hero: String) -> bool:
	var path := "res://assets/models/%s.glb" % hero
	if not ResourceLoader.exists(path):
		return false
	var inst := (load(path) as PackedScene).instantiate()
	for n in inst.find_children("*", "Skeleton3D", true, false):
		skeleton = n
	for n in inst.find_children("*", "AnimationPlayer", true, false):
		player = n
	add_child(inst)
	materials = HeroMaterials.apply(inst, hero)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).extra_cull_margin = 1.5
	for a in MACE_LOOPS:
		player.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_build_tree(inst)
	# The game advances the tree itself, so hit-stop can freeze a fighter.
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	pose = HeroPoseModifier.new()
	skeleton.add_child(pose)
	pose.setup(skeleton)
	find_face()
	_attach_mace(hero)
	return true


func _attach_mace(hero: String) -> void:
	var path := "res://assets/models/mace_%s.glb" % hero
	if not ResourceLoader.exists(path):
		return
	mace = (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in mace.find_children("*", "MeshInstance3D", true, false):
		if m.mesh.surface_get_material(0).resource_name == "painted":
			m.set_surface_override_material(0, WarGear.paint())
	var centre := mace.find_child("HeadCentre", true, false) as Node3D
	if centre:
		head_height = centre.position.y
	var hand := skeleton.find_bone("hand.R")
	var at := BoneAttachment3D.new()
	at.bone_name = "hand.R"
	skeleton.add_child(at)
	at.add_child(mace)
	# Hand frame from the rest pose: fingers, index side, out of the palm.
	var rest := func(b: String) -> Vector3: return skeleton.get_bone_global_rest(skeleton.find_bone(b)).origin
	var wrist: Vector3 = rest.call("hand.R")
	var fingers: Vector3 = (rest.call("finger3_1.R") - wrist).normalized()
	var across: Vector3 = rest.call("finger2_1.R") - rest.call("finger5_1.R")
	across = (across - fingers * across.dot(fingers)).normalized()
	var back := fingers.cross(across)
	var grip: Vector3 = wrist + (rest.call("finger3_1.R") - wrist) * 0.92 - back * 0.036
	var shaft := across * cos(GRIP_TILT) + fingers * sin(GRIP_TILT)
	var side := shaft.cross(back).normalized()
	mace.transform = skeleton.get_bone_global_rest(hand).affine_inverse() * Transform3D(Basis(side, shaft, side.cross(shaft)), grip)


func _build_tree(inst: Node) -> void:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace2D.new()
	loco.sync = true
	loco.min_space = Vector2(-1.2, -1.2)
	loco.max_space = Vector2(1.2, 1.2)
	loco.add_blend_point(_anim("m_idle"), Vector2.ZERO)
	for d in [["f", Vector2(0, 1)], ["b", Vector2(0, -1)], ["l", Vector2(-1, 0)], ["r", Vector2(1, 0)]]:
		loco.add_blend_point(_anim("m_walk_" + d[0]), d[1] * WALK_SPEED / MACE_RUN)
		loco.add_blend_point(_anim("m_run_" + d[0]), d[1])
	bt.add_node("loco", loco)
	bt.add_node("loco_speed", AnimationNodeTimeScale.new())
	bt.connect_node("loco_speed", 0, "loco")
	bt.add_node("block_anim", _anim("block"))
	var bl := AnimationNodeBlend2.new()
	_filter_from("m_idle", bl)
	bt.add_node("block", bl)
	bt.connect_node("block", 0, "loco_speed")
	bt.connect_node("block", 1, "block_anim")
	var last := "block"
	for spec in ACTIONS:
		var n: String = spec[0]
		bt.add_node(n + "_anim", _anim(n))
		bt.add_node(n + "_speed", AnimationNodeTimeScale.new())
		bt.connect_node(n + "_speed", 0, n + "_anim")
		bt.add_node(n, _oneshot(spec[1], spec[2], false))
		bt.connect_node(n, 0, last)
		bt.connect_node(n, 1, n + "_speed")
		last = n
	var st := AnimationNodeTransition.new()
	st.xfade_time = 0.18
	st.input_count = 4
	for i in 4:
		st.set_input_name(i, ["alive", "stun", "death", "victory"][i])
		st.set_input_reset(i, i > 0)
	bt.add_node("state", st)
	bt.connect_node("state", 0, last)
	for i in 3:
		var nm: String = ["stun", "death", "victory"][i]
		bt.add_node(nm + "_anim", _anim(nm))
		bt.connect_node("state", i + 1, nm + "_anim")
	bt.connect_node("output", 0, "state")
	tree = AnimationTree.new()
	tree.tree_root = bt
	inst.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.active = true


func _filter_from(clip: String, node: AnimationNode) -> void:
	node.filter_enabled = true
	var ref := player.get_animation(clip)
	for t in ref.get_track_count():
		var p := ref.track_get_path(t)
		for u in UPPER:
			if str(p.get_concatenated_subnames()).begins_with(u):
				node.set_filter_path(p, true)


## Play one action, cutting short whichever was running.
func act(n: String, speed := 1.0) -> void:
	if _state == "death":
		return
	if not current.is_empty() and current != n:
		stop(current)
	current = n
	fire(n, speed)


func flash(strength := 1.0) -> void:
	_flash = strength


func dodge_dir(local_dir: Vector3) -> void:
	var n := "dodge_f"
	if absf(local_dir.x) > absf(local_dir.z):
		n = "dodge_r" if local_dir.x > 0.0 else "dodge_l"
	elif local_dir.z > 0.0:
		n = "dodge_b"
	act(n, 1.35)


## local_velocity: metres/second in the hero's own space (x right, -z forward).
func advance(delta: float, local_velocity: Vector3, blocking: bool, look_world: Vector3) -> void:
	_move = _move.lerp(Vector2(local_velocity.x, -local_velocity.z) / MACE_RUN, 1.0 - exp(-11.0 * delta))
	var m := _move.limit_length(1.0)
	tree.set("parameters/loco/blend_position", m)
	var walk := WALK_SPEED / MACE_RUN
	var speed := _move.length()
	tree.set("parameters/loco_speed/scale", clampf(speed / walk, 0.8, 1.0) if speed < walk else clampf(speed / maxf(m.length(), 0.01), 0.9, 1.35))
	_block = move_toward(_block, 1.0 if blocking else 0.0, delta * 10.0)
	tree.set("parameters/block/blend_amount", smoothstep(0.0, 1.0, _block))
	pose.look_dir = look_world
	pose.look_weight = move_toward(pose.look_weight, 0.5 if _state == "alive" else 0.0, delta * 4.0)
	_flash = maxf(0.0, _flash - delta * 6.0)
	_glow = move_toward(_glow, 1.0 if aura else 0.0, delta * 3.0)
	for k in HeroMaterials.FLASHING:
		var mat := materials[k] as StandardMaterial3D
		mat.emission = Color(1.0, 0.32, 0.18).lerp(Color(1.0, 0.78, 0.35), _glow)
		mat.emission_energy_multiplier = _flash * 0.22 + _glow * (0.20 + 0.07 * sin(Time.get_ticks_msec() * 0.008))
	tree.advance(delta)


func mace_head() -> Vector3:
	return mace.global_transform * Vector3(0, head_height, 0) if mace else global_position + Vector3.UP


## The mace falls out of the hand and lies on the ground.
func drop_mace() -> void:
	if mace == null:
		return
	var from := mace.global_transform
	mace.get_parent().remove_child(mace)
	mace.top_level = true
	add_child(mace)
	mace.global_transform = from
	var flat := Basis.looking_at(Vector3(from.basis.y.x, 0.0, from.basis.y.z).normalized() + Vector3(0.001, 0, 0), Vector3.UP) * Basis(Vector3.RIGHT, -PI / 2.0)
	var lie := Transform3D(flat, Vector3(from.origin.x, global_position.y + 0.13, from.origin.z))
	var tw := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mace, "global_transform", lie, 0.42)
