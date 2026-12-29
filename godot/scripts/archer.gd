class_name MahayudhaArcher
extends CharacterBody3D
## Heroic 3D Mahabharata archer supporting Player, AI, and Remote Multiplayer modes.
## Handles movement, bow draw/fire, 12-arrow quiver reload, dodge roll, 5 Astra slots,
## status effects (burn, poison, slow, stun), and procedural fallback warrior meshes.

signal stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, quiver: int, max_quiver: int)
signal astra_cooldown_changed(slot_index: int, remaining: float, total: float)
signal astra_cast(caster_name: String, astra_id: String, astra_name: String, origin: Vector3, target_pos: Vector3)
signal fired_arrow(origin: Vector3, direction: Vector3, power: float, astra_id: String)
signal took_damage(amount: float, new_hp: float, source_astra_id: String)
signal defeated(archer: Node)
signal evaded(archer: Node)
signal perfect_shot(archer: Node)
signal astra_loosed(archer: Node, astra_id: String)
signal astra_refused(slot_index: int, reason: String)
signal draw_state_changed(is_drawing: bool, draw_ratio: float)

const ProjectileScript = preload("res://scripts/projectile.gd")

const ARENA_RADIUS: float = 34.0
const GRAVITY: float = 22.0
const JUMP_SPEED: float = 8.4
const DODGE_SPEED: float = 17.5
const DODGE_DURATION: float = 0.28
const DODGE_COOLDOWN: float = 1.35
const CHARIOT_SPEED := 1.35  # horses against feet
const RELOAD_TIME: float = 1.25
const MAX_DRAW_TIME: float = 0.95
const ARROW_GRAVITY: float = 7.0
const PERFECT_WINDOW: float = 0.32
const STUN_IMMUNITY: float = 2.6
const NETWORK_SEND_INTERVAL: float = 0.066  # ~15 Hz

@export var character_id: String = "arjuna"
@export var display_name: String = "Arjuna"
@export var is_player: bool = true
@export var is_ai: bool = false
@export var is_remote: bool = false

var opponent_node: Node3D = null
var projectile_parent: Node3D = null
var vfx_spawner: Node = null
var camera_node: Camera3D = null
var equipped_astras: Array[String] = []
var match_active: bool = false

# Character combat stats
var char_data: Dictionary = {}
var mount: WarChariot = null  # the chariot he fights from; none, and he is on foot
var floor_y := 0.0  # height of what he stands on
var max_hp: float = 1000.0
var hp: float = 1000.0
var max_energy: float = 100.0
var energy: float = 100.0
var energy_regen: float = 8.5
var move_speed: float = 8.2
var base_damage: float = 78.0
var draw_speed: float = 1.1
var crit_chance: float = 0.2
var crit_mult: float = 1.55
var defense: float = 0.12
var cooldown_mult: float = 1.0
var accuracy: float = 0.96
var max_quiver: int = 12
var quiver: int = 12

# Combat state
var is_dead: bool = false
var yields := false  # beaten, he staggers but lives
var might := 1.0  # how hard his blows land; the early days of the war are kinder
var is_drawing: bool = false
var draw_time: float = 0.0
var is_reloading: bool = false
var reload_timer: float = 0.0
var shoot_cooldown: float = 0.0
var fire_held: bool = false
var full_draw_time: float = 0.0
var stun_immunity: float = 0.0
var astra_uses: Dictionary = {}
var aim_target: Node3D = null
var stats := {"fired": 0, "hit": 0, "perfect": 0, "evaded": 0, "headshots": 0, "damage": 0.0}
var is_dodging: bool = false
var dodge_timer: float = 0.0
var dodge_cooldown: float = 0.0
var dodge_dir: Vector3 = Vector3.ZERO
var astra_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var astra_max_cooldowns: Array[float] = [7.0, 6.5, 8.0, 9.0, 16.0]

# Status effects
var burn_dps: float = 0.0
var burn_timer: float = 0.0
var poison_dps: float = 0.0
var poison_timer: float = 0.0
var slow_factor: float = 1.0
var slow_timer: float = 0.0
var stun_timer: float = 0.0
var shield_break_timer: float = 0.0
var knockback_vel: Vector3 = Vector3.ZERO

# AI state
var _ai_decision_timer: float = 0.0
var _ai_strafe_dir: float = 1.0
var _ai_draw_target: float = 0.5
var _ai_astra_delay: float = 2.6
var _ai_dodge_cooldown: float = 0.0
var ai_skill: float = 0.45  # 0 sparring partner, 1 merciless
var _ai_error: Vector3 = Vector3.ZERO  # how far off this shot is, in metres

# Remote interpolation state
var _remote_target_pos: Vector3 = Vector3.ZERO
var _remote_target_rot_y: float = 0.0
var _net_send_timer: float = 0.0

# Touch input & crosshair aim state
var touch_move_vec: Vector2 = Vector2.ZERO
var touch_aim_yaw: float = 0.0
var has_custom_aim: bool = false
var aim_world_point: Vector3 = Vector3.ZERO
var aim_assist_lead: float = 0.45
var aim_pitch_rad: float = 0.0
var last_hit_was_crit: bool = false
var last_hit_was_headshot: bool = false
var _stride: float = 0.0

# Procedural combat animation state
var _anim_time: float = 0.0
var _stride_phase: float = 0.0
var _step_puff_timer: float = 0.0
## An early press is remembered this long and obeyed as soon as it can be.
const INPUT_BUFFER: float = 0.45
var aiming_slot: int = -1  # astra held down and being aimed
var aim_time: float = 0.0
var _aim_by_key: bool = false
var _queued_slot: int = -1
var _queued_cast: float = 0.0
var _queued_dodge: float = 0.0
var _recoil_timer: float = 0.0
var _hit_flinch_timer: float = 0.0
var _hit_flinch_dir: Vector3 = Vector3.BACK
var _astra_pose_timer: float = 0.0
var _land_squash_timer: float = 0.0
var _air_time: float = 0.0
var _was_on_floor: bool = true
var _defeat_progress: float = 0.0
var _dodge_roll_progress: float = 0.0
var _dodge_roll_local_axis: Vector3 = Vector3.RIGHT

# Visual nodes
var _model_root: Node3D = null
var _rig: HeroRig = null
var _remote_draw: float = 0.0
var _bow_pivot: Node3D = null
var _aura_light: OmniLight3D = null
var _footstep_particles: CPUParticles3D = null
var _hit_flash_timer: float = 0.0
var _stats_emit_timer: float = 0.0


func configure(p_char_id: String, p_name: String, p_is_player: bool, p_is_ai: bool, p_is_remote: bool, p_astras: Array, p_game_state: Node = null) -> void:
	character_id = p_char_id
	display_name = p_name
	is_player = p_is_player
	is_ai = p_is_ai
	is_remote = p_is_remote
	equipped_astras.clear()
	for a in p_astras:
		equipped_astras.append(str(a))
	while equipped_astras.size() < 5:
		equipped_astras.append("agneyastra")

	var gs: Node = p_game_state if p_game_state != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
	if gs and gs.has_method("get_character"):
		char_data = gs.get_character(character_id)
		max_hp = float(char_data.get("max_hp", 1000.0))
		max_energy = float(char_data.get("max_energy", 100.0))
		energy_regen = float(char_data.get("energy_regen", 8.5))
		move_speed = float(char_data.get("move_speed", 8.2))
		base_damage = float(char_data.get("damage", 78.0))
		draw_speed = float(char_data.get("draw_speed", 1.1))
		crit_chance = float(char_data.get("crit_chance", 0.2))
		crit_mult = float(char_data.get("crit_mult", 1.55))
		defense = float(char_data.get("defense", 0.12))
		cooldown_mult = float(char_data.get("cooldown_mult", 1.0))
		accuracy = float(char_data.get("accuracy", 0.96))

	hp = max_hp
	energy = max_energy
	quiver = max_quiver
	is_dead = false
	astra_uses.clear()
	astra_cooldowns = [0.0, 0.0, 0.0, 0.0, 0.0]
	for i in range(5):
		if gs and gs.has_method("get_astra"):
			var ad: Dictionary = gs.get_astra(equipped_astras[i])
			astra_max_cooldowns[i] = max(1.0, float(ad.get("cooldown", 7.0)) * cooldown_mult)


func _ready() -> void:
	add_to_group("archers")
	collision_layer = 1 if is_player else 2
	collision_mask = 1 | 2 | 4

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 1.05, 0)
	add_child(col)

	_model_root = Node3D.new()
	_model_root.name = "ModelRoot"
	add_child(_model_root)
	_build_character_visual()

	_remote_target_pos = global_position
	_remote_target_rot_y = rotation.y
	_emit_stats()


func _build_character_visual() -> void:
	var primary: Color = char_data.get("primary_color", Color(0.18, 0.38, 0.80))
	var accent: Color = char_data.get("accent_color", Color(0.95, 0.76, 0.24))

	var rig := HeroRig.new()
	rig.name = "HeroRig"
	_model_root.add_child(rig)
	var loaded_glb := rig.setup(character_id)
	if loaded_glb:
		_rig = rig
	else:
		rig.queue_free()

	if not loaded_glb:
		# Stylized procedural Mahabharata warrior fallback
		var armor_mat := StandardMaterial3D.new()
		armor_mat.albedo_color = primary
		armor_mat.metallic = 0.35
		armor_mat.roughness = 0.42

		var gold_mat := StandardMaterial3D.new()
		gold_mat.albedo_color = accent
		gold_mat.metallic = 0.85
		gold_mat.roughness = 0.24
		gold_mat.emission_enabled = true
		gold_mat.emission = accent
		gold_mat.emission_energy_multiplier = 0.25

		var skin_mat := StandardMaterial3D.new()
		skin_mat.albedo_color = Color(0.76, 0.56, 0.42)
		skin_mat.roughness = 0.65

		# Legs / dhoti base
		var legs := MeshInstance3D.new()
		var leg_cyl := CylinderMesh.new()
		leg_cyl.top_radius = 0.28
		leg_cyl.bottom_radius = 0.38
		leg_cyl.height = 0.95
		legs.mesh = leg_cyl
		legs.position = Vector3(0, 0.48, 0)
		legs.material_override = armor_mat
		_model_root.add_child(legs)

		# Torso
		var torso := MeshInstance3D.new()
		var t_mesh := CapsuleMesh.new()
		t_mesh.radius = 0.32
		t_mesh.height = 0.92
		torso.mesh = t_mesh
		torso.position = Vector3(0, 1.25, 0)
		torso.material_override = armor_mat
		_model_root.add_child(torso)

		# Shoulder kavach pauldrons
		for side in [-1.0, 1.0]:
			var sh := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.20
			sm.height = 0.32
			sh.mesh = sm
			sh.position = Vector3(side * 0.40, 1.48, 0.0)
			sh.material_override = gold_mat
			_model_root.add_child(sh)

		# Head
		var head := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.21
		hm.height = 0.42
		head.mesh = hm
		head.position = Vector3(0, 1.85, 0)
		head.material_override = skin_mat
		_model_root.add_child(head)

		# Ornate crown / mukut
		var crown := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.20
		cm.height = 0.42
		crown.mesh = cm
		crown.position = Vector3(0, 2.20, 0)
		crown.material_override = gold_mat
		_model_root.add_child(crown)

		# Cape / angavastra
		var cape := MeshInstance3D.new()
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(0.62, 1.12, 0.06)
		cape.mesh = cap_box
		cape.position = Vector3(0, 1.10, 0.32)
		cape.rotation_degrees = Vector3(12, 0, 0)
		var cape_mat := StandardMaterial3D.new()
		cape_mat.albedo_color = primary.darkened(0.22)
		cape_mat.roughness = 0.78
		cape.material_override = cape_mat
		_model_root.add_child(cape)

		# Quiver on back
		var quiv := MeshInstance3D.new()
		var qm := CylinderMesh.new()
		qm.top_radius = 0.11
		qm.bottom_radius = 0.09
		qm.height = 0.68
		quiv.mesh = qm
		quiv.position = Vector3(-0.22, 1.38, 0.26)
		quiv.rotation_degrees = Vector3(15, 0, -24)
		quiv.material_override = gold_mat
		_model_root.add_child(quiv)

		# Held greatbow
		_bow_pivot = Node3D.new()
		_bow_pivot.position = Vector3(0.42, 1.36, -0.45)
		var bow := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.56
		torus.outer_radius = 0.64
		bow.mesh = torus
		bow.scale = Vector3(0.32, 1.0, 0.95)
		bow.rotation_degrees = Vector3(0, 90, 0)
		bow.material_override = gold_mat
		_bow_pivot.add_child(bow)
		_model_root.add_child(_bow_pivot)

	# Grounded hero ring for instant readability
	var ring := MeshInstance3D.new()
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 0.72
	rmesh.outer_radius = 0.88
	ring.mesh = rmesh
	ring.position = Vector3(0, 0.06, 0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = accent if is_player else Color(0.92, 0.24, 0.20)
	rmat.emission_enabled = true
	rmat.emission = rmat.albedo_color
	rmat.emission_energy_multiplier = 0.35
	ring.material_override = rmat
	ring.name = "FootRing"
	add_child(ring)

	# Subtle hero glow (kept low for mobile gl_compatibility)
	_aura_light = OmniLight3D.new()
	_aura_light.position = Vector3(0, 1.6, -0.3)
	_aura_light.light_color = accent
	_aura_light.light_energy = 0.42
	_aura_light.omni_range = 3.8
	_aura_light.shadow_enabled = false
	add_child(_aura_light)

	# Subtle dusty footstep puffs while running/strafing on Kurukshetra dirt
	_footstep_particles = CPUParticles3D.new()
	_footstep_particles.name = "FootstepDust"
	_footstep_particles.emitting = false
	_footstep_particles.one_shot = false
	_footstep_particles.amount = 10
	_footstep_particles.lifetime = 0.42
	_footstep_particles.position = Vector3(0, 0.08, 0)
	_footstep_particles.direction = Vector3(0, 1, 0)
	_footstep_particles.spread = 55.0
	_footstep_particles.initial_velocity_min = 0.6
	_footstep_particles.initial_velocity_max = 1.6
	_footstep_particles.gravity = Vector3(0, -1.2, 0)
	_footstep_particles.scale_amount_min = 0.14
	_footstep_particles.scale_amount_max = 0.30
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.5
	pmesh.height = 1.0
	_footstep_particles.mesh = pmesh
	var pmat := StandardMaterial3D.new()
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.58, 0.48, 0.32, 0.42)
	pmat.roughness = 0.95
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_footstep_particles.material_override = pmat
	add_child(_footstep_particles)


func _physics_process(delta: float) -> void:
	_anim_time += delta

	if is_dead:
		velocity = velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		if mount:
			velocity = mount.steer(delta, global_position, Vector3.ZERO, 0.0)
		move_and_slide()
		_carry()
		_update_procedural_animation(delta)
		return

	_tick_timers(delta)
	_tick_status_effects(delta)

	if is_remote:
		var prev_pos: Vector3 = global_position
		global_position = global_position.lerp(_remote_target_pos, clamp(12.0 * delta, 0.0, 1.0))
		rotation.y = lerp_angle(rotation.y, _remote_target_rot_y, clamp(12.0 * delta, 0.0, 1.0))
		velocity = (global_position - prev_pos) / max(0.001, delta)
		_update_procedural_animation(delta)
		return

	if not match_active:
		_face_opponent(delta)
		velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		if not is_grounded():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		_carry()
		_update_procedural_animation(delta)
		return

	if stun_timer > 0.0:
		velocity.x = knockback_vel.x
		velocity.z = knockback_vel.z
		knockback_vel = knockback_vel.move_toward(Vector3.ZERO, 16.0 * delta)
		if mount:
			_drive(delta, Vector3.ZERO, 0.0)
		if not is_grounded():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		_clamp_to_arena()
		_update_procedural_animation(delta)
		return

	if is_player:
		_process_player_input(delta)
		_send_network_state(delta)
	elif is_ai:
		_process_ai(delta)

	# Visual bow draw pull
	if _bow_pivot:
		var ratio: float = get_draw_ratio()
		_bow_pivot.position.z = lerp(-0.45, -0.58, ratio)
		_bow_pivot.scale = Vector3(1.0, 1.0 + ratio * 0.06, 1.0)

	# Hit flash decay
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = max(0.0, _hit_flash_timer - delta)
		if _aura_light:
			_aura_light.light_energy = 1.6 if _hit_flash_timer > 0.0 else 0.42

	_clamp_to_arena()
	_update_procedural_animation(delta)


func _tick_timers(delta: float) -> void:
	if shoot_cooldown > 0.0:
		shoot_cooldown = max(0.0, shoot_cooldown - delta)
	if dodge_cooldown > 0.0:
		dodge_cooldown = max(0.0, dodge_cooldown - delta)
	if dodge_timer > 0.0:
		dodge_timer = max(0.0, dodge_timer - delta)
		if dodge_timer <= 0.0:
			is_dodging = false
	if _ai_dodge_cooldown > 0.0:
		_ai_dodge_cooldown = max(0.0, _ai_dodge_cooldown - delta)

	# Energy regen
	if energy < max_energy:
		energy = min(max_energy, energy + energy_regen * delta)

	# Quiver reload
	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			is_reloading = false
			quiver = max_quiver
			_emit_stats()

	# Astra cooldowns
	for i in range(astra_cooldowns.size()):
		if astra_cooldowns[i] > 0.0:
			astra_cooldowns[i] = max(0.0, astra_cooldowns[i] - delta)
			astra_cooldown_changed.emit(i, astra_cooldowns[i], astra_max_cooldowns[i])

	_stats_emit_timer += delta
	if _stats_emit_timer >= 0.12:
		_stats_emit_timer = 0.0
		_emit_stats()


func _tick_status_effects(delta: float) -> void:
	if burn_timer > 0.0:
		burn_timer = max(0.0, burn_timer - delta)
		_apply_dot_damage(burn_dps * delta, "agneyastra")
	if poison_timer > 0.0:
		poison_timer = max(0.0, poison_timer - delta)
		_apply_dot_damage(poison_dps * delta, "nagastra")
	if slow_timer > 0.0:
		slow_timer = max(0.0, slow_timer - delta)
		if slow_timer <= 0.0:
			slow_factor = 1.0
	if stun_immunity > 0.0:
		stun_immunity = max(0.0, stun_immunity - delta)
	if stun_timer > 0.0:
		stun_timer = max(0.0, stun_timer - delta)
	if shield_break_timer > 0.0:
		shield_break_timer = max(0.0, shield_break_timer - delta)


func _apply_dot_damage(amount: float, source_astra_id: String) -> void:
	if is_dead or amount <= 0.0:
		return
	hp = max(0.0, hp - amount)
	if hp <= 0.0:
		_die(source_astra_id)


func _process_player_input(delta: float) -> void:
	var kbd_vec := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		kbd_vec.x -= 1.0
	if Input.is_action_pressed("move_right"):
		kbd_vec.x += 1.0
	if Input.is_action_pressed("move_forward"):
		kbd_vec.y -= 1.0
	if Input.is_action_pressed("move_back"):
		kbd_vec.y += 1.0
	var input_vec: Vector2 = (kbd_vec + touch_move_vec).limit_length(1.0)

	var move_dir := Vector3.ZERO
	if camera_node:
		var cam_basis := camera_node.global_transform.basis
		var forward := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		move_dir = (right * input_vec.x + forward * input_vec.y).limit_length(1.0)
	else:
		move_dir = Vector3(input_vec.x, 0.0, input_vec.y)

	# Dodge
	_queued_dodge = maxf(0.0, _queued_dodge - delta)
	if Input.is_action_just_pressed("dodge"):
		_queued_dodge = INPUT_BUFFER
	if _queued_dodge > 0.0 and dodge_cooldown <= 0.0 and not is_dodging:
		_queued_dodge = 0.0
		start_dodge(move_dir if move_dir.length_squared() > 0.01 else -global_transform.basis.z)

	var eff_speed: float = move_speed * slow_factor * (0.68 if is_drawing else 1.0)
	if mount:
		_drive(delta, move_dir, move_speed * slow_factor * CHARIOT_SPEED * (0.88 if is_drawing else 1.0))
	elif is_dodging:
		velocity.x = dodge_dir.x * DODGE_SPEED
		velocity.z = dodge_dir.z * DODGE_SPEED
	else:
		var target_vx := move_dir.x * eff_speed + knockback_vel.x
		var target_vz := move_dir.z * eff_speed + knockback_vel.z
		velocity.x = move_toward(velocity.x, target_vx, 32.0 * delta)
		velocity.z = move_toward(velocity.z, target_vz, 32.0 * delta)
		knockback_vel = knockback_vel.move_toward(Vector3.ZERO, 16.0 * delta)

	if not is_grounded():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0
		if Input.is_action_just_pressed("jump"):
			trigger_jump()

	move_and_slide()
	_face_opponent(delta)

	# Hold-to-draw bow (supports both keyboard/mouse and mobile touch hold)
	var held: bool = fire_held or Input.is_action_pressed("shoot")
	if not is_drawing and not is_dodging and (held or Input.is_action_just_pressed("shoot")):
		trigger_draw_start()  # keeps trying, so holding through a cooldown or reload just works
	elif is_drawing and not held:
		trigger_draw_release()
	if is_drawing:
		_advance_draw(delta)

	# Astra hotkeys 1..5: tap to cast, hold to aim first, right mouse button to think better of it.
	for i in range(5):
		if Input.is_action_just_pressed("astra_%d" % (i + 1)):
			begin_astra_aim(i)
			_aim_by_key = aiming_slot == i
	if aiming_slot >= 0:
		aim_time += delta
		if _aim_by_key and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			cancel_astra_aim()
		elif _aim_by_key and not Input.is_action_pressed("astra_%d" % (aiming_slot + 1)):
			release_astra_aim()
	if _queued_cast > 0.0:
		_queued_cast -= delta
		if not is_dodging and trigger_astra(_queued_slot):
			_queued_cast = 0.0

	# R key: reload quiver if empty/partial, else fire ultimate equipped Astra if ready
	if Input.is_action_just_pressed("ultimate"):
		if quiver <= 3:
			trigger_reload()
		else:
			var cast_ult := false
			for i in range(equipped_astras.size()):
				var ad: Dictionary = _get_astra_data(equipped_astras[i])
				if bool(ad.get("is_ultimate", false)) and can_cast_astra(i):
					trigger_astra(i)
					cast_ult = true
					break
			if not cast_ult:
				trigger_reload()


func _process_ai(delta: float) -> void:
	if not is_instance_valid(opponent_node):
		return

	_ai_decision_timer -= delta
	_ai_astra_delay -= delta

	var to_opp: Vector3 = opponent_node.global_position - global_position
	to_opp.y = 0.0
	var dist: float = to_opp.length()
	var dir_to_opp: Vector3 = to_opp.normalized() if dist > 0.01 else Vector3.FORWARD
	var right_vec := Vector3(-dir_to_opp.z, 0.0, dir_to_opp.x)

	if _ai_decision_timer <= 0.0:
		_ai_decision_timer = randf_range(0.85, 1.9) * (2.6 if mount else 1.0)  # horses are not turned on the spot
		_ai_strafe_dir = -1.0 if randf() < 0.5 else 1.0
		_ai_draw_target = randf_range(lerpf(0.6, 0.34, ai_skill), lerpf(1.15, 0.8, ai_skill))

	# Dodge incoming projectiles occasionally with fair reaction
	if _ai_dodge_cooldown <= 0.0 and dodge_cooldown <= 0.0 and not is_dodging:
		for proj in get_tree().get_nodes_in_group("projectiles"):
			if proj.owner_archer == opponent_node and not proj.has_meta("ai_seen"):
				var pdist: float = proj.global_position.distance_to(global_position)
				if pdist < 11.0:
					proj.set_meta("ai_seen", true)  # one honest reaction roll per shot
					if randf() > lerpf(0.12, 0.5, ai_skill) + (0.0 if proj.astra_id.is_empty() else 0.12):
						continue
					start_dodge(right_vec * _ai_strafe_dir)
					_ai_dodge_cooldown = 2.4
					break

	# Desired spacing: 14m - 26m
	var move_dir: Vector3 = right_vec * _ai_strafe_dir
	if dist < 13.0:
		move_dir = (move_dir - dir_to_opp * 0.85).normalized()
	elif dist > 26.0:
		move_dir = (move_dir + dir_to_opp * 0.75).normalized()

	var eff_speed: float = move_speed * slow_factor * (0.72 if is_drawing else 0.92)
	if mount:
		_drive(delta, move_dir, move_speed * slow_factor * CHARIOT_SPEED * 0.85)
	elif is_dodging:
		velocity.x = dodge_dir.x * DODGE_SPEED
		velocity.z = dodge_dir.z * DODGE_SPEED
	else:
		velocity.x = move_toward(velocity.x, move_dir.x * eff_speed + knockback_vel.x, 22.0 * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * eff_speed + knockback_vel.z, 22.0 * delta)
		knockback_vel = knockback_vel.move_toward(Vector3.ZERO, 16.0 * delta)

	if not is_grounded():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	_face_opponent(delta)

	# Auto reload when empty
	if quiver <= 0 and not is_reloading:
		trigger_reload()
		return

	# Tactical Astra usage
	if _ai_astra_delay <= 0.0 and not is_reloading and energy >= 28.0:
		var ready_slots: Array[int] = []
		for i in range(5):
			if can_cast_astra(i):
				ready_slots.append(i)
		if ready_slots.size() > 0:
			var chosen: int = ready_slots[randi() % ready_slots.size()]
			_ai_new_error()
			trigger_astra(chosen)
			_ai_astra_delay = randf_range(lerpf(10.0, 3.6, ai_skill), lerpf(15.0, 6.5, ai_skill))
			return
		_ai_astra_delay = 1.2

	# Draw & shoot loop
	if not is_reloading and shoot_cooldown <= 0.0:
		if not is_drawing:
			trigger_draw_start()
		else:
			_advance_draw(delta)
			if draw_time >= _ai_draw_target:
				_ai_new_error()
				trigger_draw_release()
				shoot_cooldown += randf_range(0.0, lerpf(1.1, 0.15, ai_skill))


## People miss sideways more than up and down, and more from further away.
func _ai_new_error() -> void:
	var spread: float = lerpf(0.050, 0.014, ai_skill) * global_position.distance_to(opponent_node.global_position)
	_ai_error = global_transform.basis.x * randfn(0.0, spread) + Vector3.UP * randfn(0.0, spread * 0.4)


func _face_opponent(delta: float) -> void:
	if not is_instance_valid(opponent_node):
		return
	var diff: Vector3 = opponent_node.global_position - global_position
	diff.y = 0.0
	if diff.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(-diff.x, -diff.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clamp(10.0 * delta, 0.0, 1.0))


func _clamp_to_arena() -> void:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > ARENA_RADIUS:
		flat = flat.normalized() * ARENA_RADIUS
		global_position.x = flat.x
		global_position.z = flat.y
	if global_position.y < floor_y:
		global_position.y = floor_y
	if mount and is_instance_valid(opponent_node):
		var apart := global_position - opponent_node.global_position
		apart.y = 0.0
		var room := 5.5 if opponent_node.get("mount") else 4.0
		if apart.length() < room:
			apart = apart.normalized() * room if apart.length() > 0.01 else Vector3(room, 0, 0)
			global_position.x = opponent_node.global_position.x + apart.x
			global_position.z = opponent_node.global_position.z + apart.z
	_carry()
	for c: WarChariot in get_tree().get_nodes_in_group("chariots"):
		var gap := global_position - c.centre()
		gap.y = 0.0
		if gap.length() < WarChariot.RADIUS:
			var out := c.centre() + gap.normalized() * WarChariot.RADIUS
			global_position.x = out.x
			global_position.z = out.z


## Puts him on his chariot, facing the way `yaw` says.
func board(c: WarChariot, charioteer: String, yaw: float) -> void:
	mount = c
	if has_node("FootRing"):
		$FootRing.visible = false  # it would float over the deck
	c.take(charioteer)
	c.rotation.y = yaw
	floor_y = c.deck
	global_position.y = floor_y
	if _footstep_particles:
		_footstep_particles.visible = false
	_carry()


func _carry() -> void:
	if mount:
		mount.carry(global_position)


func _drive(delta: float, want: Vector3, top: float) -> void:
	if is_dodging:
		var away := mount.global_transform.basis.z
		mount.speed = maxf(mount.speed, top)
		velocity.x = away.x * DODGE_SPEED
		velocity.z = away.z * DODGE_SPEED
		return
	var v := mount.steer(delta, global_position, want, top, opponent_node.global_position if is_instance_valid(opponent_node) else Vector3.INF)
	velocity.x = v.x + knockback_vel.x * 0.3
	velocity.z = v.z + knockback_vel.z * 0.3
	knockback_vel = knockback_vel.move_toward(Vector3.ZERO, 16.0 * delta)


func get_draw_ratio() -> float:
	return clamp(draw_time / MAX_DRAW_TIME, 0.0, 1.0)


func trigger_draw_start() -> void:
	if is_dead or is_reloading or shoot_cooldown > 0.0:
		return
	if quiver <= 0:
		trigger_reload()
		return
	is_drawing = true
	draw_time = 0.0
	full_draw_time = 0.0
	_play_sfx("bow_draw", randf_range(0.95, 1.05), -6.0)
	draw_state_changed.emit(true, 0.0)


func trigger_draw_release() -> void:
	if is_dead or not is_drawing:
		return
	var ratio: float = get_draw_ratio()
	var perfect: bool = is_player and ratio >= 1.0 and full_draw_time <= PERFECT_WINDOW
	cancel_draw()

	if quiver <= 0:
		trigger_reload()
		return

	quiver -= 1
	shoot_cooldown = 0.24
	var power: float = lerp(0.55, 1.45, ratio)
	var origin: Vector3 = _get_muzzle_position()
	var aim_dir: Vector3 = _get_launch_direction(origin, _arrow_speed(power), ARROW_GRAVITY)

	if is_ai:
		var spread: float = (1.0 - accuracy) * 0.22 + 0.012
		aim_dir = aim_dir.rotated(Vector3.UP, randf_range(-spread, spread)).normalized()

	stats["fired"] += 1
	if perfect:
		stats["perfect"] += 1
		perfect_shot.emit(self)
		_play_sfx("perfect_shot", 1.0, -3.0)
	if perfect:
		power = 1.5  # above the normal maximum, so remote peers know it was perfect
	_spawn_projectile(origin, aim_dir, power, "", perfect)
	_recoil_timer = 0.22
	if _rig:
		_rig.release()
	_play_sfx("bow_release", randf_range(0.95, 1.08), -2.5)
	fired_arrow.emit(origin, aim_dir, power, "")
	_emit_stats()

	if quiver <= 0:
		trigger_reload()


func trigger_fire_tap() -> void:
	if is_dead or is_reloading or shoot_cooldown > 0.0:
		return
	is_drawing = true
	draw_time = 0.35
	trigger_draw_release()


func trigger_reload() -> void:
	if is_dead or is_reloading or quiver >= max_quiver:
		return
	cancel_draw()
	is_reloading = true
	reload_timer = RELOAD_TIME
	if _rig:
		_rig.reload(RELOAD_TIME)
	_play_sfx("reload", 1.0, -3.0 if is_player else -10.0)


func start_dodge(dir: Vector3) -> void:
	if is_dead or dodge_cooldown > 0.0:
		return
	dodge_dir = dir.normalized() if dir.length_squared() > 0.01 else -global_transform.basis.z
	cancel_draw()
	is_dodging = true
	_play_sfx("dodge_roll", randf_range(0.95, 1.05), -4.0)
	dodge_timer = DODGE_DURATION
	dodge_cooldown = DODGE_COOLDOWN
	_dodge_roll_progress = 0.0
	if mount:
		dodge_dir = mount.spurt(dodge_dir)
	var local_dir: Vector3 = global_transform.basis.inverse() * dodge_dir
	if _rig and not mount:
		_rig.dodge(local_dir)
	_dodge_roll_local_axis = Vector3(local_dir.z, 0.0, -local_dir.x)
	if _dodge_roll_local_axis.length_squared() < 0.01:
		_dodge_roll_local_axis = Vector3.RIGHT
	else:
		_dodge_roll_local_axis = _dodge_roll_local_axis.normalized()
	_play_sfx("arrow_whoosh", 1.25, -8.0)


## Lets the string down without loosing an arrow.
func cancel_draw() -> void:
	is_drawing = false
	draw_time = 0.0
	full_draw_time = 0.0
	draw_state_changed.emit(false, 0.0)


func _advance_draw(delta: float) -> void:
	if draw_time >= MAX_DRAW_TIME:
		full_draw_time += delta
	draw_time = minf(MAX_DRAW_TIME, draw_time + delta * draw_speed)
	draw_state_changed.emit(true, get_draw_ratio())


## True during the short window after reaching full draw (guaranteed critical).
func is_perfect_window() -> bool:
	return is_drawing and get_draw_ratio() >= 1.0 and full_draw_time <= PERFECT_WINDOW


func set_fire_held(held: bool) -> void:
	fire_held = held


func on_evaded() -> void:
	stats["evaded"] += 1
	energy = minf(max_energy, energy + 14.0)
	_play_sfx("hit_shield", 1.2, -5.0)
	evaded.emit(self)


func set_touch_move(dir: Vector2) -> void:
	touch_move_vec = dir.limit_length(1.0)


func add_touch_aim_delta(delta_x: float) -> void:
	touch_aim_yaw = clamp(touch_aim_yaw - delta_x * 0.004, -0.85, 0.85)


func add_touch_aim_delta_2d(delta: Vector2) -> void:
	touch_aim_yaw = clamp(touch_aim_yaw - delta.x * 0.004, -0.85, 0.85)
	aim_pitch_rad = clamp(aim_pitch_rad - delta.y * 0.003, -0.38, 0.42)


func set_aim_point(world_pos: Vector3) -> void:
	aim_world_point = world_pos
	has_custom_aim = true
	var to_target: Vector3 = world_pos - _get_muzzle_position()
	var horiz: float = Vector2(to_target.x, to_target.z).length()
	if horiz > 0.05:
		aim_pitch_rad = clamp(atan2(to_target.y, horiz), -0.38, 0.42)


func clear_aim_point() -> void:
	has_custom_aim = false


## The plain is flat at y = 0 and _clamp_to_arena holds heroes on it, so the
## physics floor flag flickers; standing on that plane counts as grounded.
func is_grounded() -> bool:
	return velocity.y <= 0.01 and (is_on_floor() or global_position.y <= floor_y + 0.02)


func trigger_jump() -> void:
	if not _can_act() or not is_grounded():
		return
	velocity.y = JUMP_SPEED
	if _rig:
		_rig.fire("jump")
	_play_sfx("jump", 1.0, -5.0)


func _can_act() -> bool:
	return match_active and not is_dead and stun_timer <= 0.0


func trigger_dodge() -> void:
	if not _can_act():
		return
	if dodge_cooldown > 0.0:
		_queued_dodge = INPUT_BUFFER
		return
	var move_dir := Vector3.ZERO
	if touch_move_vec.length_squared() > 0.04 and camera_node:
		var cam_basis := camera_node.global_transform.basis
		var forward := Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		move_dir = (right * touch_move_vec.x + forward * touch_move_vec.y).normalized()
	elif velocity.length_squared() > 0.5:
		move_dir = Vector3(velocity.x, 0.0, velocity.z).normalized()
	else:
		move_dir = global_transform.basis.x
	start_dodge(move_dir)


func can_cast_astra(slot_index: int) -> bool:
	if not _can_act() or slot_index < 0 or slot_index >= equipped_astras.size():
		return false
	if astra_cooldowns[slot_index] > 0.0:
		return false
	var ad: Dictionary = _get_astra_data(equipped_astras[slot_index])
	var max_uses: int = int(ad.get("max_uses", 0))
	if max_uses > 0 and int(astra_uses.get(equipped_astras[slot_index], 0)) >= max_uses:
		return false
	return energy >= float(ad.get("energy_cost", 30.0))


## Why this astra cannot be used, or "".
func astra_refusal(slot_index: int) -> String:
	if can_cast_astra(slot_index):
		return ""
	var id: String = equipped_astras[slot_index]
	var ad: Dictionary = _get_astra_data(id)
	if not _can_act():
		return "STUNNED"
	if int(ad.get("max_uses", 0)) > 0 and int(astra_uses.get(id, 0)) >= int(ad["max_uses"]):
		return "ALREADY SPENT"
	if astra_cooldowns[slot_index] > 0.0:
		return "READY IN %d s" % int(ceil(astra_cooldowns[slot_index]))
	return "NOT ENOUGH ENERGY"


## True when it cannot be used now but will be within the input buffer.
func _nearly_ready(slot_index: int) -> bool:
	var id: String = equipped_astras[slot_index]
	var ad: Dictionary = _get_astra_data(id)
	if int(ad.get("max_uses", 0)) > 0 and int(astra_uses.get(id, 0)) >= int(ad["max_uses"]):
		return false
	return match_active and not is_dead and stun_timer < INPUT_BUFFER and astra_cooldowns[slot_index] < INPUT_BUFFER \
		and energy + energy_regen * INPUT_BUFFER >= float(ad.get("energy_cost", 30.0))


## The button of an astra goes down. It leaves on release_astra_aim(), wherever the crosshair is by then.
func begin_astra_aim(slot_index: int) -> void:
	if not match_active or is_dead or slot_index < 0 or slot_index >= equipped_astras.size():
		return
	var why := astra_refusal(slot_index)
	if not why.is_empty() and not _nearly_ready(slot_index):
		astra_refused.emit(slot_index, why)
		return
	aiming_slot = slot_index
	aim_time = 0.0
	_aim_by_key = false


func release_astra_aim() -> void:
	var slot := aiming_slot
	aiming_slot = -1
	if slot < 0:
		return
	if is_dodging or not trigger_astra(slot):
		if _nearly_ready(slot):
			_queued_slot = slot
			_queued_cast = INPUT_BUFFER
		elif match_active and not is_dead:
			astra_refused.emit(slot, astra_refusal(slot))


func cancel_astra_aim() -> void:
	aiming_slot = -1


## Where an astra would leave from and strike, aimed as now.
func astra_aim(astra_id: String) -> Dictionary:
	var origin: Vector3 = _get_muzzle_position()
	var dir: Vector3 = _get_launch_direction(origin, float(_get_astra_data(astra_id).get("speed", 40.0)), 0.0, AstraGestures.windup(astra_id))
	return {"locked": aim_target != null, "origin": origin, "dir": dir, "target": origin + dir * minf((_get_aim_point() - origin).length(), 60.0)}


func trigger_astra(slot_index: int) -> bool:
	if not can_cast_astra(slot_index):
		return false
	var astra_id: String = equipped_astras[slot_index]
	var ad: Dictionary = _get_astra_data(astra_id)
	var cost: float = float(ad.get("energy_cost", 30.0))
	energy = max(0.0, energy - cost)
	astra_max_cooldowns[slot_index] = max(1.0, float(ad.get("cooldown", 7.0)) * cooldown_mult)
	astra_cooldowns[slot_index] = astra_max_cooldowns[slot_index]

	var aim: Dictionary = astra_aim(astra_id)
	var origin: Vector3 = aim["origin"]
	var aim_dir: Vector3 = aim["dir"]
	var target_pos: Vector3 = aim["target"]
	astra_uses[astra_id] = int(astra_uses.get(astra_id, 0)) + 1
	cancel_draw()

	_execute_astra_cast(astra_id, origin, aim_dir, target_pos)
	astra_cast.emit(display_name, astra_id, str(ad.get("name", astra_id.capitalize())), origin, target_pos)
	fired_arrow.emit(origin, aim_dir, 1.35, astra_id)
	_emit_stats()
	return true


func _execute_astra_cast(astra_id: String, origin: Vector3, aim_dir: Vector3, target_pos: Vector3) -> void:
	var ad: Dictionary = _get_astra_data(astra_id)
	var wind: float = AstraGestures.windup(astra_id)
	shoot_cooldown = maxf(shoot_cooldown, wind + 0.10)
	_astra_pose_timer = 0.65
	if _rig:
		_rig.gesture(astra_id)
	AstraFX.charge(astra_id, self, wind)
	_play_sfx(str(ad.get("sfx_id", "astra_agneyastra")), randf_range(0.96, 1.04), -1.0)
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_hero_astra_voice"):
		audio.play_hero_astra_voice(character_id, astra_id)

	if bool(ad.get("cleanse", false)):
		burn_timer = 0.0
		poison_timer = 0.0
		slow_timer = 0.0
		slow_factor = 1.0
	if bool(ad.get("clear_arrows", false)):
		_blow_away_incoming()
	var sky: bool = int(ad.get("sky_count", 0)) > 0
	if sky:
		var strike := Vector3(target_pos.x, 0.0, target_pos.z)
		AstraFX.mark(astra_id, _shots_parent(), strike, float(ad.get("sky_radius", 4.0)) + 1.6, float(ad.get("sky_delay", 0.45)) + float(ad.get("sky_interval", 0.12)) * int(ad["sky_count"]) + 0.8)
		_rain_from_sky(astra_id, ad, strike)
	# The hero may step while he gathers it, so it leaves from where he is then.
	var shift: Vector3 = origin - _get_muzzle_position()
	get_tree().create_timer(wind, false, true).timeout.connect(func() -> void:
		if not is_inside_tree() or is_dead or not match_active:
			return
		var from: Vector3 = _get_muzzle_position() + (shift if is_remote else Vector3.ZERO)
		var dir: Vector3 = (target_pos - from).normalized() if from.distance_to(target_pos) > 2.0 else aim_dir
		_recoil_timer = 0.25
		AstraFX.loose(astra_id, _shots_parent(), from, dir)
		astra_loosed.emit(self, astra_id)
		if sky:
			return
		var volley: int = int(ad.get("volley_count", 1))
		for i in volley:
			_spawn_projectile(from, dir.rotated(Vector3.UP, (i - (volley - 1) * 0.5) * 0.11).normalized(), 1.0, astra_id))


func _shots_parent() -> Node:
	return projectile_parent if is_instance_valid(projectile_parent) else get_parent()


func spawn_remote_shot(origin: Vector3, dir: Vector3, power: float, astra_id: String, remote_reach: float = 20.0) -> void:
	if astra_id.is_empty():
		if _rig:
			_rig.release()
		_spawn_projectile(origin, dir, power, "", power > 1.46)
		_play_sfx("bow_release", randf_range(0.95, 1.05), -4.0)
	else:
		_execute_astra_cast(astra_id, origin, dir, origin + dir * remote_reach)


## Scatters every enemy arrow currently in the air.
func _blow_away_incoming() -> void:
	for proj in get_tree().get_nodes_in_group("projectiles"):
		if proj.owner_archer != self:
			proj.is_homing = false
			proj.velocity = proj.velocity.bounce((proj.global_position - global_position).normalized()) * 0.5 + Vector3.UP * 14.0
			proj.gravity_amount = 24.0


## Telegraphed bombardment: warheads fall in a pattern around the marked spot.
func _rain_from_sky(astra_id: String, ad: Dictionary, strike: Vector3) -> void:
	var count: int = int(ad["sky_count"])
	var radius: float = float(ad.get("sky_radius", 4.0))
	var spacing: float = float(ad.get("sky_interval", 0.12))
	for i in count:
		var ang: float = i * 2.39996
		var off := Vector3(cos(ang), 0.0, sin(ang)) * radius * sqrt(float(i) / maxf(1.0, count - 1.0))
		var delay: float = float(ad.get("sky_delay", 0.45)) + spacing * i
		get_tree().create_timer(delay, false, true).timeout.connect(func() -> void:
			if is_inside_tree() and match_active:
				_spawn_projectile(strike + off + Vector3(3.0, 24.0, 2.0), Vector3(-3.0, -24.0, -2.0).normalized(), 1.0, astra_id, false, str(ad.get("visual", "arrow"))))


func _arrow_speed(power: float) -> float:
	return lerpf(40.0, 68.0, clampf((power - 0.55) / 0.9, 0.0, 1.0))


func _spawn_projectile(origin: Vector3, dir: Vector3, power: float, astra_id: String, force_crit: bool = false, visual: String = "arrow") -> void:
	var parent: Node = _shots_parent()
	if not parent:
		return
	var proj: Area3D = ProjectileScript.new()
	proj.add_to_group("projectiles")
	var crit_roll := force_crit or randf() < crit_chance
	var dmg: float = base_damage * power
	var spd: float = _arrow_speed(power)

	if not astra_id.is_empty():
		var ad: Dictionary = _get_astra_data(astra_id)
		dmg = float(ad.get("damage", 130.0))
		spd = float(ad.get("speed", 40.0))
	if crit_roll:
		dmg *= crit_mult

	proj.setup({
		"owner": self,
		"target": opponent_node,
		"astra_id": astra_id,
		"direction": dir,
		"speed": spd,
		"damage": dmg,
		"is_crit": crit_roll,
		"gravity": ARROW_GRAVITY if astra_id.is_empty() else 0.0,
		"visual": visual,
		"hero": character_id,
		"vfx_spawner": vfx_spawner,
		"color": char_data.get("accent_color", Color(0.98, 0.82, 0.34)),
	})
	parent.add_child(proj)
	proj.global_position = origin


func apply_hit(raw_damage: float, astra_id: String, astra_data: Dictionary, hit_pos: Vector3, hit_dir: Vector3, _is_crit: bool, attacker: Node) -> void:
	if is_dead:
		return
	if is_dodging:
		return
	if is_remote:
		# Online, each player decides hits on their own hero; here it is only shown.
		last_hit_was_crit = _is_crit
		if _rig:
			_rig.hit((global_transform.basis.inverse() * hit_dir).normalized())
		return

	var eff_def: float = defense
	if bool(astra_data.get("armor_pierce", false)) or shield_break_timer > 0.0:
		eff_def = 0.0
	var weight: float = attacker.might if attacker is MahayudhaArcher else 1.0
	var final_damage: float = max(5.0, raw_damage * (1.0 - eff_def) * weight)
	last_hit_was_headshot = astra_id.is_empty() and hit_pos.y - global_position.y > 1.56
	if last_hit_was_headshot:
		final_damage *= 1.5
		_play_sfx("hit_headshot", 1.0, 0.0)
	if is_instance_valid(attacker) and attacker.get("stats") is Dictionary:
		attacker.stats["damage"] += final_damage
		if astra_id.is_empty():
			attacker.stats["hit"] += 1
		if last_hit_was_headshot:
			attacker.stats["headshots"] += 1

	hp = max(0.0, hp - final_damage)
	_hit_flash_timer = 0.14
	_hit_flinch_timer = 0.24
	last_hit_was_crit = _is_crit
	var local_hit: Vector3 = global_transform.basis.inverse() * hit_dir
	_hit_flinch_dir = local_hit.normalized() if local_hit.length_squared() > 0.01 else Vector3.BACK
	if _rig:
		_rig.hit(_hit_flinch_dir)

	# Apply status effects
	var b_dur: float = float(astra_data.get("burn_duration", 0.0))
	if b_dur > 0.0:
		burn_dps = float(astra_data.get("burn_dps", 15.0)) * weight
		burn_timer = max(burn_timer, b_dur)
	var p_dur: float = float(astra_data.get("poison_duration", 0.0))
	if p_dur > 0.0:
		poison_dps = float(astra_data.get("poison_dps", 18.0)) * weight
		poison_timer = max(poison_timer, p_dur)
	var sl_dur: float = float(astra_data.get("slow_duration", 0.0))
	if sl_dur > 0.0:
		slow_factor = min(slow_factor, float(astra_data.get("slow_factor", 0.6)))
		slow_timer = max(slow_timer, sl_dur)
	var st_dur: float = float(astra_data.get("stun_duration", 0.0))
	if st_dur > 0.0 and stun_immunity <= 0.0:
		stun_timer = st_dur
		stun_immunity = st_dur + STUN_IMMUNITY  # no stun-locking
		cancel_draw()
	energy = maxf(0.0, energy - float(astra_data.get("energy_drain", 0.0)))
	if bool(astra_data.get("shield_break", false)):
		shield_break_timer = 4.0

	var kb: float = float(astra_data.get("knockback", 1.8))
	var flat_dir := Vector3(hit_dir.x, 0.0, hit_dir.z).normalized()
	knockback_vel += flat_dir * kb

	took_damage.emit(final_damage, hp, astra_id)
	_emit_stats()

	if hp <= 0.0:
		_die(astra_id)


func _die(_source_astra_id: String) -> void:
	if is_dead:
		return
	is_dead = true
	hp = 0.0
	_play_sfx("death_fall", 1.0, 0.0)
	cancel_draw()
	_emit_stats()
	if is_player:
		_send_network_state(1.0)  # tell the other side we fell
	defeated.emit(self)


func apply_remote_state(state: Dictionary) -> void:
	if not is_remote:
		return
	var pos_arr = state.get("pos", null)
	if pos_arr is Array and pos_arr.size() >= 3:
		_remote_target_pos = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	elif pos_arr is Vector3:
		_remote_target_pos = pos_arr
	if state.has("rot"):
		_remote_target_rot_y = float(state["rot"])
	if state.has("hp"):
		var new_hp: float = clampf(float(state["hp"]), 0.0, max_hp)
		if hp - new_hp > 4.0:
			took_damage.emit(hp - new_hp, new_hp, "")
		hp = new_hp
	if state.has("energy"):
		energy = clamp(float(state["energy"]), 0.0, max_energy)
	if state.has("draw_ratio"):
		_remote_draw = clampf(float(state["draw_ratio"]), 0.0, 1.0)
	if state.has("quiver"):
		quiver = int(state["quiver"])
	_emit_stats()
	if hp <= 0.0 and not is_dead:
		_die("")


func _send_network_state(delta: float) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if not gs or str(gs.get("game_mode")) != "multiplayer":
		return
	_net_send_timer += delta
	if not is_dead and _net_send_timer < NETWORK_SEND_INTERVAL:
		return
	_net_send_timer = 0.0
	var nc: Node = get_node_or_null("/root/NetworkClient")
	if nc and nc.has_method("send_state"):
		nc.send_state({
			"pos": [global_position.x, global_position.y, global_position.z],
			"rot": rotation.y,
			"hp": hp,
			"energy": energy,
			"quiver": quiver,
			"draw_ratio": get_draw_ratio(),
		})


func _get_muzzle_position() -> Vector3:
	return global_position + Vector3(0, 1.48, 0) + (-global_transform.basis.z * 0.85)


func _get_aim_point() -> Vector3:
	if has_custom_aim and is_player:
		return aim_world_point
	if is_instance_valid(opponent_node):
		return opponent_node.global_position + Vector3(0, 1.32, 0) + _ai_error
	return _get_muzzle_position() - global_transform.basis.z * 20.0


func _get_aim_direction(origin: Vector3) -> Vector3:
	var dir: Vector3 = _get_aim_point() - origin
	return dir.normalized() if dir.length_squared() > 0.04 else -global_transform.basis.z.normalized()


## Direction that makes a shot land on the aim point: leads a moving target and
## lifts the arrow just enough to cancel its drop.
## `wait` is how long until it leaves.
func _get_launch_direction(origin: Vector3, spd: float, grav: float, wait: float = 0.0) -> Vector3:
	var point: Vector3 = _get_aim_point()
	var foe: Node3D = aim_target if is_player else opponent_node
	var t: float = (point - origin).length() / spd
	if is_instance_valid(foe):
		var lead: float = aim_assist_lead if is_player else randf_range(0.35, 1.05)
		var v: Vector3 = foe.velocity
		point += Vector3(v.x, 0.0, v.z) * (t + wait) * lead
		t = (point - origin).length() / spd
	point.y += 0.5 * grav * t * t
	return (point - origin).normalized()


func _update_procedural_animation(delta: float) -> void:
	if not _model_root:
		return

	# Track landing event for squash-and-recover
	var on_floor_now: bool = is_grounded()
	_air_time = 0.0 if on_floor_now and _was_on_floor else _air_time + delta
	if on_floor_now and not _was_on_floor and _air_time > 0.12:
		_land_squash_timer = 0.22
		if _rig and not is_dead:
			_rig.fire("land")
			_play_sfx("land", 1.0, -5.0)
	_was_on_floor = on_floor_now
	if on_floor_now and not is_dodging and not is_dead:
		_stride += Vector2(velocity.x, velocity.z).length() * delta
		if _stride > 1.5:
			_stride = 0.0
			_play_sfx("footstep_%d" % randi_range(1, 4), randf_range(0.92, 1.08), -7.0 if is_player else -14.0)

	# Decay one-shot pose timers
	if _recoil_timer > 0.0:
		_recoil_timer = max(0.0, _recoil_timer - delta)
	if _hit_flinch_timer > 0.0:
		_hit_flinch_timer = max(0.0, _hit_flinch_timer - delta)
	if _astra_pose_timer > 0.0:
		_astra_pose_timer = max(0.0, _astra_pose_timer - delta)
	if _land_squash_timer > 0.0:
		_land_squash_timer = max(0.0, _land_squash_timer - delta)

	if _rig:
		_update_rig(delta, on_floor_now)
		return

	# --- Fallback motion for the primitive-mesh warrior (no hero model available) ---
	# Defeat collapse animation
	if is_dead:
		_defeat_progress = min(1.0, _defeat_progress + delta * 1.9)
		var ease_d: float = 1.0 - pow(1.0 - _defeat_progress, 3.0)
		_model_root.position = _model_root.position.lerp(Vector3(0.0, -0.52 * ease_d, 0.28 * ease_d), clamp(10.0 * delta, 0.0, 1.0))
		_model_root.rotation = _model_root.rotation.lerp(Vector3(-1.38 * ease_d, 0.22 * ease_d, 0.16 * ease_d), clamp(8.0 * delta, 0.0, 1.0))
		_model_root.scale = _model_root.scale.lerp(Vector3(1.04, 0.90, 1.04), clamp(8.0 * delta, 0.0, 1.0))
		if _footstep_particles:
			_footstep_particles.emitting = false
		return

	# Dodge roll 360-degree directional spin
	if is_dodging:
		_dodge_roll_progress = clamp(1.0 - (dodge_timer / DODGE_DURATION), 0.0, 1.0)
		var spin_angle: float = _dodge_roll_progress * TAU
		var roll_q := Quaternion(_dodge_roll_local_axis, spin_angle)
		_model_root.rotation = roll_q.get_euler()
		_model_root.position = Vector3(0.0, sin(_dodge_roll_progress * PI) * 0.42 - 0.18, 0.0)
		_model_root.scale = Vector3(1.08, 0.84, 1.08)
		if _footstep_particles:
			_footstep_particles.emitting = true
		return

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed_norm: float = clamp(horiz_vel.length() / max(1.0, move_speed), 0.0, 1.15)
	var local_vel: Vector3 = global_transform.basis.inverse() * horiz_vel

	# 1. Idle breathing & rhythmic run/strafe stride bounce
	var target_pos := Vector3.ZERO
	var target_rot := Vector3.ZERO
	var target_scale := Vector3.ONE

	var breath: float = sin(_anim_time * 2.2)
	target_pos.y += breath * 0.028
	target_rot.x += breath * 0.018

	if speed_norm > 0.08 and on_floor_now:
		_stride_phase += delta * lerp(6.0, 12.2, clamp(speed_norm, 0.0, 1.0))
		var bounce: float = abs(sin(_stride_phase))
		target_pos.y += bounce * 0.11 * speed_norm
		target_pos.x += sin(_stride_phase * 0.5) * 0.035 * speed_norm
		# Lean into movement direction (bank left/right, pitch forward/back)
		target_rot.z += clamp(-local_vel.x * 0.026, -0.22, 0.22)
		target_rot.x += clamp(-local_vel.z * 0.022, -0.18, 0.18)
		if _footstep_particles:
			_footstep_particles.emitting = speed_norm > 0.35
	else:
		if _footstep_particles:
			_footstep_particles.emitting = false

	# 2. Bow draw & aim stance (side-turned torso, pitch to aim, tension tremble)
	var draw_r: float = get_draw_ratio()
	if is_drawing or draw_r > 0.01:
		target_rot.y += 0.34 * max(0.35, draw_r)  # classic archer side-stance
		target_rot.x += aim_pitch_rad * 0.32
		target_pos.z += 0.12 * draw_r
		target_pos.y -= 0.06 * draw_r
		if draw_r > 0.85:
			var tremble: float = (draw_r - 0.85) / 0.15
			target_pos.x += sin(_anim_time * 52.0) * 0.014 * tremble
			target_rot.z += cos(_anim_time * 48.0) * 0.012 * tremble

	# 3. Crisp arrow release recoil kickback
	if _recoil_timer > 0.0:
		var rw: float = _recoil_timer / 0.22
		target_rot.x += 0.16 * rw
		target_pos.z += 0.14 * rw
		target_scale = Vector3(1.03, 0.97, 1.03)

	# 4. Jump stretch, mid-air tuck & landing squash
	if not on_floor_now:
		if velocity.y > 0.5:
			target_scale = Vector3(0.92, 1.12, 0.92)
		else:
			target_scale = Vector3(1.03, 0.96, 1.03)
			target_rot.x -= 0.12
	elif _land_squash_timer > 0.0:
		var lw: float = _land_squash_timer / 0.22
		target_pos.y -= 0.10 * lw
		target_scale = Vector3(1.0 + 0.10 * lw, 1.0 - 0.14 * lw, 1.0 + 0.10 * lw)

	# 5. Astra invocation heroic surge pose
	if _astra_pose_timer > 0.0:
		var aw: float = sin((_astra_pose_timer / 0.65) * PI)
		target_pos.y += 0.28 * aw
		target_rot.x += 0.14 * aw
		var pulse: float = 1.0 + 0.06 * aw
		target_scale *= Vector3(pulse, pulse, pulse)

	# 6. Hit flinch stagger
	if _hit_flinch_timer > 0.0:
		var hw: float = _hit_flinch_timer / 0.24
		target_rot.x += _hit_flinch_dir.z * 0.26 * hw
		target_rot.z -= _hit_flinch_dir.x * 0.24 * hw
		target_pos.z += 0.09 * hw

	var blend: float = clamp(14.0 * delta, 0.0, 1.0)
	_model_root.position = _model_root.position.lerp(target_pos, blend)
	_model_root.rotation = _model_root.rotation.lerp(target_rot, blend)
	_model_root.scale = _model_root.scale.lerp(target_scale, blend)


## Feeds gameplay state into the skinned hero's animation controller.
func _update_rig(delta: float, grounded: bool) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var local_vel: Vector3 = global_transform.basis.inverse() * flat
	var foe_down: bool = is_instance_valid(opponent_node) and bool(opponent_node.get("is_dead"))
	if is_dead:
		_rig.set_state("stun" if yields else "death")
	elif foe_down:
		_rig.set_state("victory")
	elif stun_timer > 0.0:
		_rig.set_state("stun")
	else:
		_rig.set_state("alive")
	var drawing: bool = is_drawing
	var ratio: float = get_draw_ratio()
	if is_remote:
		ratio = _remote_draw
		drawing = ratio > 0.02
	var muzzle: Vector3 = _get_muzzle_position()
	var look: Vector3 = -global_transform.basis.z
	if is_instance_valid(opponent_node):
		look = (opponent_node.global_position + Vector3(0, 1.55, 0)) - (global_position + Vector3(0, 1.65, 0))
	if mount:
		local_vel = Vector3.ZERO  # the horses run, not he
	_rig.update_state(delta, local_vel, grounded or is_remote, drawing and not is_dead, ratio, _get_aim_direction(muzzle), look)
	if _footstep_particles:
		_footstep_particles.emitting = not is_dead and grounded and (is_dodging or flat.length() > move_speed * 0.35)


func _get_astra_data(astra_id: String) -> Dictionary:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("get_astra"):
		return gs.get_astra(astra_id)
	return {}


func _emit_stats() -> void:
	stats_changed.emit(hp, max_hp, energy, max_energy, quiver, max_quiver)


func _play_sfx(sfx_id: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(sfx_id, pitch, vol_db)
