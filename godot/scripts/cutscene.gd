extends "res://scripts/arena.gd"
## The story, played on the battlefield by the heroes themselves: Campaign says which day and which
## part of it ("before", "lead" or "after"), WarDays holds the words and the direction.
##
## A line is [speaker, words, direction]. The direction is optional; its parts are divided by spaces:
##   a shot        any name in _frame(), or shot@someone to put them in the picture
##   volley, volley_red, fire_red, cheer, conch, thunder, quake, devour (the rivers of men run into the Vishvarupa)
##   light:dusk    the hour changes          draw:x  loose:x  kneel:x  rise:x  fall:x  go:x:metres
##   cast:x:astra  strike:x:blow             win:x           home:x (back to their place)
##   place:palace  place:field  place:cosmos  where the scene is (the camera shots hall, throne and sight are in the palace,
##                                           those that begin with form_ show the Vishvarupa to Arjuna)
##   wrath  heroes  roar  heart    the Vishvarupa turns terrible, sweeps the great ones in, roars; Arjuna's heart is heard
##   tremble:x:0.8  x shakes with fear (0 ends it)
##   leave:x       out of the scene for good
##   to:x          who the line, or the person in the picture, is turned to
##   talk:x  bless:x  raise:x  fold:x            what the hands of someone unarmed do; a speaker talks anyway
##   place:wheel   Abhimanyu in the middle of Drona's wheel, the men of the other side round him (wheel_top, wheel_in, wheel_low)
##   bed:x  pillow  lake  emerge:x  stuck:x  soul:x  camp  fires  fires_end      the great moments, see war_props.gd
##   music:name    another tune from assets/audio/music
##   discus:x  discus_end:x                  the Sudarshana in the right hand
## Without one, the camera finds its own shots. A tap goes on, SKIP leaves, and a line waits for its
## voice if assets/audio/voices/<WarDays.voice_file()>.mp3 exists.

const RED_SIDE := ["bhishmacharya", "dronacharya", "kripacharya", "karna", "ashwatthama", "duryodhana", "yuyutsu",
	"dushasana", "jayadratha", "shalya", "shakuni", "vikarna", "bhagadatta", "kritavarma", "bhurishravas", "bahlika", "susharma", "alambusha"]
const FACE_SHOTS := ["close", "over", "low", "medium"]
const WIDE_SHOTS := ["field", "two", "blue", "chariot", "sun", "red"]
const PASSERS_BY := [[3.4, 1.2], [4.0, 2.4], [3.8, 0.0], [4.6, 3.5], [4.5, -1.1]]  # where those who pass through a scene stand
const SPOTS := [[3.3, 0.0], [4.3, 2.5], [5.2, -2.3], [6.3, -4.0]]  # towards the middle, along the line

var part := "before"
var lines: Array = []
var at := -1

var _actors := {}  # id -> what they are doing
var _troops: Array = []
var _chariots := {}
var _models := {}  # kept while loading
var _light := "noon"
var _speaker := ""
var _partner := ""
var _shot := "field"
var _subject := ""
var _side := 1.0
var _shot_t := 0.0
var _line_t := 0.0
var _line_len := 3.0
var _faces := 0
var _wides := 0
var _named_now := []  # those whom the present line names
var _frozen := {}  # where the actors stood when the shot began
var _shake := 0.0
var _fill: OmniLight3D  # what a film crew holds up beside the lens
var _discs := {}
var _place := "field"
var _palace: Palace
var _wheel: Node3D
var _sky_fires: Node3D
var _bed_yaw := 0.0
var _cosmos: Vishvarupa
var _riding := {}  # who is being driven, by whom
var _heart: AudioStreamPlayer
var _named := {}  # names of Krishna explained in this scene
var _gloss: Label
var _verse_words := 0.0  # how long the voice of a verse goes on
var _ready_to_play := false
var _leaving := false

var _layer: CanvasLayer
var _black: ColorRect
var _card: VBoxContainer
var _bars: Array[ColorRect] = []
var _who: Label
var _words: Label
var _face: HudParts.Portrait
var _more: Label
var _verse: VBoxContainer
var _voice: AudioStreamPlayer
@onready var _war_state := get_node("/root/Campaign")
@onready var _audio := get_node("/root/AudioManager")


func _ready() -> void:
	match_ended = true  # nothing to pause here
	var c: Dictionary = WarDays.DAYS[_war_state.day]
	part = "before" if _war_state.told.is_empty() else _war_state.told
	var fight: int = 0 if part == "before" else (_war_state.fight + 1 if part == "lead" else _war_state.fight)
	var b: Dictionary = c["battles"][fight]
	lines = b["lead"] if part == "lead" else c[part]
	_light = b["light"]
	get_tree().quit_on_go_back = false
	_build_ui(c)
	_audio.play_music("story")
	await get_tree().process_frame
	await get_tree().process_frame  # the title stands while the field is built
	projectile_root = Node3D.new()
	add_child(projectile_root)
	_setup_environment()
	WarField.light(self, _light)
	_setup_vfx_spawner()
	_setup_battlefield_ground()
	_setup_battlefield_props()
	camera = Camera3D.new()
	camera.near = 0.08
	camera.far = 420.0
	add_child(camera)
	_fill = OmniLight3D.new()
	_fill.light_color = Color(1.0, 0.90, 0.78)
	_fill.omni_range = 7.0
	_fill.omni_attenuation = 0.8
	_fill.light_specular = 0.25
	add_child(_fill)
	_troops = WarField.armies(self, 230)
	var opened := Time.get_ticks_msec()
	await _bring_cast(_cast(b))
	var rest := (2.6 if part == "before" else 0.2) - (Time.get_ticks_msec() - opened) * 0.001
	if rest > 0.0:
		await get_tree().create_timer(rest).timeout
	if _leaving:
		return
	_ready_to_play = true
	if part == "after" and WarDays.portrait(b["foe"]):
		_line_state(b)
	_next()
	var tw := create_tween()
	tw.tween_property(_card, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(_black, "color:a", 0.0, 1.3)


func _exit_tree() -> void:
	if _audio and _audio._music:  # skipped while someone spoke
		_audio._music.volume_db = -9.0
	super()
	get_tree().quit_on_go_back = true


func _clearing() -> float:
	return 12.0


# --- Who is on the field --------------------------------------------------------

static func model_of(who: String) -> String:
	return who if WarDays.NAMES.has(who) and ResourceLoader.exists("res://assets/models/%s.glb" % who) else ""


static func voice_of(l: Array) -> String:
	return WarDays.verse_voice(l[1]) if l[0] == "@" else l[0]


## The two who fight, those who speak, and those the directions name: five at most, for the phone's sake, besides those who only pass through.
func _cast(b: Dictionary) -> Array:
	var out: Array = [b["hero"], b["foe"]]
	for l: Array in lines:
		var named: Array = [voice_of(l)]
		for w: String in (l[2] if l.size() > 2 else "").split(" ", false):
			named.append_array(w.replace("@", ":").split(":").slice(1))
		for n: String in named:
			var id := model_of(n)
			if not id.is_empty() and not WarDays.PALACE.has(id) and not out.has(id) and (WarDays.PASSING.has(id) or out.filter(func(o: String) -> bool: return not WarDays.PASSING.has(o)).size() < 5):
				out.append(id)
	if lines.any(func(l: Array) -> bool: return l.size() > 2 and "place:palace" in l[2]):
		out.append_array(WarDays.PALACE.filter(func(id: String) -> bool: return not model_of(id).is_empty()))
	return out


func _bring_cast(ids: Array) -> void:
	for id: String in ids:
		for path: String in MenuStage.files(id):
			ResourceLoader.load_threaded_request(path)
			_models[path] = null
	while true:
		var waiting := false
		for path: String in _models:
			if _models[path] == null:
				if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					waiting = true
				else:
					_models[path] = ResourceLoader.load_threaded_get(path)
		if not waiting:
			break
		await get_tree().process_frame
	var count := {true: 0, false: 0}
	var passing := {true: 0, false: 0}
	for id: String in ids:
		if WarDays.PALACE.has(id):
			_seat(id)
			await get_tree().process_frame
			continue
		var red: bool = RED_SIDE.has(id)
		var spot: Array = SPOTS[mini(count[red], SPOTS.size() - 1)]
		if WarDays.PASSING.has(id):
			spot = PASSERS_BY[passing[red] % PASSERS_BY.size()]
			passing[red] += 1
		else:
			count[red] += 1
		var mace: bool = get_node("/root/GameState").MACE_FIGHTERS.has(id)
		var rig: HeroRig = MaceRig.new() if mace else HeroRig.new()
		rig.lends_manners = true
		add_child(rig)
		rig.setup(id)
		var size: float = WarDays.SIZES.get(id, 1.0)
		rig.scale = Vector3.ONE * size
		var side := WarField.BLUE * (-1.0 if red else 1.0)
		rig.position = side * float(spot[0]) + WarField.ALONG * float(spot[1])
		var head := rig.skeleton.find_bone("head")
		_actors[id] = {"rig": rig, "mace": mace, "red": red, "now": rig.skeleton.get_bone_global_rest(head).origin.y * size + 0.10, "face": Vector3.ZERO, "goal": rig.position, "home": rig.position, "draw": -1.0, "aim": -side}
		rig.rotation.y = _yaw_to(side)
		if not mace and count[red] == 1 and not WarDays.PASSING.has(id):
			var c := WarChariot.new()
			if c.setup(id):
				add_child(c)
				c.position = side * 11.5 + WarField.ALONG * -4.6
				c.rotation.y = atan2(-side.x, -side.z) + 0.35
				_chariots[id] = c
			else:
				c.free()
		await get_tree().process_frame
	_models.clear()
	for id: String in _actors:
		_actors[id]["face"] = _opposite(id)


## In the palace: the king on his throne, Sanjaya before him.
func _seat(id: String) -> void:
	if _palace == null:
		_palace = Palace.new()
		add_child(_palace)
	var rig := HeroRig.new()
	add_child(rig)
	rig.setup(id)
	var spot: Array = Palace.SPOTS[id]
	rig.position = Palace.AT + spot[0]
	rig.rotation.y = float(spot[1]) + PI
	var ahead := Vector3(sin(spot[1]), 0, cos(spot[1]))
	var king := id == "dhritarashtra"
	_actors[id] = {"rig": rig, "mace": false, "red": king, "now": 1.32 if king else 1.70, "face": rig.position + ahead * 4.0, "goal": rig.position, "home": rig.position, "draw": -1.0, "aim": ahead}
	if king:
		rig.set_state("sit")
	else:
		rig.add_child(Palace.shade(0.55))


## Is this person where the scene is now?
func _here(id: String) -> bool:
	if _riding.get("driver", "") == id:  # he holds the reins
		return false
	if _actors[id].has("left") or WarDays.PASSING.has(id) and not _named_now.has(id):
		return false
	if _place == "wheel":
		return id == "abhimanyu" or _actors[id]["red"] and not WarDays.PALACE.has(id)
	return id == "arjuna" if _place == "cosmos" else WarDays.PALACE.has(id) == (_place == "palace")


## `id` stands on the chariot while `driver` takes it along the front between the armies.
func _ride(id: String, driver: String) -> void:
	var c: WarChariot = _chariots.get(id)
	if c == null:
		return
	_riding = {"c": c, "id": id, "driver": driver, "at": c.transform, "was": _actors[id]["rig"].position, "face": _actors[id]["face"]}
	if c.driver == null:
		c.take(driver)
	c.driver.visible = true
	if _actors.has(driver):
		_actors[driver]["rig"].visible = false  # he is on the seat now, not beside the wheel
	c.position = WarField.BLUE * 6.5 - WarField.ALONG * 15.0
	c.rotation = Vector3(0, atan2(WarField.ALONG.x, WarField.ALONG.z), 0)
	c.speed = 6.0
	_carry_rider()


func _carry_rider() -> void:
	var c: WarChariot = _riding["c"]
	var a: Dictionary = _actors[_riding["id"]]
	a["rig"].position = c.transform * c._stand
	a["goal"] = a["rig"].position
	a["face"] = a["rig"].position + c.transform.basis.z * 6.0 - WarField.BLUE * 5.0


func _step_down() -> void:
	if _riding.is_empty():
		return
	var c: WarChariot = _riding["c"]
	c.speed = 0.0
	c.transform = _riding["at"]
	c.driver.visible = false
	var a: Dictionary = _actors[_riding["id"]]
	a["rig"].position = _riding["was"]
	a["goal"] = _riding["was"]
	a["face"] = _riding["face"]
	var driver: String = _riding["driver"]
	_riding = {}
	if _actors.has(driver):
		_actors[driver]["rig"].visible = _here(driver)


func _go_to(place: String) -> void:
	var was := _place
	_place = place
	var inside := place != "field"
	for id: String in _actors:
		_actors[id]["rig"].visible = _here(id)
	for t: Node3D in _troops:
		t.visible = not inside
	if _palace:
		_palace.visible = place == "palace"
	if _cosmos:
		_cosmos.visible = place == "cosmos"
	if (place == "palace") != (was == "palace"):
		_audio.play_music("palace" if place == "palace" else "story")
	if (place == "wheel") != (was == "wheel"):
		_into_the_wheel(place == "wheel")
	sun_light.shadow_enabled = not inside or place == "wheel"
	WarField.light(self, place if inside and place != "wheel" else _light)
	if (place == "cosmos") != (was == "cosmos"):
		_through_the_light(place == "cosmos")
		return
	if at > 0:
		_black.color.a = 1.0
	elif inside or _black.color.a > 0.5:
		return
	_black.color.a = 1.0
	create_tween().tween_property(_black, "color:a", 0.0, 1.1)


func _into_the_wheel(there: bool) -> void:
	if _wheel == null:
		_wheel = WarProps.wheel()
		add_child(_wheel)
	_wheel.visible = there
	var n := 0
	for id: String in _actors:
		if WarDays.PALACE.has(id) or id != "abhimanyu" and not _actors[id]["red"]:
			continue
		var a: Dictionary = _actors[id]
		if there:
			a["before"] = [a["rig"].position, a["face"]]
			var out := Vector3.ZERO if id == "abhimanyu" else WarField.BLUE.rotated(Vector3.UP, [2.6, 1.2, 4.1, 5.4][n % 4]) * 4.2
			n += int(id != "abhimanyu")
			a["rig"].position = WarProps.WHEEL_AT + out
			a["face"] = WarProps.WHEEL_AT if id != "abhimanyu" else WarProps.WHEEL_AT + WarField.BLUE.rotated(Vector3.UP, 2.6) * 4.0
		else:
			a["rig"].position = a["before"][0]
			a["face"] = a["before"][1]
		a["goal"] = a["rig"].position


## Arjuna is given the divine eye, or his own eyes back: white light, and he is elsewhere.
func _through_the_light(there: bool) -> void:
	var a: Dictionary = _actors["arjuna"]
	var rig: HeroRig = a["rig"]
	if there and _cosmos == null:
		_cosmos = Vishvarupa.new()
		add_child(_cosmos)
	if there:
		a["before"] = [rig.position, a["face"]]
		rig.position = Vishvarupa.AT
		a["face"] = Vishvarupa.AT + Vector3(0, 34, -88)
		if _cosmos.watcher == null:
			_cosmos.watch(rig)
		_cosmos.appear()
	else:
		if _heart:
			_heart.queue_free()
			_heart = null
		rig.pose.tremble = 0.0
		rig.position = a["before"][0]
		a["face"] = a["before"][1]
	a["goal"] = rig.position
	_audio.play_music("vision" if there else "story")
	_audio.play_sfx("astra_brahmastra", 0.6, -4.0)
	var white := ColorRect.new()
	white.color = Color(1.0, 0.96, 0.86)
	white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(white)
	_layer.move_child(white, 0)
	var tw := white.create_tween()
	tw.tween_property(white, "color:a", 0.0, 2.4 if there else 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(white.queue_free)


## After a battle the beaten man is on his knees, or on the ground.
func _line_state(b: Dictionary) -> void:
	var a: Dictionary = _actors[b["foe"]]
	if b["rule"] != "hold":
		a["rig"].set_state("death" if b.get("falls", false) else "stun")


func _yaw_to(side: Vector3) -> float:
	return atan2(side.x, side.z)


func _opposite(id: String) -> Vector3:
	for other: String in _actors:
		if _actors[other]["red"] != _actors[id]["red"]:
			return _actors[other]["rig"].position
	return Vector3.ZERO


# --- The words ------------------------------------------------------------------

func _build_ui(c: Dictionary) -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	for top in [true, false]:
		var r := ColorRect.new()
		r.color = Color(0.012, 0.008, 0.010)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			r.offset_bottom = 58
		else:
			r.offset_top = -138
		_layer.add_child(r)
		_bars.append(r)
	_verse = VBoxContainer.new()
	_verse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_verse.offset_top = 62
	_verse.offset_bottom = -10
	_verse.alignment = BoxContainer.ALIGNMENT_END
	_verse.add_theme_constant_override("separation", 0)
	_verse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_verse)
	var talk := HBoxContainer.new()
	talk.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	talk.offset_left = 150
	talk.offset_right = -150
	talk.offset_top = -132
	talk.offset_bottom = -8
	talk.alignment = BoxContainer.ALIGNMENT_CENTER
	talk.add_theme_constant_override("separation", 22)
	talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(talk)
	_face = HudParts.Portrait.new()
	_face.custom_minimum_size = Vector2(104, 104)
	_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	talk.add_child(_face)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 820
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk.add_child(col)
	_who = EpicUI.text("", 19, EpicUI.GOLD, true)
	_words = EpicUI.text("", 23, Color(0.98, 0.95, 0.88))
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size = Vector2(820, 62)
	col.add_child(_who)
	col.add_child(_words)
	_more = EpicUI.text("›", 34, EpicUI.GOLD, true)
	_more.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_more.offset_left = -100
	_more.offset_top = -92
	_layer.add_child(_more)

	_gloss = EpicUI.text("", 17, EpicUI.GOLD)
	_gloss.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_gloss.offset_left = 44
	_gloss.offset_top = 17
	_layer.add_child(_gloss)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)
	_card = VBoxContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_theme_constant_override("separation", 10)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_card)
	if part == "before":
		for l: Label in [EpicUI.text(WarDays.label(_war_state.day), 24, EpicUI.MUTED, true), EpicUI.gold(c["title"], 62), EpicUI.text(c["book"], 20, EpicUI.MUTED)]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_card.add_child(l)
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.7)
	var skip := EpicUI.button("SKIP  ››", false, Vector2(130, 42))
	skip.name = "Skip"
	skip.focus_mode = Control.FOCUS_NONE
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -170
	skip.offset_right = -40
	skip.offset_top = 8
	skip.offset_bottom = 50
	skip.pressed.connect(finish)
	_layer.add_child(skip)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)


func _next() -> void:
	at += 1
	if at >= lines.size():
		finish()
		return
	var l: Array = lines[at]
	_line_t = 0.0
	_voice.stop()
	var is_verse: bool = l[0] == "@"
	var words: String = "" if is_verse else l[1]
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(_bars[1], "offset_top", -206.0 if is_verse else -138.0, 0.5)
	for n in _verse.get_children():
		n.queue_free()
	if is_verse:
		words = _show_verse(l[1])
		_verse_words = 1.2 + words.length() * 0.05
	else:
		_who.text = WarDays.NAMES[l[0]].to_upper()
		_words.text = words
		_words.visible_ratio = 0.0
		var stage_name := model_of(l[0])
		_face.portrait_tex = WarDays.portrait(l[0]) if not _actors.has(stage_name) else null
		_face.visible = _face.portrait_tex != null
	_explain(words if voice_of(l) != "krishna" else "")
	_who.visible = not is_verse
	_words.visible = not is_verse
	_line_len = (3.2 if is_verse else 1.7) + words.length() * 0.056
	var clip := "res://assets/audio/voices/%s.mp3" % WarDays.voice_file(voice_of(l), words)
	if ResourceLoader.exists(clip):
		_voice.stream = load(clip)
		_voice.play()
		_line_len = maxf(1.5, _voice.stream.get_length() + 0.6)
	_named_now = [voice_of(l)]
	for w: String in (l[2] if l.size() > 2 else "").split(" ", false):
		_named_now.append_array(w.replace("@", ":").split(":").slice(1))
	for id: String in _actors:
		_actors[id]["rig"].visible = _here(id) and (WarDays.PASSING.has(id) or not (l.size() > 2 and "shot:sons" in l[2]))
	_direct(l)


## Arjuna calls Krishna by many names; what each of them means stands above the picture the first time.
func _explain(words: String) -> void:
	for n: String in WarDays.EPITHETS:
		if n in words and not _named.has(n):
			_named[n] = true
			_gloss.text = "%s   ·   %s" % [n.to_upper(), WarDays.EPITHETS[n]]
			_gloss.modulate.a = 0.0
			_gloss.create_tween().tween_property(_gloss, "modulate:a", 1.0, 0.8)
			return
	_gloss.text = ""


func _show_verse(ref: String) -> String:
	var v: Dictionary = _war_state.verse_at(ref)
	var p := ref.split(".")
	_war_state.mark_read(int(p[0]), int(p[1]))
	var rows: Array = []
	var sa: Array = v["sa"]
	if sa.size() == 4:  # the long metre: two quarters to a row
		sa = [sa[0] + " " + sa[1], sa[2] + " " + sa[3]].map(func(x: String) -> String: return x.replace("- ", ""))
	for s: String in sa:
		rows.append(EpicUI.text(s, 28, Color(1.0, 0.90, 0.66)))
	rows.append(EpicUI.gap(4))
	var meaning: String = WarDays.SPOKEN.get(ref, v["en"])
	var en := EpicUI.text(meaning, 21)
	en.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	en.custom_minimum_size.x = 980
	en.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.append(en)
	rows.append(EpicUI.text("%s   ·   Bhagavad Gita %s" % [v["by"], ref], 15, EpicUI.MUTED))
	for i in rows.size():
		var c: Control = rows[i]
		if c is Label:
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_verse.add_child(c)
		c.modulate.a = 0.0
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.7).set_delay(0.15 + i * 0.22)
	return meaning


func _unhandled_input(event: InputEvent) -> void:
	var tap: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed("ui_cancel"):
		finish()
	elif (tap or event.is_action_pressed("ui_accept")) and _ready_to_play and not _leaving:
		if _words.visible and _words.visible_ratio < 1.0:
			_words.visible_ratio = 1.0
			_line_t = maxf(_line_t, 1.0)
		elif _line_t > 0.25:
			_next()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go("war")


## The story is told: on to the battle, or back to the map of the war.
func finish() -> void:
	if part == "after":
		_war_state.told = ""
		_go("war")
		return
	_war_state.begin(_war_state.day, 0 if part == "before" else _war_state.fight + 1)
	_go("mace_duel" if _war_state.battle()["hero"] == "bhima" else "arena")


func _go(scene: String) -> void:
	if _leaving:
		return
	_leaving = true
	_audio.play_sfx("ui_click")
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, 0.45)
	tw.parallel().tween_property(_card, "modulate:a", 0.0, 0.3)
	# The loading threads must be done before their models go.
	tw.tween_callback(func() -> void:
		while not _models.is_empty():
			await get_tree().process_frame
		get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene))


# --- Direction ------------------------------------------------------------------

func _direct(l: Array) -> void:
	_step_down()
	var who := model_of(voice_of(l))
	for w: String in (l[2] if l.size() > 2 else "").split(" ", false):
		if w.begins_with("place:"):
			_go_to(w.trim_prefix("place:"))
	if not _actors.has(who) or not _here(who):
		who = ""
	if not who.is_empty() and who != _speaker:
		_partner = _speaker if not _speaker.is_empty() else _other(who)
		_speaker = who
	elif who.is_empty():
		_speaker = ""
	var shot := ""
	var about := who
	var doing: Array = []
	var turned := ""
	for id: String in _actors:
		_actors[id]["manner"] = ""
	for w: String in (l[2] if l.size() > 2 else "").split(" ", false):
		if w.begins_with("shot:"):
			var s := w.trim_prefix("shot:").split("@")
			shot = s[0]
			about = s[1] if s.size() > 1 else about
		elif w.begins_with("place:"):
			pass
		elif w.begins_with("to:"):
			turned = w.trim_prefix("to:")
		else:
			doing.append(w)
	if shot.is_empty():
		if l[0] == "@" and who.is_empty():
			shot = "sun"
		elif who.is_empty():
			shot = WIDE_SHOTS[_wides % WIDE_SHOTS.size()]
			_wides += 1
		else:
			shot = FACE_SHOTS[_faces % FACE_SHOTS.size()]
			_faces += 1
	if about.is_empty():
		about = _actors.keys().filter(_here)[0]
	if _actors.has(turned):
		_partner = turned
		_actors[about]["face"] = _actors[turned]["rig"].position
		_actors[turned]["face"] = _actors[about]["rig"].position
	for id: String in _actors:  # listeners turn to the speaker, the speaker to whom they answer
		if who.is_empty() or not _here(id) or _place == "cosmos":
			continue
		var other := _partner if id == who else who
		if other != id and _actors.has(other):
			_actors[id]["face"] = _actors[other]["rig"].position
	if shot == "sight":  # turned away from the throne, towards what only they can see
		_actors[about]["face"] = _actors[about]["rig"].position + Vector3(-0.25, 0, 1) * 6.0
	for w: String in (l[2] if l.size() > 2 else "").split(" ", false):
		if w.begins_with("ride:"):
			_ride(w.get_slice(":", 1), w.get_slice(":", 2))
	_cut(shot, about)
	for d: String in doing:
		_do(d.split(":"))


func _other(id: String) -> String:
	for o: String in _actors:
		if o != id and _here(o) and _actors[o]["red"] != _actors[id]["red"]:
			return o
	return ""


func _cut(shot: String, about: String) -> void:
	_shot = shot
	_subject = about
	_shot_t = 0.0
	_side = -_side
	if shot in ["face", "close", "low", "medium", "wheel_low"] and not _actors[about]["mace"] and _actors[about]["rig"].bow:
		_side = 1.0  # from the side of the empty hand: the bow would hide the face
	_frozen.clear()
	for id: String in _actors:
		var a: Dictionary = _actors[id]
		var to: Vector3 = a["face"] - a["rig"].position
		to.y = 0.0
		_frozen[id] = {"p": a["goal"], "f": to.normalized() if to.length() > 0.1 else a["aim"]}
		if a["rig"]._state != "sit" and _here(id):
			a["rig"].rotation.y = lerp_angle(a["rig"].rotation.y, atan2(-to.x, -to.z), 0.75)  # the cut hides the turn


func _do(d: PackedStringArray) -> void:
	var a: Dictionary = _actors.get(d[1], {}) if d.size() > 1 else {}
	match d[0]:
		"volley", "volley_red", "fire_red":
			if d[0] == "volley":
				WarField.volley(self, WarField.BLUE)
			WarField.volley(self, -WarField.BLUE, 220, d[0] == "fire_red")
		"pillow":
			if has_meta("pillow"):
				get_meta("pillow").visible = true
		"cheer":
			WarField.cheer(_troops, 4.0)
		"conch":
			_audio.play_sfx("conch_start")
			_shake = 0.25
		"thunder":
			_flash()
		"quake":
			_shake = 1.0
			_audio.play_sfx("astra_parvatastra", 0.8, -4.0)
		"light":
			var from := _light
			_light = d[1]
			create_tween().tween_method(func(t: float) -> void: WarField.light(self, from, _light, t), 0.0, 1.0, 2.2)
		"music":
			_audio.play_music(d[1])
		"lake":
			var water := WarProps.lake()
			add_child(water)
			water.position = WarField.BLUE * -9.0 + Vector3(0, 0.05, 0)
		"camp":
			add_child(WarProps.burning_camp())
		"fires":
			_sky_fires = WarProps.two_fires(self, WarField.BLUE * 7.0 + WarField.ALONG * 9.0 + Vector3(0, 9.0, 0), WarField.BLUE * -7.0 + WarField.ALONG * 9.0 + Vector3(0, 9.0, 0))
			_audio.play_sfx("astra_brahmastra", 0.7, -2.0)
			_shake = 1.0
		"fires_end":
			if _sky_fires:
				for n: Node3D in _sky_fires.get_children():
					n.create_tween().tween_property(n, "scale", Vector3.ONE * 0.01, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
				_sky_fires.create_tween().tween_callback(_sky_fires.queue_free).set_delay(1.3)
				_sky_fires = null
		"devour":
			if _cosmos:
				_cosmos.devour()
			_audio.play_sfx("astra_pashupatastra", 0.6, -6.0)
		"wrath":
			if _cosmos:
				_cosmos.wrath()
			_shake = 1.6
		"heroes":
			if _cosmos:
				_cosmos.heroes()
		"roar":
			_audio.play_sfx("kala_roar", 1.0, 0.0)
			_shake = maxf(_shake, 1.2)
		"heart":
			_heart = AudioStreamPlayer.new()
			_heart.stream = load("res://assets/audio/sfx/heartbeat_loop.wav")
			_heart.volume_db = -5.0
			_heart.finished.connect(_heart.play)
			add_child(_heart)
			_heart.play()
	if a.is_empty():
		return
	var rig: HeroRig = a["rig"]
	match d[0]:
		"draw":
			a["draw"] = 0.0
		"loose":
			if not a["mace"] and rig.pose.nocked:
				rig.release()
				_audio.play_sfx("bow_release")
			a["draw"] = -1.0
		"kneel":
			rig.set_state("stun")
		"fall":
			rig.set_state("death")
		"rise":
			rig.set_state("alive")
		"win":
			rig.set_state("victory")
		"talk", "bless", "raise", "fold":
			a["manner"] = d[0]
		"tremble":
			create_tween().tween_property(rig.pose, "tremble", float(d[2]), 1.2)
		"leave":
			a["left"] = true
			rig.visible = false
		"home":
			a["goal"] = a["home"]
			rig.position = a["home"]
			_frozen[d[1]]["p"] = a["home"]
		"discus":
			var hand := BoneAttachment3D.new()
			hand.bone_name = "hand.R"
			rig.skeleton.add_child(hand)
			hand.add_child(WarField.discus())
			_discs[d[1]] = hand
		"discus_end":
			if _discs.has(d[1]):
				_discs[d[1]].queue_free()
				_discs.erase(d[1])
		"bed":  # he fell, and the arrows hold him above the ground
			rig.set_state("death")
			rig.position.y = 0.52
			rig.laid_down = true
			a["goal"] = rig.position
			_lay_bed(rig)
		"emerge":
			rig.position = a["home"] - a["aim"] * 4.2 + Vector3(0, -2.0, 0)
			_audio.play_sfx("astra_varunastra", 0.8, -6.0)
		"stuck":
			var c: WarChariot = _chariots.get(d[1])
			if c:
				var k := c.global_transform.basis.orthonormalized()
				c.position.y -= 0.34
				c.rotate_object_local(Vector3.FORWARD, 0.16)
				rig.position = c.position * Vector3(1, 0, 1) + k.x * 2.1 + k.z * 0.5
				a["goal"] = rig.position
				a["face"] = _actors[_other(d[1])]["rig"].position
				_frozen[d[1]] = {"p": rig.position, "f": (a["face"] - rig.position).normalized()}
				rig.rotation.y = atan2(-_frozen[d[1]]["f"].x, -_frozen[d[1]]["f"].z)
		"soul":
			WarProps.soul(self, rig.bone_position("spine2"), sun_light.global_basis.z)
			_audio.play_sfx("astra_suryastra", 0.5, -8.0)
		"go":
			var ahead: Vector3 = a["face"] - rig.position
			ahead.y = 0.0
			a["goal"] = rig.position + ahead.normalized() * float(d[2])
			_frozen[d[1]]["p"] = a["goal"]
		"cast":
			if not a["mace"]:
				rig.gesture(d[2])
				var to: Vector3 = a["aim"] * 24.0 + Vector3(randf_range(-3, 3), 0, 0)
				AstraFX.preview(d[2], projectile_root, rig, to)
				_audio.play_sfx(get_node("/root/GameState").get_astra(d[2])["sfx_id"], 1.0, -3.0)
		"strike":
			if a["mace"]:
				rig.act(d[2], 0.9)
				_audio.play_sfx("mace_swing")


## Once he lies still, the arrows are set under him, as long as he is.
func _lay_bed(rig: HeroRig) -> void:
	await get_tree().create_timer(1.6).timeout
	if not is_instance_valid(rig):
		return
	var head := rig.bone_position("head")
	var foot := (rig.bone_position("foot.L") + rig.bone_position("foot.R")) * 0.5
	var way := (head - foot) * Vector3(1, 0, 1)
	var bed := WarProps.arrow_bed(way.length() + 0.25, head.y - 0.10)
	add_child(bed)
	bed.position = (head + foot) * 0.5 * Vector3(1, 0, 1)
	bed.rotation.y = atan2(way.x, way.z)
	var p := WarProps.pillow(head.y - 0.08)
	add_child(p)
	p.position = head * Vector3(1, 0, 1) + way.normalized() * 0.06
	p.rotation.y = bed.rotation.y
	p.visible = false
	set_meta("pillow", p)


func _flash() -> void:
	_audio.play_sfx("astra_vajrastra", 0.7, -5.0)
	var r := ColorRect.new()
	r.color = Color(1.0, 0.97, 0.9, 0.85)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(r)
	_layer.move_child(r, 0)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.7)
	tw.tween_callback(r.queue_free)


# --- Every frame ----------------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if not _ready_to_play:
		return
	_shot_t += delta
	_line_t += delta
	if _audio._music and _line_t > 0.1:  # the music steps back when someone speaks
		_audio._music.volume_db = move_toward(_audio._music.volume_db, -19.0 if _voice.playing else -9.0, delta * 14.0)
	for id: String in _actors:
		if _here(id):
			_drive(id, delta)
	if not _riding.is_empty():
		_riding["c"].position += _riding["c"].transform.basis.z * _riding["c"].speed * delta
		_carry_rider()
	_shoot(delta)
	_update_sky_mood(delta)
	if _leaving:
		return
	var typed := not _words.visible or _words.visible_ratio >= 1.0
	if not typed:
		_words.visible_ratio += delta * 62.0 / maxf(1.0, _words.text.length())
	_more.modulate.a = (0.55 + 0.45 * sin(_line_t * 4.0)) if typed else 0.0
	if _line_t >= _line_len and typed and not _voice.playing:
		_next()


func _drive(id: String, delta: float) -> void:
	var a: Dictionary = _actors[id]
	var rig: HeroRig = a["rig"]
	var gap: Vector3 = a["goal"] - rig.position
	var vel := Vector3.ZERO
	if gap.length() > 0.06:
		vel = gap.normalized() * minf(2.4, gap.length() * 3.0 + 0.3)
		rig.position += vel * delta
	var drawing: bool = a["draw"] >= 0.0
	if drawing:
		a["draw"] += delta
	var to: Vector3 = a["face"] - rig.position
	var aim: Vector3 = ((to.normalized() if to.length() > 0.2 else a["aim"]) + Vector3(0, 0.03, 0)).normalized()
	if rig._state in ["alive", "victory"]:
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-aim.x, -aim.z), 1.0 - exp(-5.0 * delta))
	# Whoever speaks moves their head with the words.
	var speaking: bool = id == _speaker and (_words.visible_ratio < 1.0 if _words.visible else _line_t < _verse_words)
	var nod := sin(_line_t * 5.3) * 0.035 + sin(_line_t * 8.9) * 0.02 if speaking else 0.0
	rig.manner = a.get("manner", "") if not a.get("manner", "").is_empty() else ("talk" if id == _speaker and (speaking or rig.manner == "talk" and _line_t < _line_len - 0.6) else "")
	var look := aim + Vector3(0, nod, 0)
	var local := rig.global_basis.inverse() * vel
	# The camera follows a head that sinks or falls.
	var crown: float = rig.bone_position("head").y - rig.global_position.y + 0.10
	if not a.has("tall"):
		a["tall"] = crown
		a["now"] = crown
	var down: bool = rig._state in ["stun", "death", "sit"]
	a["now"] = lerpf(a["now"], crown if down else float(a["tall"]), 1.0 - exp(-4.0 * delta))
	if a["mace"]:
		(rig as MaceRig).advance(delta, local, false, look)
	else:
		rig.update_state(delta, local, true, drawing, clampf((float(a["draw"]) - 0.2) / 0.9, 0.0, 1.0), aim, look)


## The camera: place, point and lens for the present shot, always slowly on the move.
func _frame() -> Array:
	var t := _shot_t
	var me: Dictionary = _frozen[_subject]
	var s: Vector3 = me["p"]
	var f: Vector3 = me["f"]
	var r := f.cross(Vector3.UP) * _side
	var h: float = _actors[_subject]["now"]
	var up := Vector3.UP
	var V := Vishvarupa.AT
	var other := _partner if _partner != _subject and _frozen.has(_partner) else _other(_subject)
	var o: Vector3 = _frozen[other]["p"] if _frozen.has(other) else s + f * 6.0
	var line := (s - o).normalized()
	var cross := line.cross(up) * _side
	match _shot:
		"face":
			return [s + f * (1.25 - 0.012 * t) + r * 0.32 + up * (h + 0.02), s + r * -0.06 + up * (h - 0.07), 32.0]
		"close":
			return [s + f * (1.95 - 0.03 * t) + r * 0.72 + up * (h + 0.03), s + r * -0.16 + up * (h - 0.17), 32.0]
		"over":
			var tall: float = maxf(h, _actors[other]["now"] if _actors.has(other) else h)
			return [o - line * 1.25 + cross * (0.62 + 0.5 * (tall - h)) + up * (tall + 0.18), s + up * (h - 0.32 + 0.01 * t), 27.0 - 0.25 * t]
		"low":
			return [s + f * 2.5 + r * (1.0 - 0.05 * t) + up * 0.55, s + up * (h - 0.42), 42.0]
		"medium":
			return [s + f * (3.5 - 0.06 * t) + r * 1.5 + up * 1.5, s + r * -0.3 + up * (h - 0.55), 36.0]
		"back":
			return [s - f * 2.7 + r * (0.95 - 0.04 * t) + up * (h + 0.15), s + f * 14.0 + up * 1.7, 42.0]
		"walk":
			var now: Vector3 = _actors[_subject]["rig"].position
			return [now + f * 3.3 + r * 0.9 + up * 0.8, now + up * (h - 0.45), 42.0]
		"two":
			var mid := (s + o) * 0.5
			return [mid + cross * maxf(s.distance_to(o) * 0.8 + 1.6, 4.0) + line * (0.6 - 0.12 * t) + up * 1.35, mid + up * 1.0, 38.0]
		"sons":  # five young men side by side
			var row := WarField.BLUE * 4.1 + WarField.ALONG * 1.2
			return [WarField.BLUE * (-0.9 + 0.08 * t) + WarField.ALONG * 0.8 + up * 1.45, row + up * 1.15, 50.0]
		"sun":
			var glow := Vector3(sun_light.basis.z.x, 0, sun_light.basis.z.z).normalized()
			return [s - glow * (3.3 + 0.05 * t) + glow.cross(up) * 0.75 + up * 0.75, s + glow.cross(up) * 0.35 + up * (h - 0.02), 44.0]
		"ride":  # beside the horses as they run
			if not _riding.is_empty():
				var c: Vector3 = _riding["c"].position
				var go: Vector3 = WarField.ALONG
				return [c + go * (6.6 - 0.35 * t) - WarField.BLUE * 4.6 + up * 1.3, c + go * 0.9 + up * 1.75, 44.0]
		"chariot":
			var c: WarChariot = _chariots.get(_subject, _chariots.values()[0] if not _chariots.is_empty() else null)
			if c:
				var k := c.global_transform.basis
				return [c.position + k.z * 7.0 + k.x * (4.2 - 0.25 * t) * _side + up * 0.9, c.position + k.z * 0.8 + up * 1.7, 42.0]
		"blue", "red":
			var d := WarField.BLUE * (1.0 if _shot == "blue" else -1.0)
			return [d * 24.0 + WarField.ALONG * (-9.0 + 0.55 * t) + up * 2.3, d * 40.0 + WarField.ALONG * (0.5 + 0.55 * t) + up * 2.3, 40.0]
		"hall":  # up the carpet towards the throne
			return [Palace.AT + Vector3(0.9 - 0.05 * t, 1.75, 8.6 - 0.42 * t), Palace.AT + Vector3(-0.1, 1.95, -5.5), 46.0]
		"throne":
			return [Palace.AT + Vector3(1.05 - 0.05 * t, 0.95, -2.35 - 0.04 * t), Palace.AT + Vector3(-0.06, 1.52, -5.5), 40.0]
		"sight":  # Sanjaya, with the king behind him
			return [s + Vector3(-0.44, h - 0.05, 2.2 - 0.04 * t), s + Vector3(-0.30, h - 0.22, 0), 38.0]
		"sky":
			return [WarField.ALONG * -13.0 + up * 1.4, WarField.BLUE * -4.0 + WarField.ALONG * 8.0 + up * (9.5 - 0.25 * t), 58.0]
		"form_back":  # from the ground behind Arjuna, up and up
			var e := smoothstep(0.0, 1.0, t / 8.0)
			return [V + Vector3(1.5 - 0.5 * e, 1.0 + 0.5 * e, 5.4 + 1.6 * e), V + Vector3(0, lerpf(4.0, 21.0, e), -40.0), 52.0 + 9.0 * e]
		"form_rise":  # along the body, from the mist to the faces
			var e := smoothstep(0.0, 1.0, t / 9.0)
			return [V + Vector3(14.0 - 9.0 * e, lerpf(4.0, 37.0, e), lerpf(-40.0, -48.0, e)), V + Vector3(0, lerpf(10.0, 47.0, e), -86.0), 46.0]
		"form_face":
			return [V + Vector3(-9.0 + 0.8 * t, 38.0 + 0.2 * t, -56.0 + 0.25 * t), V + Vector3(0.5, 48.0, -85.0), 50.0]
		"form_hands":  # among the weapons
			return [V + Vector3(27.0 - 0.8 * t, 47.0 - 0.3 * t, -47.0), V + Vector3(9.0, 40.0, -88.0), 50.0]
		"form_wide":
			return [V + Vector3(0.0, 9.0 + 0.10 * t, 27.0 + 0.8 * t), V + Vector3(0, 27.0, -88.0), 56.0]
		"form_river":
			return [V + Vector3(31.0 - 0.6 * t, 9.0 + 0.4 * t, 4.0 - 0.6 * t), V + Vector3(-1.0, 25.0, -62.0), 60.0]
		"form_wrath":  # over his shoulder, and it fills the sky
			var e := smoothstep(0.0, 1.0, t / 7.0)
			return [V + Vector3(1.9 - 0.4 * e, 0.75 + 0.2 * e, 5.6 - 0.9 * e), V + Vector3(0, 27.0 + 3.0 * e, -64.0), 66.0 - 5.0 * e]
		"form_heroes":
			return [V + Vector3(15.0 - 0.9 * t, 11.0 + 0.7 * t, -18.0 - 0.9 * t), V + Vector3(-3.0, 21.0, -58.0), 56.0]
		"form_jaws":  # before the teeth
			return [V + Vector3(-12.0 + 0.5 * t, 17.0 + 0.2 * t, -40.0 - 0.5 * t), Vishvarupa.MOUTH + V + Vector3(0.0, 0.5, 0.0), 54.0]
		"form_throat":  # from within the mouth: they come, and behind them, small, Arjuna
			return [Vishvarupa.MOUTH + V + Vector3(0.25 * sin(t * 0.6), -3.4, -5.6 - 0.05 * t), V + Vector3(0, 10.0, 0), 70.0]
		"form_time":  # it bends down over him
			return [V + Vector3(0.0, 5.0 + 0.1 * t, 9.0 - 0.7 * t), V + Vector3(0, 31.0, -64.0), 62.0]
		"form_arjuna":
			return [s + Vector3(0.95 - 0.02 * t, h * 0.62, -2.5 + 0.03 * t), s + Vector3(-0.05, h - 0.22, 0.1), 38.0]
		"form_fear":  # his face, the fire playing on it
			return [s + Vector3(-0.30 + 0.015 * t, h - 0.34, -1.9 + 0.03 * t), s + Vector3(0.04, h - 0.20, 0.0), 36.0]
		"form_side":  # Arjuna small before it, both in one picture
			return [V + Vector3(5.2 - 0.08 * t, 0.7, 5.0), V + Vector3(-1.2, 12.5, -30.0), 64.0]
		"wheel_top":  # from the birds, sinking towards the boy
			var e := smoothstep(0.0, 1.0, t / 10.0)
			return [WarProps.WHEEL_AT + Vector3(0, lerpf(44.0, 17.0, e), lerpf(44.0, 27.0, e)), WarProps.WHEEL_AT + Vector3(0, 0, lerpf(4.0, 0.0, e)), 54.0]
		"wheel_in":
			var a := 0.6 + 0.10 * t
			return [s + Vector3(cos(a), 0.42, sin(a)) * 6.4, s + up * 1.3, 48.0]
		"wheel_low":
			return [s + f * -2.6 + r * 0.9 + up * 0.7, s + f * 10.0 + up * 2.2, 52.0]
		"bed":  # along the ground beside him
			return [s + r * (2.9 - 0.05 * t) + up * 0.95, s + up * 0.45 - f * 0.1, 40.0]
		"bed_high":
			return [s + r * 1.5 + f * 0.5 + up * (3.0 + 0.10 * t), s + up * 0.3, 46.0]
		"lake":
			return [WarField.ALONG * -8.5 + WarField.BLUE * -1.0 + up * 1.7, WarField.BLUE * -8.5 + WarField.ALONG * (1.0 + 0.1 * t) + up * 0.7, 46.0]
		"fires":
			return [WarField.ALONG * (-13.0 + 0.15 * t) + up * 1.6, WarField.ALONG * 9.0 + up * 6.2, 62.0]
		"camp":
			return [WarField.BLUE * (-3.0 + 0.12 * t) + WarField.ALONG * -4.0 + up * 2.2, WarField.BLUE * 20.0 + up * 3.0, 52.0]
		"wheel_stuck":
			return [s + f * 3.4 + r * 1.9 + up * 0.8, s + up * 1.0 - f * 0.6, 44.0]
		"dark":
			return [s + f * (1.7 - 0.02 * t) + r * 1.0 + up * (h - 0.35), s + up * (h - 0.10), 34.0]
	return [WarField.ALONG * -25.0 + WarField.BLUE * (5.0 - 0.6 * t) + up * (8.0 - 0.16 * t), WarField.ALONG * 4.0 + up * 0.5, 50.0]  # field


func _shoot(delta: float) -> void:
	var v := _frame()
	var sway := Vector3(sin(_shot_t * 0.7) * 0.012, sin(_shot_t * 0.93) * 0.009, 0)
	_shake = maxf(0.0, _shake - delta * 1.2)
	sway += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.14 * _shake
	camera.fov = v[2]
	var close_up: bool = _shot in ["face", "close", "over", "low", "medium", "walk", "two", "form_arjuna", "form_fear"]
	_fill.position = v[0].lerp(v[1], 0.25) + (v[1] - v[0]).normalized().cross(Vector3.UP) * 0.8 * _side + Vector3(0, 0.5, 0)
	_fill.light_energy = lerpf(_fill.light_energy, (0.55 if _light in ["night", "storm"] else 0.95) if close_up else 0.0, 1.0 if _shot_t < 0.06 else 0.1)
	# The black bars leave the picture 40 of 720 lines higher than the screen's middle.
	var low := (v[0] as Vector3).distance_to(v[1]) * tan(deg_to_rad(v[2] * 0.5)) * 0.111
	camera.look_at_from_position(v[0] + sway, v[1] + sway * 0.5 - Vector3(0, low, 0))
