extends EpicScreen
## Warriors: pick your archer and your rival. The hero stands on the field; drag to turn them.

const STATS := [["power", "POWER"], ["speed", "SPEED"], ["defense", "DEFENSE"], ["astra_mastery", "ASTRAS"]]
const FAMOUS := [["bhishmacharya", "arjuna"], ["dronacharya", "arjuna"], ["kripacharya", "karna"], ["ashwatthama", "arjuna"], ["karna", "arjuna"]]

var _role := "you"
var _tabs := {}
var _tiles := {}
var _name: Label
var _title: Label
var _lore: Label
var _bars := {}
var _famous := 0
@onready var _gs := get_node("/root/GameState")


func _ready() -> void:
	open("warriors", "WARRIORS")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for spec in [["you", "YOUR ARCHER"], ["foe", "YOUR RIVAL"]]:
		var b := button(spec[1], _choose_role.bind(spec[0]), false, Vector2(190, 48))
		_tabs[spec[0]] = b
		tabs.add_child(b)
	place(tabs, Control.PRESET_TOP_LEFT, Vector2(64, 112))

	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 390
	info.add_theme_constant_override("separation", 5)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = EpicUI.text("", 44, Color(1.0, 0.88, 0.62), true)
	_title = EpicUI.text("", 18, EpicUI.MUTED)
	_lore = EpicUI.text("", 18)
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.custom_minimum_size = Vector2(390, 84)
	for l in [_name, _title, EpicUI.gap(4), _lore, EpicUI.gap(4)]:
		info.add_child(l)
	for st in STATS:
		info.add_child(_stat(st[0], st[1]))
	place(info, Control.PRESET_TOP_LEFT, Vector2(64, 184))

	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 12)
	for id: String in _gs.CHARACTER_ORDER:
		var t := EpicTile.make(load("res://assets/icons/portrait_%s.png" % id), 104)
		t.name = id
		t.pressed.connect(_pick.bind(id))
		t.mouse_entered.connect(sfx.bind("ui_hover"))
		_tiles[id] = t
		strip.add_child(t)
	place(strip, Control.PRESET_BOTTOM_LEFT, Vector2(64, -40))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.add_child(button("FAMOUS DUELS", _next_famous, false, Vector2(250, 46)))
	right.add_child(button("CHANGE ASTRAS", _to_astras, false, Vector2(250, 46)))
	right.add_child(button("TO BATTLE", start_battle, true, Vector2(250, 62)))
	place(right, Control.PRESET_BOTTOM_RIGHT, Vector2(-48, -40))
	_refresh()
	_tiles[_gs.selected_player_char].grab_focus()


func _stat(key: String, label: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := EpicUI.text(label, 15, EpicUI.MUTED)
	l.custom_minimum_size.x = 82
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(240, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", EpicUI.box(Color(0, 0, 0, 0.5), Color(EpicUI.GOLD, 0.25), 1, 2, Vector2.ZERO))
	bar.add_theme_stylebox_override("fill", EpicUI.box(Color(0.95, 0.70, 0.30), Color(1.0, 0.92, 0.65), 1, 2, Vector2.ZERO))
	row.add_child(bar)
	var n := EpicUI.text("", 17)
	row.add_child(n)
	_bars[key] = [bar, n]
	return row


func _choose_role(role: String) -> void:
	sfx("ui_click")
	_role = role
	stage.show_shot(role)
	_refresh()


func _pick(id: String) -> void:
	sfx("ui_select")
	if _role == "you":
		_gs.set_player_character(id)
	else:
		_gs.set_opponent_character(id)
	stage.turn = 0.0
	stage.set_hero(_role, id)
	get_node("/root/AudioManager").play_hero_select_voice(id)
	_refresh()


func _next_famous() -> void:
	sfx("ui_select")
	var duel: Array = FAMOUS[_famous % FAMOUS.size()]
	_famous += 1
	_gs.set_player_character(duel[0])
	_gs.set_opponent_character(duel[1])
	stage.set_hero("you", duel[0])
	stage.set_hero("foe", duel[1])
	_refresh()


func _to_astras() -> void:
	sfx("ui_click")
	go("astra_select")


func _refresh() -> void:
	var you: String = _gs.selected_player_char
	var foe: String = _gs.selected_opponent_char
	var c: Dictionary = _gs.get_character(you if _role == "you" else foe)
	_name.text = c["name"]
	_name.add_theme_font_size_override("font_size", 44 if c["name"].length() < 10 else 36)
	_title.text = "%s   ·   %s" % [c["title"], c["bow_name"]]
	_lore.text = c["lore"]
	for st in STATS:
		var v: int = c["stats"][st[0]]
		_bars[st[0]][1].text = str(v)
		create_tween().tween_property(_bars[st[0]][0], "value", v, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for id: String in _tiles:
		var both := id == you and id == foe
		_tiles[id].mark("BOTH" if both else ("YOU" if id == you else ("RIVAL" if id == foe else "")), EpicUI.GOLD if both else (EpicUI.YOU if id == you else EpicUI.FOE), id == (you if _role == "you" else foe))
	for role: String in _tabs:
		var on := role == _role
		var col := EpicUI.YOU if role == "you" else EpicUI.FOE
		_tabs[role].add_theme_stylebox_override("normal", EpicUI.box(Color(col.darkened(0.62), 0.85) if on else Color(0.05, 0.03, 0.035, 0.66), col if on else Color(EpicUI.GOLD, 0.35), 2 if on else 1))
