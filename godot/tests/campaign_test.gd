extends SceneTree
## The war of eighteen days and the Gita: the words, the saving, the screens, the cutscenes, the battles.
## godot4 --headless --path godot --fixed-fps 60 --script res://tests/campaign_test.gd [-- only=words,progress,screens,story,flow]
## How hard are the days? A bot with a wandering aim plays them: -- bots=1,2,3 n=4 level=1
var fails := 0
var checks := 0
var war: Node
var gs: Node
var _days := [1, 19]

func _init() -> void:
	run()

func ok(c: bool, what: String, detail: Variant = "") -> void:
	checks += 1
	fails += int(not c)
	print("PASS  " if c else "FAIL  ", what, "  ", detail)

func wait(n: int) -> void:
	for i in n:
		await process_frame

func until(cond: Callable, ms := 20000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while not cond.call() and Time.get_ticks_msec() < end:
		await process_frame
	return cond.call()

func on(scene: String) -> bool:
	return current_scene != null and current_scene.scene_file_path.ends_with("/%s.tscn" % scene)

func open(scene: String, frames := 12) -> Node:
	change_scene_to_file("res://scenes/%s.tscn" % scene)
	await wait(frames)
	return current_scene

func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * at
		Input.parse_input_event(e)
		await wait(3)

func touch(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = down
		e.position = root.get_final_transform() * at
		Input.parse_input_event(e)
		await wait(3)

func run() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	war = root.get_node("Campaign")
	gs = root.get_node("GameState")
	war.save_path = "user://campaign_test_%d.cfg" % OS.get_process_id()
	war.load_all()
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if args.has("days"):
		_days = [int(args["days"].get_slice("-", 0)), int(args["days"].get_slice("-", 1))]
	if args.has("bots"):
		await bots(args["bots"].split(","), int(args.get("n", "4")), int(args.get("level", "1")))
	else:
		for part: String in String(args.get("only", "words,progress,screens,story,flow")).split(","):
			await call(part)
		print("CAMPAIGN TEST  %d checks, %d failed" % [checks, fails])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(war.save_path))
	quit(1 if fails else 0)


func words() -> void:
	var total := 0
	var bad := []
	var glyphs := {}
	var fonts: Array[Font] = [load("res://assets/fonts/font_body.ttf"), load("res://assets/fonts/font_sanskrit.ttf")]
	for c in range(1, 19):
		var ch: Dictionary = war.gita(c)
		if ch["verses"].size() != war.CHAPTERS[c - 1]:
			bad.append(c)
		for i in ch["verses"].size():
			var v: Dictionary = ch["verses"][i]
			total += 1
			for k in ["by", "sa", "ia", "en", "be", "hi", "w"]:
				if not v.has(k) or v[k].is_empty():
					bad.append("%d.%d %s" % [c, i + 1, k])
			for s: String in v["sa"] + v["ia"] + [v["en"], v["be"], v["hi"]] + v["w"].map(func(w: Array) -> String: return "".join(w)):
				for g in s:
					glyphs[g.unicode_at(0)] = true
	ok(total == 700 and bad.is_empty(), "the Gita is whole: 700 verses, each with every reading", bad.slice(0, 5))
	var lost := glyphs.keys().filter(func(g: int) -> bool: return g > 32 and g != 0x200D and g != 0x200C and not fonts.any(func(f: Font) -> bool: return f.has_char(g)))
	ok(lost.is_empty(), "every letter of it can be drawn", lost)
	var unseen := []  # who speaks a verse is who we see
	for d in WarDays.DAYS.size():
		var lines: Array = WarDays.DAYS[d]["before"] + WarDays.DAYS[d]["after"]
		for b: Dictionary in WarDays.DAYS[d]["battles"]:
			lines += b.get("lead", [])
		for l: Array in lines:
			if l[0] == "@":
				var by: String = load("res://scripts/cutscene.gd").voice_of(l)
				if by != "sanjaya" and not "shot:form_" in (l[2] if l.size() > 2 else "") and not ("@" + by) in (l[2] if l.size() > 2 else ""):
					unseen.append("day %d %s by %s: %s" % [d + 1, l[1], by, l[2] if l.size() > 2 else ""])
	ok(unseen.is_empty(), "whoever speaks a verse is in the picture", unseen)
	ok(WarDays.DAYS.size() == 19, "eighteen days and the night after")
	var ids: Array = gs.CHARACTER_ORDER + gs.MACE_FIGHTERS.keys() + ["abhimanyu"]
	var gifts := []
	for d in WarDays.DAYS.size():
		var day: Dictionary = WarDays.DAYS[d]
		var wrong := []
		if not day["gift"].is_empty():
			gifts.append(day["gift"])
		var lines: Array = day["before"] + day["after"]
		for b: Dictionary in day["battles"]:
			lines += b.get("lead", [])
			if not ids.has(b["hero"]) or not ids.has(b["foe"]) or not WarField.LIGHTS.has(b["light"]) or not ["", "hold", "sunset"].has(b["rule"]):
				wrong.append(b["hero"])
			if (b["hero"] == "bhima") != (b["foe"] == "duryodhana"):
				wrong.append("mace against bow")
			var own: Array = b.get("foe_astras", gs.HERO_ASTRAS.get(b["foe"], []))
			for q: Array in b["cues"]:
				if not ["", "slow"].has(q[2]) and not own.has(q[2]):
					wrong.append("cue " + q[2])
		for l: Array in lines:
			if l[0] == "@":
				if war.verse_at(l[1]).is_empty():
					wrong.append(l[1])
			elif not WarDays.NAMES.has(l[0]):
				wrong.append(l[0])
			for w: String in (l[2] if l.size() > 2 else "").split(" ", false):
				var bits := w.replace("@", ":").split(":")
				var who: String = bits[2] if bits[0] == "shot" and bits.size() > 2 else (bits[1] if ["draw", "loose", "kneel", "rise", "fall", "win", "go", "cast", "strike", "home", "leave", "to", "talk", "bless", "fold", "raise", "discus", "discus_end", "bed", "emerge", "stuck", "soul"].has(bits[0]) else "")
				if not who.is_empty() and (not WarDays.NAMES.has(who) or not ResourceLoader.exists("res://assets/models/%s.glb" % who)):
					wrong.append(w)
				if bits[0] == "place" and not ["palace", "field", "wheel", "cosmos", "tent"].has(bits[1]):
					wrong.append(w)
				if bits[0] == "music" and not ResourceLoader.exists("res://assets/audio/music/%s.ogg" % bits[1]):
					wrong.append(w)
				if bits[0] == "light" and not WarField.LIGHTS.has(bits[1]):
					wrong.append(w)
		ok(wrong.is_empty(), WarDays.label(d) + ": people, astras, verses and directions exist", wrong)
	ok(gifts.size() == 11 and gifts.all(func(g: String) -> bool: return gs.ASTRA_ORDER.has(g) and not WarDays.FIRST_ASTRAS.has(g)), "the other eleven astras are won on the way")


func progress() -> void:
	war.begin(0)
	war.finish(false, 0.0)
	ok(war.won == 0 and war.told.is_empty(), "a lost battle wins nothing")
	war.begin(16)
	var strong: float = war.foe_skill()
	for i in 9:
		war.finish(false, 0.0)
	ok(is_equal_approx(war.foe_skill(), maxf(0.0, strong - 0.16)) and war.won == 0, "a foe who keeps winning grows weaker, up to a point", war.foe_skill())
	war.begin(0)
	war.finish(true, 0.4)
	ok(war.won == 1 and war.stars[0] == 2 and war.gift == "suryastra" and war.told == "after", "a won day opens the next and brings its astra")
	war.begin(0)
	war.finish(true, 0.9)
	ok(war.won == 1 and war.stars[0] == 3 and war.gift.is_empty(), "a day fought again can only better its stars")
	war.carry(0, "pashupatastra")
	ok(not war.astras.has("pashupatastra"), "an astra not yet won cannot be carried")
	war.carry(0, "suryastra")
	war.open_verse(2, 47)
	war.load_all()
	ok(war.won == 1 and war.stars[0] == 3 and war.astras[0] == "suryastra" and war.chapter == 2 and war.verse == 47 and war.read_in(2) == 1, "all of it is there after a restart")
	war.won = 12
	war.begin(12)
	war.finish(true, 0.9)
	ok(war.told == "lead" and war.won == 12, "a day of two battles is not won with the first")
	war.begin(12, 1)
	war.finish(true, 0.2)
	ok(war.won == 13 and war.stars[12] == 1, "and is won with the second")
	war.playing = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(war.save_path))
	war.load_all()
	ok(war.won == 0, "a new game begins on the first day")


func fits(what: String) -> void:
	var bad := []
	var win := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	for c: Control in current_scene.find_children("*", "Control", true, false):
		var p := c.get_parent()
		while p and not p is ScrollContainer:
			p = p.get_parent()
		if p == null and c.is_visible_in_tree() and (c is BaseButton or c is Label) and not win.encloses(c.get_global_rect()):
			bad.append([c, c.get_global_rect()])
	ok(bad.is_empty(), "%s fits a %d x %d window" % [what, root.size.x, root.size.y], bad.slice(0, 3))


func screens() -> void:
	war.won = 2
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(1024, 768)]:
		root.size = size
		var w := await open("war")
		w._choose(2)
		await wait(3)
		fits("the war")
		var g := await open("gita")
		g._show(11, 26)
		await wait(3)
		fits("a verse of four lines")
		var c := await open("main_menu")
		fits("the main menu")
	root.size = Vector2i(1280, 720)
	var w := await open("war")
	ok(w._day == 2 and not w._start.disabled, "the war opens on the next day")
	w._choose(3)
	ok(w._start.disabled, "a later day waits its turn")
	w._choose(18)
	ok(w._start.disabled and w._start.text == "WIN DAY 18 FIRST", "and so does the night after the war", w._start.text)
	war.choosing = true
	var a := await open("astra_select")
	a._show("vajrastra")
	ok(a._equip.disabled and a._equip.text.contains("DAY 7"), "a locked astra names its day")
	a._show("nagastra")
	a._equip_shown()
	var free: Array = gs.selected_astras.duplicate()
	ok(war.astras[0] == "nagastra" and gs.selected_astras == free, "the war has its own five astras")
	a.back_pressed()
	await wait(40)
	ok(on("war"), "and goes back to the war")
	var g := await open("gita")
	g._show(1, 47)
	await click(g.find_children("On", "Button", true, false)[0].get_global_rect().get_center())
	ok(war.chapter == 2 and war.verse == 1, "the page after the last verse is the next chapter")
	await touch(g.find_children("Back", "Button", true, false)[0].get_global_rect().get_center())
	ok(war.chapter == 1 and war.verse == 47, "a tap turns back")
	key(KEY_PAGEDOWN, true)
	key(KEY_PAGEDOWN, false)
	await wait(3)
	ok(war.chapter == 2, "so does the keyboard")
	g._show(18, 78)
	g._step(1)
	ok(war.verse == 78 and war.chapter == 18, "after the last verse there is no other")
	for r in 4:
		g._read_as(r)
	ok(g._words.get_child_count() == war.gita(18)["verses"][77]["w"].size() * 2, "word by word shows every word")


## Every line of every day, with the verses inside their frame: story, or days=6-10 for some.
func story() -> void:
	for d in range(_days[0] - 1, _days[1]):
		for p in ["before", "lead", "after"]:
			if p == "lead" and WarDays.DAYS[d]["battles"].size() < 2:
				continue
			war.begin(d, 0 if p != "after" else WarDays.DAYS[d]["battles"].size() - 1)
			war.told = "" if p == "before" else p
			var s := await open("cutscene", 2)
			ok(await until(func() -> bool: return s._ready_to_play), "day %d, %s: the scene opens" % [d + 1, p])
			var fault := []
			for i in s.lines.size():
				await wait(20)
				if s.at != i:
					fault.append("line %d is not shown" % i)
				if s._words.visible and s._words.get_line_count() * 30.0 > 100.0:
					fault.append("line %d is too long" % i)
				if s._verse.get_child_count() and s._verse.get_combined_minimum_size().y > 516.0:
					fault.append("verse %d is too tall" % i)
				var eye: Vector3 = s.camera.position
				if not eye.is_finite() or eye.y < 0.2:
					fault.append("line %d, camera at %s" % [i, eye])
				var by: String = s.model_of(s.voice_of(s.lines[i]))
				if s._actors.has(by) and not "shot:sons" in (s.lines[i][2] if s.lines[i].size() > 2 else "") and s._actors[by]["rig"].visible != s._here(by):
					fault.append("line %d, %s is there twice or not at all" % [i, by])
				if s._team and s._team["on"] and s._place == "field":  # aboard: the driver sits, and has the reins
					var car: WarChariot = s._team["c"]
					var k: HeroRig = s._actors["krishna"]["rig"]
					if car.holder != k or k._state != "sit" or k.pose.reins < 0.9 or k.position.distance_to(car.transform * WarChariot.SEAT) > 0.4:
						fault.append("line %d, Krishna does not hold the reins" % i)
				if s._place == "tent":  # those who talk there stand before the table, and nobody bears a bow
					if s._council.is_empty():
						fault.append("line %d, nobody is in the tent" % i)
					for id: String in s._council:
						var g: HeroRig = s._actors[id]["rig"]
						if g.position.distance_to(WarCamp.AT) > 8.0 or g.pose.nocked or g.bow and g.bow.visible:
							fault.append("line %d, %s in the tent" % [i, id])
				elif s._council.any(func(id: String) -> bool: return s._actors[id]["rig"].position.y > 100.0 and s._place == "field"):
					fault.append("line %d, someone was left in the tent" % i)
				if s._place == "field" and s._strife == "fight" and not s._melee.visible:
					fault.append("line %d, nobody fights" % i)
				if s._actors.has(by) and s._actors[by]["rig"].visible:
					var talker: HeroRig = s._actors[by]["rig"]
					if talker.face == null or talker.voice == null and not talker.babbling and not s._words.visible_ratio >= 1.0:
						fault.append("line %d, the lips of %s are still" % [i, by])
				if s._shot in s.FACES_SEEN and s._in_the_way() != "":
					fault.append("line %d, a chariot hides %s in %s" % [i, s._subject, s._shot])
				for id: String in s._actors:  # nobody's body in the lens
					if s._actors[id]["rig"].visible and eye.distance_to(s._actors[id]["rig"].position + Vector3(0, 1.3, 0)) < 0.6:
						fault.append("line %d, camera inside %s" % [i, id])
				if i + 1 < s.lines.size():
					s._next()
			ok(fault.is_empty(), "day %d, %s: %d lines play" % [d + 1, p, s.lines.size()], fault)


## Every recorded voice has its lips, and as many as it is long.
func lips() -> void:
	var bad := []
	for f in DirAccess.get_files_at("res://assets/audio/voices"):
		if f.ends_with(".mp3.import"):
			var id := f.trim_suffix(".mp3.import")
			var long: float = (load("res://assets/audio/voices/%s.mp3" % id) as AudioStream).get_length()
			var most := 0.0
			for k in int(long * 25.0):
				most = maxf(most, Lips.at(id, k / 25.0).x)
			if not Lips._table.has(id) or absf(Lips._table[id].length() / 50.0 - long) > 0.4 or most < 0.6:
				bad.append(id)
	ok(bad.is_empty(), "every voice moves the lips", bad)
	for hero: String in HeroMaterials.HEROES + HeroMaterials.PAINTED:
		var rig := (load("res://assets/models/%s.glb" % hero) as PackedScene).instantiate()
		var sk: Skeleton3D = rig.find_children("*", "Skeleton3D", true, false)[0]
		if not HeroFace.new().setup(sk):
			bad.append(hero)
		rig.free()
	ok(bad.is_empty(), "everyone has a face that moves", bad)


## Win the second day by hand: war, story, battle, story, war.
func flow() -> void:
	war.won = 1
	var w := await open("war")
	await click(w._start.get_global_rect().get_center())
	ok(await until(func() -> bool: return on("cutscene") and current_scene._ready_to_play), "BEGIN THE DAY tells the story")
	var s := current_scene
	await wait(30)
	await touch(Vector2(500, 300))
	ok(s.at == 0 and s._words.visible_ratio == 1.0, "a tap first finishes the line", s.at)
	await wait(20)
	await touch(Vector2(500, 300))
	ok(s.at == 1, "and then goes on", s.at)
	var since := Time.get_ticks_msec()  # a voice lasts as long as it lasts, however fast the frames go by
	while s.at < 2 and Time.get_ticks_msec() - since < 20000:
		await wait(30)
	ok(s.at > 1, "left alone, it goes on by itself", s.at)
	await touch(s._layer.get_node("Skip").get_global_rect().get_center())
	ok(await until(func() -> bool: return on("arena")), "SKIP goes to the battle")
	await wait(260)
	var a := current_scene
	ok(a.match_active and a.opponent_archer.character_id == "bhishmacharya" and a.player_archer.equipped_astras == war.astras, "the right two fight, with the astras of the war")
	var car: WarChariot = a.player_archer.mount
	ok(car != null and car.driver != null and car.driver._state == "sit" and a.opponent_archer.mount != null, "Arjuna fights from his chariot, Krishna on the driver's seat; Bhishma has his own")
	var from := a.player_archer.global_position as Vector3
	key(KEY_D, true)
	await wait(90)
	key(KEY_D, false)
	var floor_at: Vector3 = car.global_transform * car._stand
	ok(from.distance_to(a.player_archer.global_position) > 5.0 and Vector2(floor_at.x, floor_at.z).distance_to(Vector2(a.player_archer.global_position.x, a.player_archer.global_position.z)) < 0.25, "the horses carry him, and his feet stay on the floor", from.distance_to(a.player_archer.global_position))
	a.player_archer.hp = a.player_archer.max_hp
	a.opponent_archer.hp = a.opponent_archer.max_hp * 0.25
	var called := [false]
	a.opponent_archer.astra_cast.connect(func(_n: String, id: String, _t: String, _o: Vector3, _p: Vector3) -> void: called[0] = called[0] or id == "varunastra")
	await wait(200)
	ok(a._cues.is_empty() and called[0], "a weakened foe speaks and calls his astra")
	a.opponent_archer.is_dodging = false
	a.opponent_archer.apply_hit(99999.0, "", {}, a.opponent_archer.position + Vector3.UP, Vector3.FORWARD, false, a.player_archer)
	await wait(170)
	ok(a.match_ended and war.won == 2 and a.opponent_archer._rig._state == "stun", "beaten, Bhishma yields and does not die")
	ok(a.hud._result_again.text == "CONTINUE", "the story can go on")
	await click(a.hud._result_again.get_global_rect().get_center())
	ok(await until(func() -> bool: return on("cutscene") and current_scene._ready_to_play), "it does")
	key(KEY_ESCAPE, true)
	key(KEY_ESCAPE, false)
	ok(await until(func() -> bool: return on("war")), "and ends at the map of the war")
	await wait(20)
	ok(current_scene.has_node("Gift") and war.gift.is_empty() and current_scene._day == 2, "the new astra is shown, once")
	current_scene.back_pressed()
	# The mace day, lost and left.
	war.won = 3
	war.begin(3)
	var m := await open("mace_duel", 260)
	ok(m.match_active and m.player_archer.id == "bhima" and m.opponent_archer.max_hp < 1500.0, "Bhima fights the fourth day with his mace")
	m._end_match("opponent")
	await wait(150)
	ok(m.hud._result_again.text == "TRY AGAIN" and war.won == 3, "a lost day can be tried again")
	m._on_menu_requested()
	ok(await until(func() -> bool: return on("war")), "or left for the map")
	await wait(5)
	ok(not war.playing, "and free duels are free again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func bots(days: PackedStringArray, n: int, level: int) -> void:
	gs.difficulty = level
	for day in days:  # "13.2" is the second battle of day 13
		var d := day.get_slice(".", 0)
		var fight := int(day.get_slice(".", 1)) - 1 if "." in day else 0
		var won := 0
		var secs := 0.0
		var left := 0.0
		for i in n:
			seed(i * 77 + int(d))
			war.won = int(d) - 1
			war.astras = war.unlocked().slice(-5)  # what was won last
			war._losses.clear()
			war.begin(int(d) - 1, fight)
			var mace: bool = war.battle()["hero"] == "bhima"
			var a := await open("mace_duel" if mace else "arena", 240)
			var p: Node = a.player_archer
			var o: Node = a.opponent_archer
			if mace:
				p.is_ai = true
				p.ai_skill = 0.22
			var strafe := KEY_D
			var turn := 0.0
			var hold := 0.0
			var t := 0.0
			while not a.match_ended and t < 300.0:
				var dt := 1.0 / 60.0
				t += dt
				if not mace:
					turn -= dt
					hold -= dt
					if turn <= 0.0:
						key(strafe, false)
						strafe = [KEY_A, KEY_D, KEY_W, KEY_S].pick_random()
						key(strafe, true)
						turn = randf_range(0.6, 1.5)
						a.camera_yaw_offset = randfn(0.0, 0.030)
						a.camera_pitch_offset = randfn(0.0, 0.016)
					if hold <= 0.0:
						p.set_fire_held(not p.is_drawing)
						hold = randf_range(0.6, 1.4) if p.is_drawing else 0.15
					if randf() < dt * 0.16:
						p.trigger_astra(randi() % 5)
					if randf() < dt * 0.15:
						p.trigger_dodge()
				await physics_frame
			key(strafe, false)
			var win: bool = gs.winner_id == "player"
			won += int(win)
			secs += t / n
			left += (p.hp / p.max_hp if win else o.hp / o.max_hp) / n
		print("DAY %s level %d: won %d of %d, %d s, the winner had %d%% left" % [day, level, won, n, secs, left * 100.0])
