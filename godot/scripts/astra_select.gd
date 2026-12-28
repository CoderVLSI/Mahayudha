extends EpicScreen
## Divine Astras: choose a place in the deck, then an astra for it. Every choice is shown on the field.

const TILE := 90.0

var _slot := 0
var _shown := ""
var _tiles := {}
var _deck: Array[EpicTile] = []
var _name: Label
var _element: Label
var _about: Label
var _numbers: Label
var _equip: Button
var _asked := 0
@onready var _gs := get_node("/root/GameState")


func _ready() -> void:
	open("astras", "DIVINE ASTRAS")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for id: String in _gs.ASTRA_ORDER:
		var t := EpicTile.make(load("res://assets/icons/astra_%s.png" % id), TILE, _gs.get_astra(id)["color_primary"])
		t.name = id
		t.pressed.connect(_tap.bind(id))
		t.mouse_entered.connect(sfx.bind("ui_hover"))
		_tiles[id] = t
		grid.add_child(t)
	place(grid, Control.PRESET_TOP_LEFT, Vector2(64, 112))

	var deck := HBoxContainer.new()
	deck.add_theme_constant_override("separation", 10)
	for i in 5:
		var t := EpicTile.make(null, 84)
		t.pressed.connect(_choose_slot.bind(i))
		_deck.append(t)
		deck.add_child(t)
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	foot.add_child(EpicUI.text("YOUR FIVE FOR BATTLE", 17, EpicUI.GOLD, true))
	foot.add_child(deck)
	place(foot, Control.PRESET_BOTTOM_LEFT, Vector2(64, -28))

	var card := EpicUI.glass(Vector2(22, 18))
	card.custom_minimum_size.x = 344
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	_name = EpicUI.text("", 30, EpicUI.GOLD, true)
	_element = EpicUI.text("", 17, EpicUI.MUTED)
	_about = EpicUI.text("", 18)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(300, 78)
	_numbers = EpicUI.text("", 17, Color(1.0, 0.84, 0.55))
	_equip = button("", _equip_shown, false, Vector2(300, 50))
	for l in [_name, _element, EpicUI.gap(2), _about, _numbers, EpicUI.gap(6), _equip]:
		v.add_child(l)
	place(card, Control.PRESET_TOP_RIGHT, Vector2(-48, 112))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.add_child(button("WARRIORS", func() -> void:
		sfx("ui_click")
		go("char_select"), false, Vector2(250, 46)))
	right.add_child(button("TO BATTLE", start_battle, true, Vector2(250, 62)))
	place(right, Control.PRESET_BOTTOM_RIGHT, Vector2(-48, -40))
	_shown = _gs.selected_astras[0]
	_refresh()
	_tiles[_shown].grab_focus()


## First tap shows the astra, a second tap takes it, unless it is already carried.
func _tap(id: String) -> void:
	if id == _shown and not _gs.selected_astras.has(id):
		_equip_shown()
		return
	sfx("ui_click")
	_show(id)


func _show(id: String) -> void:
	_shown = id
	_refresh()
	_asked += 1
	var mine := _asked
	await get_tree().create_timer(0.12).timeout  # flicking through does not stack effects
	if mine == _asked and is_inside_tree() and not _leaving:
		stage.preview_astra(id)
		sfx(_gs.get_astra(id)["sfx_id"])


func _choose_slot(i: int) -> void:
	sfx("ui_click")
	_slot = i
	_show(_gs.selected_astras[i])


func _equip_shown() -> void:
	if _gs.selected_astras[_slot] == _shown:
		return
	sfx("ui_select")
	_gs.set_equipped_astra(_slot, _shown)  # swaps when it was already carried
	_slot = (_slot + 1) % 5
	_refresh()


func _refresh() -> void:
	var d: Dictionary = _gs.get_astra(_shown)
	_name.text = d["name"]
	_element.text = "%s   ·   %s" % [d["element"], d["short_effect"]]
	_element.add_theme_color_override("font_color", d["color_primary"].lightened(0.35))
	_about.text = d["description"]
	_numbers.text = "Damage %d     Energy %d     Rest %ds" % [d["damage"] * maxi(int(d.get("sky_count", 0)), int(d["volley_count"])), d["energy_cost"], d["cooldown"]]
	var mine: Array = _gs.selected_astras
	var here: bool = mine[_slot] == _shown
	_equip.text = "CARRIED IN PLACE %d" % (_slot + 1) if here else ("SWAP INTO PLACE %d" if mine.has(_shown) else "TAKE INTO PLACE %d") % (_slot + 1)
	_equip.disabled = here
	for id: String in _tiles:
		var at := mine.find(id)
		_tiles[id].mark(str(at + 1) if at >= 0 else "", EpicUI.GOLD, id == _shown)
	for i in 5:
		_deck[i].picture = load("res://assets/icons/astra_%s.png" % mine[i])
		_deck[i].tint = _gs.get_astra(mine[i])["color_primary"]
		_deck[i].mark(str(i + 1), EpicUI.GOLD if i == _slot else Color(0.55, 0.45, 0.32), i == _slot)
