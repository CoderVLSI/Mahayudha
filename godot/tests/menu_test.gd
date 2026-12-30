extends SceneTree
## Every line of the main menu, by mouse, keyboard and touch, and the screens behind it.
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

## Models load on other threads, in real time and not in game time.
func on_field(role: String, hero: String) -> bool:
	var end := Time.get_ticks_msec() + 8000
	while current_scene.stage._hero[role] != hero and Time.get_ticks_msec() < end:
		await process_frame
	return current_scene.stage._hero[role] == hero

func mid(c: Control) -> Vector2:
	return root.get_final_transform() * c.get_global_rect().get_center()

## Every button and picture must lie inside the window.
func fits(what: String) -> void:
	var bad := []
	for c: Control in current_scene.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and (c is BaseButton or c is Label or c is LineEdit) and not Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(c.get_global_rect()):
			bad.append(c)
	ok(bad.is_empty(), "%s fits a %d x %d window %s" % [what, root.size.x, root.size.y, bad])

func screens() -> void:
	var gs := root.get_node("GameState")
	gs.set_player_character("arjuna")
	gs.set_opponent_character("bhishmacharya")
	gs.set_equipped_astras(["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"])
	await menu()
	var field: Node = current_scene._stage
	await click(at("WARRIORS"))
	await wait(60)
	var w := current_scene
	ok(w.stage == field, "the battlefield stays while the screens change")
	await click(mid(w._tiles["karna"]))
	var there: bool = await on_field("you", "karna")
	ok(gs.selected_player_char == "karna" and w._name.text == "Karna" and there, "a tapped portrait puts that archer on the field")
	await click(mid(w._tabs["foe"]))
	await tap(mid(w._tiles["ashwatthama"]))
	there = await on_field("foe", "ashwatthama")
	ok(gs.selected_opponent_char == "ashwatthama" and there and gs.selected_player_char == "karna", "YOUR RIVAL changes only the rival")
	for i in 4:  # mash the choice: only the last one counts
		w._pick(["arjuna", "kripacharya", "dronacharya", "bhishmacharya"][i])
		await wait(1)
	there = await on_field("foe", "bhishmacharya")
	await wait(30)
	ok(there and field.find_children("*", "", false, false).filter(func(n: Node) -> bool: return n is HeroRig and not n is MaceRig).size() == 2, "quick choices leave one archer and one rival")
	await key(KEY_ESCAPE)
	await wait(40)
	ok(current_scene.scene_file_path.ends_with("main_menu.tscn"), "Escape goes back")
	await click(at("DIVINE ASTRAS"))
	await wait(60)
	var a := current_scene
	await click(mid(a._tiles["vajrastra"]))
	await wait(30)
	ok(a._shown == "vajrastra" and not gs.selected_astras.has("vajrastra"), "a tap shows an astra")
	await click(mid(a._equip))
	ok(gs.selected_astras[0] == "vajrastra" and a._slot == 1, "TAKE puts it in the chosen place and moves on")
	await click(mid(a._tiles["vajrastra"]))
	ok(gs.selected_astras[1] == "varunastra", "a tap on a carried astra only shows it")
	await click(mid(a._equip))
	ok(gs.selected_astras == ["varunastra", "vajrastra", "nagastra", "indrastra", "brahmastra"], "an astra already carried swaps places")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768)]:
		root.size = size
		for scene: String in ["char_select", "astra_select", "multiplayer_lobby"]:
			change_scene_to_file("res://scenes/%s.tscn" % scene)
			await wait(12)
			fits(scene)
	root.size = Vector2i(1280, 720)
	await wait(3)
	await click(mid(current_scene._choose.find_children("*", "Button", true, false)[1]))
	ok(current_scene._status.text.begins_with("Type the code"), "JOIN without a code explains itself")
	gs.game_mode = "multiplayer"
	change_scene_to_file("res://scenes/char_select.tscn")
	await wait(12)
	current_scene.start_battle()
	await wait(50)
	ok(current_scene.scene_file_path.ends_with("arena.tscn") and gs.game_mode == "solo_ai", "TO BATTLE starts a duel against the computer")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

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
	root.get_node("Campaign").save_path = "user://menu_test.cfg"
	for spec in [["THE EIGHTEEN DAYS", "war"], ["BHAGAVAD GITA", "gita"], ["ARCHERY DUEL", "arena"], ["WARRIORS", "char_select"], ["DIVINE ASTRAS", "astra_select"], ["PLAY WITH A FRIEND", "multiplayer_lobby"]]:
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
	var audio := root.get_node("AudioManager")
	var was: float = audio.music_volume
	ok(audio._music != null and audio._music.bus == "Music", "the menu has music")
	current_scene._music_slider.value = 0.35
	ok(is_equal_approx(audio.music_volume, 0.35) and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) + 6.02) < 0.1, "the music has a volume of its own")
	current_scene._music_slider.value = was
	await key(KEY_ESCAPE)
	ok(not current_scene._settings_overlay.visible, "Escape closes settings")
	await menu()
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	ok(current_scene._items[2].has_focus() and current_scene._stage.shot == "mace", "arrow key moves the choice and the camera")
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
	await screens()
	print("MENU TEST  %d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)
