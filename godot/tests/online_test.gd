extends SceneTree
## One side of a real online duel; tools/online_test.sh starts the server and both sides.
## godot4 --headless --path godot --script res://tests/online_test.gd -- host|guest <file for the code>
var fails := 0
var me := ""

func _init() -> void:
	run()

func ok(c: bool, what: String) -> void:
	fails += int(not c)
	print("PASS  " if c else "FAIL  ", me, ": ", what)

func until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if test.call():
			return true
		await process_frame
	return false

func run() -> void:
	Engine.max_fps = 60
	await process_frame
	me = OS.get_cmdline_user_args()[0]
	var file: String = OS.get_cmdline_user_args()[1]
	var host := me == "host"
	var gs := root.get_node("GameState")
	gs.set_player_character("karna" if host else "arjuna")
	change_scene_to_file("res://scenes/multiplayer_lobby.tscn")
	await until(func() -> bool: return current_scene != null and current_scene.stage != null, 20)
	var lobby := current_scene
	lobby._name_edit.text = me.capitalize()
	if host:
		lobby._host()
		ok(await until(func() -> bool: return lobby._code.text.length() >= 4, 10), "gets a code")
		FileAccess.open(file, FileAccess.WRITE).store_string(lobby._code.text)
	else:
		await until(func() -> bool: return FileAccess.file_exists(file) and not FileAccess.get_file_as_string(file).is_empty(), 25)
		lobby._code_edit.text = FileAccess.get_file_as_string(file).to_lower()
		lobby._join()
	ok(await until(func() -> bool: return lobby._friend_here, 30), "sees the friend")
	ok(gs.opponent_name == ("Guest" if host else "Host") and gs.selected_opponent_char == ("arjuna" if host else "karna"), "knows the friend's name and hero")
	await until(func() -> bool: return lobby.stage._hero["foe"] == gs.selected_opponent_char, 10)
	ok(lobby.stage.rival.visible and lobby.stage._hero["foe"] == gs.selected_opponent_char, "the friend's hero stands on the field")
	if not host:
		await create_timer(1.0).timeout
		ok(is_instance_valid(lobby) and current_scene == lobby, "nothing starts until both pressed START")
	lobby._ready_up()
	ok(await until(func() -> bool: return current_scene and current_scene.name == "Arena" and current_scene.get("opponent_archer") != null, 30), "the duel opens")
	var arena := current_scene
	var a: Node3D = arena.player_archer
	var b: Node3D = arena.opponent_archer
	ok(b.is_remote and a.global_position.distance_to(b.global_position) > 10.0, "stands opposite the friend, %.0f m away" % a.global_position.distance_to(b.global_position))
	ok(await until(func() -> bool: return arena.match_active, 15), "the duel begins")
	var from := b.global_position
	if host:
		await create_timer(1.0).timeout
		a.global_position += Vector3(3, 0, 0)
	else:
		ok(await until(func() -> bool: return b.global_position.distance_to(from) > 1.5, 10), "sees the friend move")
	var full: float = a.max_hp
	if host:
		await create_timer(1.0).timeout
		for i in 3:
			var chest := b.global_position + Vector3(0, 1.2, 0)
			var from_close: Vector3 = chest + (a.global_position - b.global_position).normalized() * 3.0
			a.fired_arrow.emit(from_close, (chest - from_close).normalized(), 1.2, "")
			await create_timer(0.4).timeout
		ok(await until(func() -> bool: return b.hp < b.max_hp, 8), "sees the friend's health fall")
	else:
		ok(await until(func() -> bool: return a.hp < full, 10), "feels the friend's arrow")
	await create_timer(1.5).timeout
	if host:
		ok(await until(func() -> bool: return arena.match_ended, 15), "wins when the friend leaves")
	print("ONLINE ", me, "  failed: ", fails)
	quit(1 if fails else 0)
