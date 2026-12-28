extends SceneTree
## Every line of the main menu, by mouse, keyboard and touch.
## godot4 --headless --path godot --fixed-fps 60 --script res://tests/menu_test.gd
var fails := 0
var checks := 0

func _init() -> void:
	run()

func ok(c: bool, what: String) -> void:
	checks += 1
	fails += int(not c)
	print("PASS  " if c else "FAIL  ", what)

func wait(n: int) -> void:
	for i in n:
		await process_frame

func menu() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait(90)

func at(label: String) -> Vector2:
	for i: MenuItem in current_scene._items:
		if i.label == label:
			return root.get_final_transform() * (i.get_global_rect().position + Vector2(60, i.size.y * 0.5))
	return Vector2.ZERO

func click(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	Input.parse_input_event(m)
	await wait(3)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		Input.parse_input_event(e)
		await wait(3)

func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await wait(2)

func tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = p
		Input.parse_input_event(e)
		await wait(3)

func run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	for spec in [["ARCHERY DUEL", "arena"], ["WARRIORS", "char_select"], ["DIVINE ASTRAS", "astra_select"], ["PLAY WITH A FRIEND", "multiplayer_lobby"]]:
		await menu()
		await click(at(spec[0]))
		await wait(50)
		ok(current_scene and current_scene.scene_file_path.ends_with(spec[1] + ".tscn"), "click opens: " + spec[0])
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await menu()
	await click(at("MACE DUEL"))
	ok(current_scene.has_node("MaceSelect"), "click opens: MACE DUEL")
	await key(KEY_ESCAPE)
	await wait(3)
	ok(not current_scene.has_node("MaceSelect"), "Escape closes it")
	await click(at("SETTINGS"))
	ok(current_scene._settings_overlay.visible, "click opens: SETTINGS")
	await key(KEY_ESCAPE)
	ok(not current_scene._settings_overlay.visible, "Escape closes settings")
	await menu()
	await key(KEY_DOWN)
	ok(current_scene._items[1].has_focus() and current_scene._stage.shot == "mace", "arrow key moves the choice and the camera")
	await key(KEY_ENTER)
	ok(current_scene.has_node("MaceSelect"), "Enter confirms")
	await menu()
	await tap(at("WARRIORS"))
	await wait(50)
	ok(current_scene and current_scene.scene_file_path.ends_with("char_select.tscn"), "tap opens: WARRIORS")
	await menu()
	var s: String = current_scene._stage.shot
	await wait(60 * 15)
	ok(current_scene._stage.shot != s, "the camera tours the field when nobody chooses")
	print("MENU TEST  %d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)
