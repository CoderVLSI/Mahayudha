extends EpicScreen
## The war of eighteen days: choose a day, read what waits there, and go.

var _day := 0
var _beads: Array[Bead] = []
var _when: Label
var _title: Label
var _about: Label
var _spoils: HBoxContainer
var _spoils_text: Label
var _spoils_icon: TextureRect
var _start: Button
var _gita: Button
var _astras: Button
var _duel: Label
var _level: Button
@onready var _war := get_node("/root/Campaign")
@onready var _gs := get_node("/root/GameState")


func _ready() -> void:
	open("war", "THE EIGHTEEN DAYS")
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 500
	info.add_theme_constant_override("separation", 6)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_when = EpicUI.text("", 18, EpicUI.MUTED, true)
	_title = EpicUI.text("", 40, Color(1.0, 0.88, 0.62), true)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = 500
	_about = EpicUI.text("", 20)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(500, 84)
	_spoils = HBoxContainer.new()
	_spoils.add_theme_constant_override("separation", 12)
	_spoils_icon = TextureRect.new()
	_spoils_icon.custom_minimum_size = Vector2(46, 46)
	_spoils_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spoils_text = EpicUI.text("", 18, Color(1.0, 0.84, 0.55))
	_spoils.custom_minimum_size.y = 46
	_spoils.add_child(_spoils_icon)
	_spoils.add_child(_spoils_text)
	for c in [_when, _title, _about, _spoils, EpicUI.gap(6)]:
		info.add_child(c)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_start = button("", _begin, true, Vector2(260, 60))
	row.add_child(_start)
	_astras = button("YOUR ASTRAS", func() -> void:
		sfx("ui_click")
		_war.choosing = true
		go("astra_select"), false, Vector2(180, 60))
	row.add_child(_astras)
	info.add_child(row)
	_gita = button("", func() -> void:
		sfx("ui_click")
		_war.back_to = "war"
		if _war.chapter != _day + 1 and _day < 18:
			_war.chapter = _day + 1
			_war.verse = 1
		go("gita"), false, Vector2(452, 46))
	info.add_child(_gita)
	place(info, Control.PRESET_TOP_LEFT, Vector2(64, 108))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	_duel = EpicUI.text("", 24, EpicUI.GOLD, true)
	_duel.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_level = button("", func() -> void:
		sfx("ui_click")
		_gs.difficulty = (_gs.difficulty + 1) % 3
		_refresh(), false, Vector2(230, 46))
	_level.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(_duel)
	right.add_child(_level)
	place(right, Control.PRESET_BOTTOM_RIGHT, Vector2(-48, -122))

	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 7)
	for i in WarDays.DAYS.size():
		var b := Bead.new()
		b.number = i + 1
		b.epilogue = WarDays.DAYS[i].has("epilogue")
		b.pressed.connect(_choose.bind(i))
		b.mouse_entered.connect(sfx.bind("ui_hover"))
		_beads.append(b)
		strip.add_child(b)
	place(strip, Control.PRESET_CENTER_BOTTOM, Vector2(0, -30))
	_day = mini(_war.won, WarDays.READY - 1)
	_refresh()
	_beads[_day].grab_focus()
	if not _war.gift.is_empty():
		_show_gift(_war.gift)
		_war.gift = ""


func _choose(i: int) -> void:
	sfx("ui_click")
	_day = i
	_refresh()


func _refresh() -> void:
	var d: Dictionary = WarDays.DAYS[_day]
	var b: Dictionary = d["battles"][-1]
	var open_now: bool = _day <= _war.won and _day < WarDays.READY
	var stars: int = _war.stars.get(_day, 0)
	_when.text = "%s   ·   %s" % [WarDays.label(_day), d["book"]] + ("   ·   WON" if stars else "")
	_title.text = d["title"]
	_about.text = d["about"]
	var gift: String = d["gift"]
	_spoils_icon.visible = not gift.is_empty()
	if not gift.is_empty():
		_spoils_icon.texture = load("res://assets/icons/astra_%s.png" % gift)
	_spoils_text.text = "" if gift.is_empty() else ("Won here:  %s" if _day < _war.won else "Win the day to gain  %s") % _gs.get_astra(gift)["name"]
	_start.disabled = not open_now
	_start.text = "COMING SOON" if _day >= WarDays.READY else (("FIGHT AGAIN" if stars else "BEGIN THE DAY") if open_now else "WIN DAY %d FIRST" % _day)
	var c := mini(_day + 1, 18)
	_gita.text = "BHAGAVAD GITA, CHAPTER %d      %d of %d read" % [c, _war.read_in(c), _war.CHAPTERS[c - 1]]
	_gita.visible = _day < 18
	_duel.text = "%s  vs  %s" % [b.get("as", WarDays.NAMES[b["hero"]]), WarDays.NAMES[b["foe"]]]
	_level.text = "DIFFICULTY:  " + ["EASY", "NORMAL", "HARD"][_gs.difficulty]
	for i in _beads.size():
		_beads[i].stars = _war.stars.get(i, 0)
		_beads[i].chosen = i == _day
		_beads[i].locked = i > _war.won or i >= WarDays.READY
		_beads[i].queue_redraw()
	var mace: bool = b["hero"] == "bhima"
	_astras.visible = not mace
	stage.show_maces(mace)
	stage.show_shot("war_mace" if mace else "war")
	stage.show_foe(not mace)
	if stage.archer:
		stage.archer.visible = not mace
	if not mace:
		stage.set_hero("you", b["hero"])
		stage.set_hero("foe", b["foe"])


func _begin() -> void:
	sfx("ui_select")
	_war.begin(_day)
	go("cutscene")


## The astra won with the day.
func _show_gift(id: String) -> void:
	var ad: Dictionary = _gs.get_astra(id)
	var over := ColorRect.new()
	over.name = "Gift"
	over.color = Color(0.02, 0.01, 0.015, 0.78)
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(over)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.add_child(mid)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	mid.add_child(v)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/icons/astra_%s.png" % id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(210, 210)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var words := EpicUI.text(ad["description"], 20)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 560
	for c in [EpicUI.text("A NEW ASTRA IS YOURS", 20, EpicUI.MUTED, true), pic, EpicUI.gold(ad["name"], 50), words, EpicUI.gap(8)]:
		if c is Label:
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	row.add_child(button("CARRY IT", func() -> void:
		sfx("ui_click")
		_war.choosing = true
		go("astra_select"), false, Vector2(200, 56)))
	var on := button("CONTINUE", func() -> void:
		sfx("ui_select")
		over.queue_free(), true, Vector2(240, 56))
	row.add_child(on)
	v.add_child(row)
	on.grab_focus()
	over.modulate.a = 0.0
	create_tween().tween_property(over, "modulate:a", 1.0, 0.5)
	sfx("ui_select")


func back_pressed() -> void:
	if has_node("Gift"):
		get_node("Gift").queue_free()
		return
	super()


## A day on the string: gold when won, ringed when chosen, dim while it is still ahead.
class Bead extends Button:
	var number := 1
	var stars := 0
	var chosen := false
	var locked := false
	var epilogue := false

	func _init() -> void:
		flat = true
		custom_minimum_size = Vector2(54, 74)
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 30.0)
		var gold := EpicUI.GOLD
		var lit := chosen or is_hovered() or has_focus()
		draw_circle(c, 25.0, Color(0.05, 0.03, 0.035, 0.80))
		if stars > 0:
			draw_circle(c, 22.0, Color(0.78, 0.54, 0.20))
		draw_arc(c, 22.0, 0, TAU, 40, Color(gold, 0.28 if locked else 0.85), 1.6, true)
		if lit:
			draw_arc(c, 26.0, 0, TAU, 44, Color(1.0, 0.92, 0.68), 2.6 if chosen else 1.4, true)
		var ink := Color(0.13, 0.05, 0.02) if stars > 0 else Color(EpicUI.IVORY, 0.42 if locked else 1.0)
		var word := "*" if epilogue else str(number)
		var f := EpicUI.TITLE_FONT
		var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		draw_string(f, c + Vector2(-w * 0.5, 7.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
		for i in stars:
			var p := Vector2(size.x * 0.5 + (i - (stars - 1) * 0.5) * 13.0, 64.0)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5.5), p + Vector2(4.5, 0), p + Vector2(0, 5.5), p + Vector2(-4.5, 0)]), Color(1.0, 0.86, 0.50))
