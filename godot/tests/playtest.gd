extends SceneTree
## Automated playtest: drives the real arena with real input events.
## godot --headless --path godot --fixed-fps 60 --script res://tests/playtest.gd [-- matches=6]

var a: Node
var p: Node
var o: Node
var fails := 0
var checks := 0


func _init() -> void:
	run()


func ok(cond: bool, what: String, detail: Variant = "") -> void:
	checks += 1
	if not cond:
		fails += 1
	print("%s  %s  %s" % ["PASS" if cond else "FAIL", what, detail])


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


func lmb(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = Vector2(640, 330)
	Input.parse_input_event(e)


func look(rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = root.get_final_transform().basis_xform(rel)  # window pixels, like touches below
	e.position = Vector2(640, 330)
	Input.parse_input_event(e)


# Raw events are in window pixels; the headless window is only 64 px wide.
func touch(i: int, down: bool, pos: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.pressed = down
	e.position = root.get_final_transform() * pos
	Input.parse_input_event(e)


func drag(i: int, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = root.get_final_transform() * pos
	e.relative = root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)


func arena(hero := "arjuna", foe := "bhishmacharya", passive := true) -> void:
	var gs := root.get_node("GameState")
	gs.set_player_character(hero)
	gs.set_opponent_character(foe)
	change_scene_to_file("res://scenes/arena.tscn")
	await process_frame
	await process_frame
	a = current_scene
	p = a.player_archer
	o = a.opponent_archer
	if passive:
		o.is_ai = false
	await sec(1.0)
	fresh()


func fresh() -> void:
	for n in get_nodes_in_group("projectiles"):
		n.queue_free()
	for h in [p, o]:
		h.hp = h.max_hp
		h.energy = h.max_energy
		h.quiver = 12
		h.is_reloading = false
		h.stun_timer = 0.0
		h.stun_immunity = 0.0
		h.burn_timer = 0.0
		h.poison_timer = 0.0
		h.slow_timer = 0.0
		h.slow_factor = 1.0
		h.knockback_vel = Vector3.ZERO
		h.velocity = Vector3.ZERO
		h.dodge_cooldown = 0.0
		h.astra_uses.clear()
		for i in 5:
			h.astra_cooldowns[i] = 0.0
	p.global_position = a.PLAYER_SPAWN
	o.global_position = a.OPPONENT_SPAWN
	a.camera_yaw_offset = 0.0
	a.camera_pitch_offset = 0.0


func shot(hold: float) -> float:
	var h: float = o.hp
	lmb(true)
	await sec(hold)
	lmb(false)
	await sec(1.2)
	return h - o.hp


func run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	var only_duels := false
	for s in OS.get_cmdline_user_args():
		if s.begins_with("level="):  # duels only, at that difficulty
			root.get_node("GameState").difficulty = int(s.trim_prefix("level="))
			only_duels = true
	var parts := {"screens": screens, "bow": bow, "controls": controls, "astras": astras, "phone": phone, "endings": endings}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("only="):  # some parts, so several runs can share the work: only=bow,phone
			var want := s.trim_prefix("only=").split(",")
			for k in parts.keys():
				if k not in want:
					parts.erase(k)
	if not only_duels:
		for k in parts:
			await parts[k].call()
	var matches := 6
	for s in OS.get_cmdline_user_args():
		if s.begins_with("matches="):
			matches = int(s.trim_prefix("matches="))
	await duels(matches)
	print("RESULT %d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


func screens() -> void:
	for s in ["main_menu", "char_select", "astra_select", "multiplayer_lobby", "arena"]:
		ok(change_scene_to_file("res://scenes/%s.tscn" % s) == OK, "scene opens: " + s)
		await sec(0.5)
		ok(current_scene != null, "scene running: " + s)
	for h in root.get_node("GameState").CHARACTER_ORDER:
		await arena(h, "arjuna")
		ok(p._rig != null and p._rig.skeleton != null, "hero loads rigged: " + h)


func bow() -> void:
	await arena()
	lmb(true)
	await sec(0.45)
	var half: float = p.get_draw_ratio()
	var pull_half: float = p._rig.pose._pull
	await sec(0.6)
	ok(half > 0.3 and half < 0.8 and p.get_draw_ratio() >= 1.0, "bow draws gradually to full", "%.2f -> %.2f" % [half, p.get_draw_ratio()])
	ok(p._rig.pose.nocked and p._rig.pose._pull > 0.3, "string is pulled back with arrow nocked", "%.2f m -> %.2f m" % [pull_half, p._rig.pose._pull])
	var h: float = o.hp
	lmb(false)
	await sec(0.12)
	ok(not p._rig.pose.nocked, "string snaps back on release")
	await sec(1.0)
	ok(o.hp < h, "centred full draw hits a still target at spawn range", "%d dmg" % (h - o.hp))
	for d in [6.0, 14.0, 24.0, 40.0]:
		fresh()
		var dir: Vector3 = (o.global_position - p.global_position).normalized()
		o.global_position = p.global_position + dir * d
		await sec(0.5)
		var dmg := await shot(1.0)
		var weak := await shot(0.2)
		ok(dmg > 0.0 and weak > 0.0, "hits at %d m" % d, "full %d, quick tap %d" % [dmg, weak])
	fresh()
	await sec(0.3)
	var perfect0: int = p.stats["perfect"]
	lmb(true)
	while p.get_draw_ratio() < 1.0:
		await physics_frame
	await sec(0.1)
	lmb(false)
	await sec(0.1)
	ok(p.stats["perfect"] == perfect0 + 1, "releasing on the flash is a perfect shot")
	fresh()
	await sec(0.3)
	perfect0 = p.stats["perfect"]
	await shot(2.2)
	ok(p.stats["perfect"] == perfect0, "holding too long is not perfect")


func controls() -> void:
	await arena()
	var f0: Vector3 = -a.camera.global_basis.z
	for i in 20:
		look(Vector2(8, 0))
		await physics_frame
	ok(f0.signed_angle_to(-a.camera.global_basis.z, Vector3.UP) < -0.15, "mouse turns the aim right", "%.0f deg" % rad_to_deg(f0.angle_to(-a.camera.global_basis.z)))
	ok(await shot(1.0) == 0.0, "aiming away from the target misses")
	fresh()
	var y0: float = a.camera.global_basis.z.y
	for i in 12:
		look(Vector2(0, -8))
		await physics_frame
	ok(a.camera.global_basis.z.y < y0 - 0.05, "mouse up aims up")
	fresh()
	# Raise the crosshair to the head.
	await sec(0.4)
	for i in 80:
		if p.aim_world_point.y > o.global_position.y + 1.68:
			break
		look(Vector2(0, -1))
		await sec(0.08)  # the camera glides after the mouse
	var hs: int = p.stats["headshots"]
	var aim_y: float = p.aim_world_point.y
	var at := [0.0]
	var watch := func(n: Node) -> void:
		if n.has_signal("hit_target"):
			n.hit_target.connect(func(_t, _d, _i, pos): at[0] = pos.y)
	node_added.connect(watch)
	var dealt: float = await shot(1.0)
	node_added.disconnect(watch)
	ok(p.stats["headshots"] == hs + 1, "aiming at the head scores a headshot", "aim %.2f m -> %.2f m, hit at %.2f m, %d dmg" % [aim_y, p.aim_world_point.y, at[0], dealt])
	fresh()
	for d in [[KEY_W, "forward"], [KEY_S, "back"], [KEY_A, "left"], [KEY_D, "right"]]:
		fresh()
		await sec(0.2)
		var from: Vector3 = p.global_position
		var b: Basis = a.camera.global_basis
		key(d[0], true)
		await sec(0.4)
		key(d[0], false)
		var m: Vector3 = p.global_position - from
		var want: Vector3 = {"forward": -b.z, "back": b.z, "left": -b.x, "right": b.x}[d[1]]
		ok(m.length() > 1.0 and m.normalized().dot(Vector3(want.x, 0, want.z).normalized()) > 0.8, "walks " + d[1], "%.1f m" % m.length())
	fresh()
	await sec(0.3)
	await tap(KEY_SHIFT)
	await sec(0.15)
	ok(p.global_position.y > 0.3, "jumps", "%.1f m" % p.global_position.y)
	await sec(0.8)
	var from2: Vector3 = p.global_position
	await tap(KEY_Q)
	await sec(0.3)
	ok(p.global_position.distance_to(from2) > 3.0, "dodge rolls", "%.1f m" % p.global_position.distance_to(from2))
	fresh()
	lmb(true)
	await sec(0.1)
	lmb(false)
	await sec(0.05)
	lmb(true)
	await sec(0.6)
	ok(p.is_drawing, "holding through the shot cooldown keeps drawing")
	p.stun_timer = 0.5
	await sec(0.1)
	lmb(false)
	await sec(0.8)
	ok(not p.is_drawing, "bow never gets stuck after a stun")
	p.quiver = 1
	await shot(0.3)
	ok(p.is_reloading or p.quiver == 12, "empty quiver reloads by itself")
	await sec(1.0)
	ok(p.quiver == 12, "quiver refilled")
	fresh()
	var t: float = a.time_remaining
	await tap(KEY_ESCAPE)
	await sec(0.1)
	var pos: Vector3 = p.global_position
	key(KEY_W, true)
	await sec(0.6)
	key(KEY_W, false)
	ok(paused and p.global_position.is_equal_approx(pos) and t - a.time_remaining < 0.2, "pause freezes the battle")
	ok(a.hud._pause_overlay.visible, "pause menu is shown")
	await tap(KEY_ESCAPE)
	await sec(0.2)
	ok(not paused, "resumes")


func astras() -> void:
	await arena()
	var gs := root.get_node("GameState")
	for id in gs.ASTRA_ORDER:
		fresh()
		await sec(0.3)
		var d: Dictionary = gs.ASTRAS[id]
		p.equipped_astras[0] = id
		p.poison_timer = 3.0 if d.get("cleanse", false) else 0.0
		p.poison_dps = 1.0
		o.energy = 50.0
		var h: float = o.hp
		var at: Vector3 = o.global_position
		await tap(KEY_1)
		var got := {}
		for i in 200:
			await physics_frame
			if o.stun_timer > 0.0: got["stun"] = true
			if o.burn_timer > 0.0: got["burn"] = true
			if o.poison_timer > 0.0: got["poison"] = true
			if o.slow_timer > 0.0: got["slow"] = true
			if p.poison_timer <= 0.0: got["cleanse"] = true
		var good: bool = h - o.hp > 0.0
		for e in [["stun_duration", "stun"], ["burn_duration", "burn"], ["poison_duration", "poison"], ["slow_duration", "slow"]]:
			if d[e[0]] > 0.0 and not got.has(e[1]):
				good = false
		if d.get("cleanse", false) and not got.has("cleanse"):
			good = false
		if d.get("energy_drain", 0.0) > 0.0 and o.energy > 50.0 + o.energy_regen * 3.6 - 20.0:
			good = false
		ok(good, "astra " + id, "%d dmg %s" % [h - o.hp, got.keys()])
		ok(ResourceLoader.exists(d["icon_path"]), "icon exists: " + id)
	var own := 0
	for id in gs.ASTRAS:
		var shaft := HeroRig.astra_arrow(id)
		own += int(shaft != null)
		if shaft:
			shaft.free()
	ok(own == 8, "eight astras have an arrow of their own", own)
	ok(p.equipped_astras.size() == 5, "five astra slots")
	var poses := {}
	for id in gs.ASTRA_ORDER:
		ok(AstraGestures.ALL.has(id) and VFXSpawner.ASTRA_PALETTES.has(id), "own gesture and colours: " + id)
		poses[str(AstraGestures.sample(id, AstraGestures.windup(id)))] = true
	ok(poses.size() == gs.ASTRA_ORDER.size(), "every astra has a pose of its own", poses.size())
	fresh()
	p.equipped_astras[0] = "vasavishakti"
	ok(p.trigger_astra(0), "Vasavi Shakti can be thrown")
	p.astra_cooldowns[0] = 0.0
	p.energy = 100.0
	ok(not p.can_cast_astra(0), "Vasavi Shakti works only once per battle")
	fresh()
	await sec(0.5)
	o._spawn_projectile(o.global_position + Vector3(0, 1.5, 0), (p.global_position - o.global_position).normalized(), 1.0, "")
	p.equipped_astras[0] = "vayavyastra"
	p.trigger_astra(0)
	await sec(1.5)
	ok(p.hp == p.max_hp, "Vayavyastra scatters incoming arrows")


func phone() -> void:
	await arena()
	a.hud.set_mobile_controls_visible(true)
	a._set_combat_input(true)
	await sec(0.3)
	var js: Vector2 = a.hud._joystick.get_global_rect().get_center()
	var fb: Vector2 = a.hud._fire_charge_ring.get_global_rect().get_center()
	touch(0, true, js)
	drag(0, js + Vector2(40, 0), Vector2(40, 0))
	await sec(0.3)
	ok(p.touch_move_vec.length() > 0.4, "touch joystick moves", p.touch_move_vec)
	ok(not p.is_drawing, "joystick does not draw the bow")
	touch(1, true, fb)
	await sec(0.5)
	ok(p.is_drawing and p.velocity.length() > 1.0, "fires with one thumb while moving with the other")
	var yaw: float = a.camera_yaw_offset
	drag(1, fb + Vector2(-60, 0), Vector2(-60, 0))
	await sec(0.1)
	ok(a.camera_yaw_offset != yaw, "sliding the fire thumb adjusts aim")
	ok(a.hud._fire_charge_ring.held and a.hud._fire_charge_ring._knob.x < -5.0, "the fire knob follows the thumb")
	var q: int = p.quiver
	touch(1, false, fb + Vector2(-200, 0))
	await sec(0.1)
	ok(p.quiver == q - 1, "lifting the thumb looses the arrow, even off the button")
	touch(0, false, js)
	await sec(0.1)
	ok(p.touch_move_vec == Vector2.ZERO, "joystick releases")
	ok(not a.hud._fire_charge_ring.held and a.hud._fire_charge_ring._knob == Vector2.ZERO, "the fire knob springs back")
	for b in a.hud._bow_cluster.get_children():
		if b.sign_id in ["jump", "dodge"]:
			var got := [0]
			var count := func() -> void: got[0] += 1
			var sig: Signal = a.hud.jump_pressed if b.sign_id == "jump" else a.hud.dodge_pressed
			sig.connect(count)
			touch(3, true, b.get_global_rect().get_center())
			await sec(0.05)
			touch(3, false, b.get_global_rect().get_center())
			sig.disconnect(count)
			ok(got[0] == 1, b.sign_id + " button works by touch, once", got[0])
			await sec(1.2)
	var slot: Vector2 = (a.hud._astra_slots[1]["panel"] as Control).get_global_rect().get_center()
	touch(0, true, slot)
	await sec(0.05)
	touch(0, false, slot)
	await sec(0.05)
	ok(p.astra_cooldowns[1] > 0.0, "astra button casts by touch")
	await astra_aiming(slot)
	touch(2, true, Vector2(900, 250))
	yaw = a.camera_yaw_offset
	drag(2, Vector2(950, 250), Vector2(50, 0))
	await sec(0.05)
	ok(a.camera_yaw_offset != yaw, "swiping the right side aims")
	touch(2, false, Vector2(950, 250))
	a._toggle_pause()
	ok(Input.emulate_mouse_from_touch, "menus are tappable while paused")
	a._toggle_pause()


## Hold an astra to aim it, call it off, press too early, press in vain.
func astra_aiming(slot: Vector2) -> void:
	fresh()
	await sec(0.8)
	var yaw: float = a.camera_yaw_offset
	touch(0, true, slot)
	await sec(0.3)
	ok(p.aiming_slot == 1 and p.astra_cooldowns[1] <= 0.0, "holding an astra aims it instead of casting")
	ok(a._astra_aim != null and a._astra_aim.visible and a.hud._cancel_zone.visible, "aiming shows the marker and the cancel zone")
	for i in 6:
		drag(0, slot + Vector2(-20, 0) * (i + 1), Vector2(-20, 0))
		await sec(0.03)
	ok(a.camera_yaw_offset != yaw, "sliding the astra thumb steers the aim", a.camera_yaw_offset - yaw)
	touch(0, false, slot + Vector2(-120, 0))
	await sec(0.05)
	ok(p.astra_cooldowns[1] > 0.0 and p.aiming_slot < 0 and not a._astra_aim.visible and not a.hud._cancel_zone.visible, "lifting the thumb casts it")
	fresh()
	await sec(0.8)
	var out: Vector2 = a.hud._cancel_zone.get_global_rect().get_center()
	touch(0, true, slot)
	await sec(0.3)
	drag(0, out, out - slot)
	await sec(0.05)
	touch(0, false, out)
	await sec(0.05)
	ok(p.astra_cooldowns[1] <= 0.0 and p.aiming_slot < 0 and p.energy >= p.max_energy - 1.0, "the cancel zone calls the astra off")
	touch(0, true, slot)
	await sec(0.2)
	a._toggle_pause()
	a._toggle_pause()
	ok(p.astra_cooldowns[1] <= 0.0 and p.aiming_slot < 0, "pausing does not cast a held astra")
	fresh()
	p.astra_cooldowns[1] = 0.25
	touch(0, true, slot)
	await sec(0.03)
	touch(0, false, slot)
	await sec(0.03)
	ok(p.astra_cooldowns[1] < 0.3, "an early press waits", p.astra_cooldowns[1])
	await sec(0.4)
	ok(p.astra_cooldowns[1] > 1.0, "and casts the moment the astra is ready", p.astra_cooldowns[1])
	fresh()
	p.energy = 0.0
	touch(0, true, slot)
	await sec(0.05)
	touch(0, false, slot)
	ok(p.astra_cooldowns[1] <= 0.0 and a.hud._feedback_lbl.text == "NOT ENOUGH ENERGY", "a refused astra says why", a.hud._feedback_lbl.text)
	fresh()
	p.dodge_cooldown = 0.25
	p.trigger_dodge()
	ok(not p.is_dodging, "an early dodge waits")
	await sec(0.32)
	ok(p.is_dodging or p.dodge_cooldown > 1.0, "and rolls the moment it can")
	await sec(0.6)
	var g := [1e9, 0.0]
	var boxes: Array[Control] = [a.hud._fire_charge_ring, a.hud._reload_btn]
	boxes.append_array(a.hud._bow_cluster.get_children().filter(func(c: Node) -> bool: return c != a.hud._fire_charge_ring))
	for s in a.hud._astra_slots:
		boxes.append(s["panel"])
	for i in boxes.size():
		for j in i:
			g[0] = minf(g[0], boxes[i].get_global_rect().get_center().distance_to(boxes[j].get_global_rect().get_center()) - (boxes[i].size.x + boxes[j].size.x) * 0.5)
	ok(g[0] >= 6.0, "no two thumb buttons touch", g[0])


func endings() -> void:
	for w in ["player", "opponent", "draw"]:
		await arena()
		if w == "draw":
			a.time_remaining = 0.05
		else:
			(o if w == "player" else p)._die("")
		await sec(2.4)
		var title: String = a.hud._result_title.text
		ok(a.match_ended and a.hud._result_overlay.visible and title == {"player": "VICTORY", "opponent": "DEFEAT", "draw": "DRAW"}[w], "ending: " + w, title)
	a.hud.rematch_requested.emit()
	await sec(0.6)
	ok(current_scene.match_active and not current_scene.match_ended, "rematch starts a new battle")
	current_scene._on_menu_requested()
	await sec(0.5)
	ok(current_scene.name.to_lower().contains("menu") and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "returns to menu with a visible cursor")


## Full battles against the AI with a middling human-like bot on the controls.
func duels(n: int) -> void:
	var order: Array = root.get_node("GameState").CHARACTER_ORDER
	var wins := 0
	var total := 0.0
	var acc := 0.0
	for i in n:
		await arena(order[i % 6], order[(i * 2 + 3) % 6], false)
		var strafe := KEY_D
		var next_turn := 0.0
		var hold := 0.0
		var t := 0.0
		while not a.match_ended and t < 299.0:
			var dt := 1.0 / 60.0
			t += dt
			next_turn -= dt
			if next_turn <= 0.0:
				key(strafe, false)
				strafe = [KEY_A, KEY_D, KEY_W, KEY_S].pick_random()
				key(strafe, true)
				next_turn = randf_range(0.6, 1.5)
				# A person's aim wanders and re-centres with some error.
				a.camera_yaw_offset = randfn(0.0, 0.022)
				a.camera_pitch_offset = randfn(0.0, 0.012)
			hold -= dt
			if hold <= 0.0:
				if p.is_drawing:
					lmb(false)
					hold = 0.12
				else:
					lmb(true)
					hold = randf_range(0.55, 1.25)
			if randf() < dt * 0.22:
				var k: Key = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5].pick_random()
				key(k, true)
				key(k, false)
			if randf() < dt * 0.25:
				key(KEY_Q, true)
				key(KEY_Q, false)
			await physics_frame
		key(strafe, false)
		lmb(false)
		var won: bool = p.hp > o.hp
		wins += int(won)
		total += t
		var ac: float = 100.0 * p.stats["hit"] / maxf(1.0, p.stats["fired"])
		acc += ac
		print("DUEL %s vs %s: %s in %ds  me %d%% hp, foe %d%% hp  accuracy %d%% (AI %d%%)  perfect %d  evades %d/%d" % [p.character_id, o.character_id, "WIN" if won else "LOSS", t, 100 * p.hp / p.max_hp, 100 * o.hp / o.max_hp, ac, 100.0 * o.stats["hit"] / maxf(1.0, o.stats["fired"]), p.stats["perfect"], p.stats["evaded"], o.stats["evaded"]])
		ok(a.match_ended, "duel finished")
	if n:
		print("SUMMARY bot won %d/%d, average duel %ds, average accuracy %d%%" % [wins, n, total / n, acc / n])
