extends SceneTree
## Plays the mace duel through real key, mouse and touch events and checks the rules.
## godot --headless --path godot --fixed-fps 60 --script res://tests/mace_playtest.gd
var ok := 0
var bad := 0
var a: Node
var p: MaceFighter
var o: MaceFighter


func _init() -> void:
	run()


func check(name: String, good: bool, note: Variant = "") -> void:
	ok += int(good)
	bad += int(not good)
	print("%s  %s  %s" % ["PASS" if good else "FAIL", name, note])


func sec(t: float) -> void:
	for i in int(t * 60.0):
		await physics_frame


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	await sec(0.05)
	key(code, false)


func mouse(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = root.get_final_transform() * Vector2(640, 300)
	Input.parse_input_event(e)


func touch(at: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.pressed = down
	e.position = root.get_final_transform() * at
	Input.parse_input_event(e)


func button(id: String) -> Vector2:
	return (a.hud._melee_buttons[id]["button"] as Button).get_global_rect().get_center()


func start(hero: String) -> void:
	paused = false
	root.get_node("GameState").mace_hero = hero
	change_scene_to_file("res://scenes/mace_duel.tscn")
	await process_frame
	await process_frame
	a = current_scene
	p = a.player_archer
	o = a.opponent_archer
	o.is_ai = false
	await sec(0.3)


## Stand the two at a distance with full bars and nothing going on.
func reset(dist := 1.8) -> void:
	for f in [p, o]:
		f._enter("free")
		f._block_held = false
		f.blocking = false
		f._buffer = ""
		f.hp = f.max_hp
		f.stamina = 100.0
		f.rage = 0.0
		f.vajra_left = 0.0
		f.leap_cooldown = 0.0
		f._exhausted = false
		f.velocity = Vector3.ZERO
		f.set_move(Vector2.ZERO)
	p.global_position = Vector3(0, 0, dist * 0.5)
	o.global_position = Vector3(0, 0, -dist * 0.5)
	await sec(0.35)


func run() -> void:
	await process_frame
	await start("bhima")
	# Keys and mouse.
	var d0 := p.distance()
	key(KEY_W, true)
	await sec(0.6)
	key(KEY_W, false)
	check("W walks towards the opponent", p.distance() < d0 - 1.5, "%.1f -> %.1f m" % [d0, p.distance()])
	await reset(4.0)
	var x0 := p.global_position
	key(KEY_D, true)
	await sec(0.4)
	key(KEY_D, false)
	check("D steps to the right", (p.global_position - x0).x > 0.8, p.global_position - x0)
	await reset()
	mouse(MOUSE_BUTTON_LEFT, true)
	mouse(MOUSE_BUTTON_LEFT, false)
	await sec(0.1)
	check("left click starts the first combo hit", p.move_name == "light1" and p.state == "attack")
	await sec(0.35)
	check("it lands", o.hp < o.max_hp, o.hp)
	await reset()
	var seen := []
	for i in 80:
		if i % 9 == 0:
			p.press("light")
		await physics_frame
		if p.state == "attack" and (seen.is_empty() or seen[-1] != p.move_name):
			seen.append(p.move_name)
	check("mashing gives the three-hit combo", seen.slice(0, 3) == ["light1", "light2", "light3"], seen)
	check("all three hits count", p.stats["best_combo"] >= 3, p.stats["best_combo"])
	await reset()
	await tap(KEY_E)
	check("E is the heavy", p.move_name == "heavy")
	await sec(0.75)
	check("heavy staggers and hurts more", o.state == "stagger" and o.hp < o.max_hp - 140, o.max_hp - o.hp)
	await reset(7.0)
	await tap(KEY_SPACE)
	await sec(0.45)
	check("leap leaves the ground", p.global_position.y > 0.3, p.global_position.y)
	await sec(0.35)
	check("leap crosses 7 m and lands a hit", p.distance() < 3.0 and o.hp < o.max_hp, p.distance())
	await reset()
	var y := p.global_position
	await tap(KEY_Q)
	await sec(0.4)
	check("Q dodges away", (p.global_position - y).length() > 1.5, (p.global_position - y).length())

	# Guard.
	await reset()
	mouse(MOUSE_BUTTON_RIGHT, true)
	await sec(0.6)
	o.press("light")
	await sec(0.4)
	check("a held block takes most of the blow", p.max_hp - p.hp > 0.0 and p.max_hp - p.hp < 15.0 and p.state == "free", p.max_hp - p.hp)
	o.press("heavy")
	await sec(0.5)
	o.press("heavy")
	await sec(0.6)
	o.press("heavy")
	await sec(1.2)
	check("heavies break a guard", p._exhausted or p.state == "stagger", p.stamina)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await reset()
	check("block lets go", not p.blocking)
	o.press("light")
	await sec(0.15)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await sec(0.3)
	mouse(MOUSE_BUTTON_RIGHT, false)
	check("late block parries and staggers", p.stats["parries"] == 1 and o.state == "stagger" and p.hp == p.max_hp, o.state)
	await reset()
	o.press("heavy")
	await sec(0.42)
	await tap(KEY_CTRL)
	await sec(0.4)
	check("a timed dodge avoids a heavy", p.hp == p.max_hp, p.stats["evades"])
	await reset()
	p.stamina = 0.0
	p._regen_wait = 1.0
	p.press("heavy")
	await sec(0.2)
	check("no stamina, no heavy", p.state == "free")

	# Specials.
	await reset(3.0)
	await tap(KEY_R)
	check("special waits for rage", p.state == "free")
	p.rage = 100.0
	await tap(KEY_R)
	await sec(1.2)
	check("earthquake hits at a distance", p.move_name == "quake" and o.max_hp - o.hp > 200.0 and p.rage < 40.0, o.max_hp - o.hp)
	await reset()
	o.rage = 100.0
	o.press("special")
	await sec(1.3)
	check("diamond body is on", o.vajra_left > 0.0)
	p.press("heavy")
	await sec(0.75)
	var took := o.max_hp - o.hp
	check("it shrugs off a heavy", took < 60.0 and o.state != "stagger", took)
	await sec(0.6)
	p.press("light")
	await sec(0.3)
	p.press("light")
	await sec(0.6)
	check("the thigh strike breaks it", o.vajra_left == 0.0 and o.state == "stagger", o.max_hp - o.hp)

	# Bounds, bodies, pause, end.
	await reset(4.0)
	o.global_position = Vector3(0, 0, -14.8)
	p.set_move(Vector2(0, 1))
	key(KEY_W, true)
	await sec(4.0)
	key(KEY_W, false)
	check("bodies never overlap", p.distance() > 1.1, p.distance())
	key(KEY_S, true)
	await sec(8.0)
	key(KEY_S, false)
	check("the ring holds", Vector2(p.global_position.x, p.global_position.z).length() <= 15.01)
	a._toggle_pause()
	p._buffer = ""
	a._press("light")
	check("no attacks while paused", p._buffer == "" and paused)
	a._toggle_pause()
	await reset()
	o.hp = 5.0
	p.press("light")
	await sec(0.6)
	check("last blow wins", a.match_ended and o.is_dead and root.get_node("GameState").winner_id == "player", root.get_node("GameState").winner_id)
	await sec(3.0)
	check("winner still stands", not p.is_dead)

	# Touch, as Duryodhana, losing.
	await start("duryodhana")
	touch(Vector2(400, 200), true)
	touch(Vector2(400, 200), false)
	await sec(0.2)
	check("a touch shows the touch controls", a.hud.is_touch_mode())
	await reset()
	for t in [["light", "light1"], ["heavy", "heavy"], ["leap", "leap"]]:
		await reset(2.2)
		var at := button(t[0])
		touch(at, true)
		await sec(0.08)
		touch(at, false)
		check("touch " + t[0], p.move_name == t[1] and p.state == "attack", at)
		await sec(1.4)
	await reset(4.0)
	touch(button("block"), true, 1)
	await sec(0.2)
	check("touch block holds", p.blocking)
	touch(button("block"), false, 1)
	await sec(0.1)
	check("and releases", not p.blocking)
	touch(button("dodge"), true)
	await sec(0.05)
	touch(button("dodge"), false)
	check("touch dodge", p.state == "dodge")
	await reset(4.0)
	p.rage = 100.0
	touch(button("special"), true)
	await sec(0.1)
	touch(button("special"), false)
	check("touch special", p.move_name == "vajra")
	await reset(6.0)
	var stick: Vector2 = a.hud._joystick.get_global_rect().get_center()
	d0 = p.distance()
	touch(stick, true, 2)
	await physics_frame
	var g := InputEventScreenDrag.new()
	g.index = 2
	g.position = root.get_final_transform() * (stick + Vector2(0, -60))
	Input.parse_input_event(g)
	await sec(0.6)
	touch(stick, false, 2)
	check("joystick up walks in", p.distance() < d0 - 1.0, p.distance())
	await reset()
	p.hp = 5.0
	o.press("light")
	await sec(0.6)
	check("losing works", a.match_ended and root.get_node("GameState").winner_id == "opponent")
	await start("bhima")
	a.time_remaining = 0.2
	p.hp = 500.0
	await sec(0.6)
	check("time up goes to the healthier fighter", a.match_ended and root.get_node("GameState").winner_id == "opponent", root.get_node("GameState").winner_id)
	print("MACE PLAYTEST  %d passed, %d failed" % [ok, bad])
	quit(1 if bad else 0)
