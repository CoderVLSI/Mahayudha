class_name MaceSelect
extends Control
## Overlay on the main menu: pick a side and a difficulty, then fight.

const IVORY := Color(0.97, 0.94, 0.86)
const GOLD := Color(0.94, 0.78, 0.40)
const LEVELS := ["EASY", "NORMAL", "HARD"]

var _level_buttons: Array[Button] = []


func _ready() -> void:
	name = "MaceSelect"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.05, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	centre.add_child(col)
	col.add_child(_text("CHOOSE YOUR MACE", 30, GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var gs := get_node("/root/GameState")
	for hero: String in gs.MACE_ORDER:
		row.add_child(_card(hero, gs.MACE_FIGHTERS[hero]))
	var levels := HBoxContainer.new()
	levels.alignment = BoxContainer.ALIGNMENT_CENTER
	levels.add_theme_constant_override("separation", 10)
	col.add_child(levels)
	for i in LEVELS.size():
		var b := _button(LEVELS[i], GOLD, Vector2(130, 44))
		b.pressed.connect(_set_level.bind(i))
		levels.add_child(b)
		_level_buttons.append(b)
	var back := _button("BACK", Color(0.6, 0.6, 0.7), Vector2(130, 44))
	back.pressed.connect(queue_free)
	levels.add_child(back)
	_set_level(gs.mace_difficulty)


func _card(hero: String, d: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.06, 0.06, 0.11, 0.97), d["color"], 2, 12, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size = Vector2(330, 0)
	card.add_child(v)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/icons/portrait_%s.png" % hero)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(330, 250)
	pic.clip_contents = true
	v.add_child(pic)
	v.add_child(_text(String(d["name"]).to_upper(), 24, d["color"]))
	v.add_child(_text("%s  -  %s" % [d["title"], d["faction"]], 14, IVORY))
	var lore := _text(d["lore"], 14, Color(0.80, 0.80, 0.84))
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore.custom_minimum_size = Vector2(320, 62)
	v.add_child(lore)
	v.add_child(_text("Special: " + String(d["special_name"]).capitalize(), 15, GOLD))
	var go := _button("FIGHT AS " + String(d["name"]).to_upper(), d["color"], Vector2(320, 50))
	go.pressed.connect(_fight.bind(hero))
	v.add_child(go)
	return card


func _set_level(i: int) -> void:
	get_node("/root/GameState").mace_difficulty = i
	for k in _level_buttons.size():
		_level_buttons[k].modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.45)


func _fight(hero: String) -> void:
	var gs := get_node("/root/GameState")
	gs.mace_hero = hero
	gs.game_mode = "solo_ai"
	get_node("/root/AudioManager").play_sfx("ui_select")
	get_tree().change_scene_to_file("res://scenes/mace_duel.tscn")


func _text(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(t: String, color: Color, size: Vector2) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", IVORY)
	for s in [["normal", 0.18], ["hover", 0.30], ["pressed", 0.45]]:
		b.add_theme_stylebox_override(s[0], _box(Color(color.r * s[1], color.g * s[1], color.b * s[1], 0.97), color, 2, 8, 8))
	return b


func _box(bg: Color, border: Color, width: int, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s
