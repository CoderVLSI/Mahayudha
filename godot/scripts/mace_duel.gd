extends "res://scripts/arena.gd"
## Bhima against Duryodhana: the mace duel, on the same battlefield as the archery duels.
## player_archer / opponent_archer hold the two MaceFighters.

const START := Vector3(-3.6, 0.0, 3.3)
const DIFFICULTY := [0.12, 0.45, 0.85]

var _keys := {}
var _touch_move := Vector2.ZERO
var _cam_look := Vector3.ZERO
var _fill: DirectionalLight3D = null


func _spawn_archers() -> void:
	var gs := get_node("/root/GameState")
	var me: String = gs.mace_hero
	var foe := "duryodhana" if me == "bhima" else "bhima"
	player_archer = _fighter(me, true)
	opponent_archer = _fighter(foe, false)
	player_archer.opponent = opponent_archer
	opponent_archer.opponent = player_archer
	player_archer.look_at_from_position(START, -START)
	opponent_archer.look_at_from_position(-START, START)
	# Friends look on: Arjuna's chariot on the Pandava side, Karna's on the Kaurava side.
	for f in [player_archer, opponent_archer]:
		_park_chariot("arjuna" if f.id == "bhima" else "karna", f.position.normalized().rotated(Vector3.UP, 0.42) * 21.5)
	for f in [player_archer, opponent_archer]:
		f.struck.connect(_on_struck)
		f.guarded.connect(_on_guarded)
		f.guard_broken.connect(_on_guard_broken)
		f.evaded.connect(_on_evaded)
		f.slammed.connect(_on_slammed)
		f.special_used.connect(_on_special)
		f.swung.connect(func(_w: MaceFighter, weight: float) -> void: _sfx("mace_swing", 1.15 - weight * 0.22, -5.0 + weight * 2.0))
		f.defeated.connect(func(w: MaceFighter) -> void: _sfx("death_fall", 0.9))
		f.defeated.connect(_on_archer_defeated)
		f.stepped.connect(func(w: MaceFighter) -> void: _sfx("footstep_%d" % randi_range(1, 4), 0.85, -4.0 if w.is_player else -9.0))
		f.dodged.connect(func(_w: MaceFighter) -> void: _sfx("dodge_roll", 0.95, -3.0))


func _fighter(hero: String, mine: bool) -> MaceFighter:
	var gs := get_node("/root/GameState")
	var f := MaceFighter.new()
	f.name = "Player" if mine else "Opponent"
	f.configure(hero, gs.MACE_FIGHTERS[hero], mine, DIFFICULTY[clampi(gs.mace_difficulty, 0, 2)])
	add_child(f)
	return f


func _clearing() -> float:
	return 17.0


func _setup_battlefield_props() -> void:
	super()
	# Soft light from behind the camera, so a fighter with the sun behind them still reads.
	_fill = DirectionalLight3D.new()
	_fill.light_color = Color(0.80, 0.84, 1.0)
	_fill.light_energy = 0.42
	_fill.shadow_enabled = false
	add_child(_fill)
	# The ring: a low border of stones.
	var rng := RandomNumberGenerator.new()
	rng.seed = 18
	var mesh := SphereMesh.new()
	mesh.radial_segments = 9
	mesh.rings = 5
	mesh.radius = 0.36
	mesh.height = 0.5
	mesh.material = Battlefield.surface("rock", 2.0, Color(0.85, 0.82, 0.78))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 72
	for i in mm.instance_count:
		var a := TAU * i / mm.instance_count
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())).scaled(Vector3(rng.randf_range(0.8, 1.7), rng.randf_range(0.7, 1.2), rng.randf_range(0.8, 1.4)))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(16.0, 16.5) + Vector3(0, 0.08, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)


func _intro_hint(touch: bool) -> String:
	return "BLOCK JUST BEFORE A BLOW LANDS TO PARRY" if touch else "LEFT CLICK ATTACK  -  RIGHT CLICK BLOCK  -  BLOCK LATE TO PARRY"


func _stats_line() -> String:
	var s: Dictionary = player_archer.stats
	return "Blows landed %d of %d   Best combo %d\nParries %d   Evades %d   Damage %d" % [s["hits"], s["swings"], s["best_combo"], s["parries"], s["evades"], int(s["damage"])]


func _bind_hud() -> void:
	hud.setup_match(player_archer.id, opponent_archer.id, [], player_archer.display_name, opponent_archer.display_name)
	hud.rematch_requested.connect(_on_rematch_requested)
	hud.menu_requested.connect(_on_menu_requested)
	hud.pause_pressed.connect(_toggle_pause)
	hud.touch_detected.connect(func() -> void: _set_combat_input(match_active and not is_paused))
	hud.move_input_changed.connect(func(v: Vector2) -> void: _touch_move = Vector2(v.x, -v.y))
	var tap := func(a: String) -> Callable: return func() -> void: _press(a)
	var none := Callable()
	hud.set_melee_mode([
		["light", "ATTACK", Vector2(92, 92), 128.0, Color(0.97, 0.80, 0.40), tap.call("light"), none],
		["heavy", "HEAVY", Vector2(216, 66), 88.0, Color(0.95, 0.36, 0.22), tap.call("heavy"), none],
		["block", "BLOCK", Vector2(200, 170), 96.0, Color(0.35, 0.62, 0.98), func() -> void: player_archer.set_block(true), func() -> void: player_archer.set_block(false)],
		["dodge", "DODGE", Vector2(314, 66), 80.0, Color(0.25, 0.82, 0.52), tap.call("dodge"), none],
		["leap", "LEAP", Vector2(92, 212), 84.0, Color(0.85, 0.85, 0.9), tap.call("leap"), none],
		["special", {"quake": "EARTH\nQUAKE", "vajra": "DIAMOND\nBODY"}[player_archer.special], Vector2(82, 326), 108.0, player_archer.get_node("/root/GameState").MACE_FIGHTERS[player_archer.id]["color"], tap.call("special"), none],
	], "W A S D  move        Left click  attack (3-hit combo)        E  heavy\nRight click  block, tap late to parry        Q  dodge        Space / Shift  leap        R  special\n\nHeavy blows break a guard. Against the Diamond Body, land the 2nd combo hit: the thighs.")
	hud.update_timer(time_remaining)


func _press(action: String) -> void:
	if match_active and not is_paused:
		player_archer.press(action)


func _unhandled_input(event: InputEvent) -> void:
	if not match_active or is_paused:
		return
	var touch: bool = hud.is_touch_mode()
	if event is InputEventMouseButton and not touch:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_press("light")
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			player_archer.set_block(event.pressed)
	elif event is InputEventKey and not event.echo:
		match event.physical_keycode:
			KEY_J:
				if event.pressed: _press("light")
			KEY_E, KEY_L:
				if event.pressed: _press("heavy")
			KEY_K, KEY_F:
				player_archer.set_block(event.pressed)
			KEY_Q, KEY_CTRL:
				if event.pressed: _press("dodge")
			KEY_SPACE, KEY_SHIFT:
				if event.pressed: _press("leap")
			KEY_R:
				if event.pressed: _press("special")


func _process(delta: float) -> void:
	if not player_archer.is_ai:
		var v := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		player_archer.set_move(v if v.length() > 0.1 else _touch_move)
	super(delta)
	hud.update_player_stats(player_archer.hp, player_archer.max_hp, player_archer.stamina, 100.0, 0)
	hud.update_opponent_stats(opponent_archer.hp, opponent_archer.max_hp, opponent_archer.stamina, 100.0)
	hud.set_melee_ready("special", player_archer.rage / 100.0)
	hud.set_melee_ready("leap", 1.0 - player_archer.leap_cooldown / MaceFighter.LEAP_COOLDOWN)


## No crosshair in this duel.
func _update_crosshair_aim(_delta: float) -> void:
	pass


## Over the shoulder, always holding both fighters in frame.
func _update_camera(delta: float) -> void:
	var me: Vector3 = player_archer.global_position
	var foe: Vector3 = opponent_archer.global_position
	me.y *= 0.4
	foe.y *= 0.4
	var to := foe - me
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 0.01)
	var right := dir.cross(Vector3.UP)
	var close := 1.0 - smoothstep(1.5, 6.0, dist)
	var want := me - dir * lerpf(4.1, 2.5, close) + right * lerpf(1.35, 3.3, close) + Vector3(0, lerpf(2.2, 1.95, close), 0)
	var look := me.lerp(foe, 0.55) + Vector3(0, 1.15, 0)
	if match_ended:  # swing round from where the camera already is, never through the bodies
		var win: Vector3 = me if opponent_archer.is_dead or player_archer.hp > opponent_archer.hp else foe
		var face := -(player_archer if win == me else opponent_archer).global_transform.basis.z
		var from := camera.global_position - win
		var bearing := lerp_angle(atan2(from.x, from.z), atan2(face.x, face.z) + 0.35, 1.0 - exp(-1.1 * delta))
		var r := lerpf(Vector2(from.x, from.z).length(), 3.7, 1.0 - exp(-2.0 * delta))
		want = win + Vector3(sin(bearing) * r, 1.7, cos(bearing) * r)
		camera.global_position = want
		look = win + Vector3(0, 1.25, 0)
	if _cam_look == Vector3.ZERO:
		camera.global_position = want
		_cam_look = look
	var k := 1.0 - exp(-7.0 * delta)
	camera.global_position = camera.global_position.lerp(want, k)
	_cam_look = _cam_look.lerp(look, 1.0 - exp(-9.0 * delta))
	var eye := camera.global_position
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 3.4)
		var s := _cam_shake * 0.13
		eye += Vector3(randf_range(-s, s), randf_range(-s, s), randf_range(-s, s))
	camera.look_at_from_position(eye, _cam_look, Vector3.UP)
	_fill.rotation = Vector3(-0.35, camera.rotation.y - 0.5, 0.0)


# --- Feedback -----------------------------------------------------------------

func _sfx(id: String, pitch := 1.0, db := 0.0) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am:
		am.play_sfx(id, pitch * randf_range(0.95, 1.05), db)


func _sparks(at: Vector3, color: Color, amount: int, speed: float) -> void:
	vfx_spawner.spawn_sparks(projectile_root, at, color, amount, speed)


func _on_struck(victim: MaceFighter, from: MaceFighter, amount: float, kind: String, at: Vector3) -> void:
	var big := amount > 90.0
	_sfx("mace_hit", 0.9 if big else 1.1, 2.0 if big else 0.0)
	_sparks(at, Color(1.0, 0.75, 0.35), 22 if big else 12, 7.0 if big else 4.5)
	add_camera_shake(0.9 if big else 0.4)
	_spawn_damage_number(victim, amount, big, kind == "thigh")
	if victim == player_archer:
		hud.flash_damage(amount / 200.0)
	match kind:
		"thigh":
			_feedback("THIGH STRIKE!  DIAMOND BODY BROKEN", Color(1.0, 0.6, 0.25))
		"vajra":
			_sfx("mace_clang", 1.25, -4.0)
			if from == player_archer:
				_feedback("DIAMOND BODY  -  STRIKE THE THIGHS (2ND COMBO HIT)", Color(0.85, 0.65, 1.0))
		_:
			if from == player_archer and from.combo() >= 2:
				_feedback("%d HITS" % from.combo(), Color(1.0, 0.9, 0.55))


func _on_guarded(victim: MaceFighter, _from: MaceFighter, parry: bool, at: Vector3) -> void:
	_sfx("mace_clang", 1.12 if parry else 0.95, 2.0 if parry else -2.0)
	_sparks(at, Color(1.0, 0.93, 0.7), 26 if parry else 10, 8.0 if parry else 4.0)
	add_camera_shake(0.7 if parry else 0.3)
	if parry:
		_feedback("PARRY!  STRIKE NOW" if victim == player_archer else "PARRIED", Color(0.6, 0.85, 1.0) if victim == player_archer else Color(1.0, 0.5, 0.4))


func _on_guard_broken(victim: MaceFighter) -> void:
	_sfx("mace_clang", 0.7, 3.0)
	add_camera_shake(0.8)
	_feedback("YOUR GUARD IS BROKEN" if victim == player_archer else "GUARD BROKEN!", Color(1.0, 0.45, 0.35) if victim == player_archer else Color(1.0, 0.86, 0.4))


func _on_evaded(victim: MaceFighter) -> void:
	if victim == player_archer:
		_feedback("EVADED", Color(0.55, 0.95, 0.75))


func _on_slammed(_who: MaceFighter, at: Vector3, radius: float) -> void:
	var big := radius > 4.0
	_sfx("mace_slam", 0.85 if big else 1.15, 4.0 if big else -1.0)
	add_camera_shake(2.0 if big else 0.75)
	vfx_spawner.spawn_shockwave(projectile_root, at, radius)


func _on_special(who: MaceFighter) -> void:
	var col: Color = get_node("/root/GameState").MACE_FIGHTERS[who.id]["color"]
	hud.show_astra_callout(who.display_name, who.special_name.capitalize(), col)
	_sfx("astra_vajrastra" if who.special == "vajra" else "astra_parvatastra", 1.0, -3.0)
	_on_sky_mood_requested(col, 1.6)


func _end_match(winner: String) -> void:
	super(winner)
	var f: MaceFighter = player_archer if winner == "player" else opponent_archer
	if winner != "draw":
		get_tree().create_timer(0.5).timeout.connect(f.celebrate)
