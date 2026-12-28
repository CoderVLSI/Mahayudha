extends Control

# Mahayudha — Astra Select (8 Divine Astras + Interactive 5-Slot Battle Deck)
# Players inspect all 8 Astras with icons, damage/energy/cooldown/effect details,
# and click an Astra to equip it into the active loadout slot (1–5).

const GOLD := Color(0.847, 0.663, 0.267, 1.0)
const GOLD_BRIGHT := Color(0.965, 0.835, 0.482, 1.0)
const GOLD_DIM := Color(0.48, 0.37, 0.15, 0.82)
const OBSIDIAN := Color(0.045, 0.055, 0.105, 0.92)
const IVORY := Color(0.965, 0.922, 0.812, 1.0)
const IVORY_MUTED := Color(0.76, 0.70, 0.56, 0.9)
const SAPPHIRE := Color(0.24, 0.58, 0.96, 1.0)
const EMERALD := Color(0.14, 0.78, 0.44, 1.0)
const CRIMSON := Color(0.86, 0.28, 0.24, 1.0)

const ASTRA_ORDER := [
	"agneyastra",
	"varunastra",
	"nagastra",
	"indrastra",
	"brahmastra",
	"pashupatastra",
	"narayanastra",
	"vajrastra",
]

const FALLBACK_ASTRAS := {
	"agneyastra": {
		"name": "Agneyastra",
		"element": "Sacred Fire",
		"damage": 38,
		"energy": 25,
		"cooldown": 6.0,
		"color": Color(0.98, 0.46, 0.14),
		"desc": "Blazing fire pillar that erupts on impact and scorches nearby foes.",
	},
	"varunastra": {
		"name": "Varunastra",
		"element": "Cosmic Water",
		"damage": 30,
		"energy": 22,
		"cooldown": 5.5,
		"color": Color(0.24, 0.68, 0.98),
		"desc": "Surging crescent wave that knocks back and slows enemy movement.",
	},
	"nagastra": {
		"name": "Nagastra",
		"element": "Emerald Serpent",
		"damage": 34,
		"energy": 28,
		"cooldown": 7.0,
		"color": Color(0.16, 0.88, 0.52),
		"desc": "Homing serpent coil vortex dealing venomous damage over time.",
	},
	"indrastra": {
		"name": "Indrastra",
		"element": "Storm Lightning",
		"damage": 42,
		"energy": 32,
		"cooldown": 8.0,
		"color": Color(0.72, 0.52, 0.98),
		"desc": "High-velocity thunderbolt volley from the heavens with brief stun.",
	},
	"brahmastra": {
		"name": "Brahmastra",
		"element": "Supreme Solar Beam",
		"damage": 75,
		"energy": 65,
		"cooldown": 18.0,
		"color": Color(0.98, 0.82, 0.28),
		"desc": "Ultimate cosmic sky beam darkening Kurukshetra with massive AoE.",
	},
	"pashupatastra": {
		"name": "Pashupatastra",
		"element": "Rudra Surge",
		"damage": 62,
		"energy": 55,
		"cooldown": 15.0,
		"color": Color(0.88, 0.22, 0.48),
		"desc": "Crimson-violet divine trident strike that pierces armor defenses.",
	},
	"narayanastra": {
		"name": "Narayanastra",
		"element": "Radiant Volley",
		"damage": 52,
		"energy": 48,
		"cooldown": 13.0,
		"color": Color(0.96, 0.72, 0.22),
		"desc": "Shower of golden discus-blessed arrows blanketing the target zone.",
	},
	"vajrastra": {
		"name": "Vajrastra",
		"element": "Divine Thunderbolt",
		"damage": 46,
		"energy": 36,
		"cooldown": 9.5,
		"color": Color(0.32, 0.90, 0.96),
		"desc": "Unbreakable cyan-gold thunderbolt engineered to shatter shields.",
	},
}

var _loadout: Array[String] = ["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"]
var _active_slot: int = 0
var _card_panels: Dictionary = {}
var _slot_buttons: Array[PanelContainer] = []
var _hint_label: Label


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var sa: Variant = gs.get("selected_astras")
		if sa is Array and sa.size() == 5:
			_loadout.clear()
			for item in sa:
				_loadout.append(str(item))
	_build_ui()
	_refresh_visuals()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.036, 0.042, 0.084, 1.0)
	add_child(bg)

	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.offset_left = 26
	root_vb.offset_top = 16
	root_vb.offset_right = -26
	root_vb.offset_bottom = -16
	root_vb.add_theme_constant_override("separation", 10)
	add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)

	var back_btn := _make_btn("← CHARACTERS", false)
	back_btn.custom_minimum_size = Vector2(150, 38)
	back_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		_sync_to_game_state()
		get_tree().change_scene_to_file("res://scenes/char_select.tscn")
	)
	hdr.add_child(back_btn)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_vb)

	var title := Label.new()
	title.text = "ASTRAL ARSENAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD_BRIGHT)
	title_vb.add_child(title)

	_hint_label = Label.new()
	_hint_label.text = "Select a slot (1–5) below, then click any Astra to equip it for battle."
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", IVORY_MUTED)
	title_vb.add_child(_hint_label)

	var menu_btn := _make_btn("MAIN MENU", false)
	menu_btn.custom_minimum_size = Vector2(130, 38)
	menu_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		_sync_to_game_state()
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	hdr.add_child(menu_btn)

	# 4x2 Grid of 8 Astras
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	root_vb.add_child(grid)

	for astra_id in ASTRA_ORDER:
		grid.add_child(_build_astra_card(astra_id))

	# Interactive 5-slot loadout deck bar
	var deck_panel := PanelContainer.new()
	deck_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.032, 0.038, 0.075, 0.96), GOLD, 2, 10, 16, 10))
	root_vb.add_child(deck_panel)

	var deck_hb := HBoxContainer.new()
	deck_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	deck_hb.add_theme_constant_override("separation", 14)
	deck_panel.add_child(deck_hb)

	var deck_lbl := Label.new()
	deck_lbl.text = "EQUIPPED\nDECK (1–5)"
	deck_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_lbl.add_theme_font_size_override("font_size", 13)
	deck_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	deck_hb.add_child(deck_lbl)

	_slot_buttons.clear()
	for i in range(5):
		var slot_panel := _build_loadout_slot(i)
		_slot_buttons.append(slot_panel)
		deck_hb.add_child(slot_panel)

	var battle_btn := _make_btn("ENTER BATTLE →", true)
	battle_btn.custom_minimum_size = Vector2(180, 62)
	battle_btn.pressed.connect(func() -> void:
		_play_sfx("ui_select")
		_sync_to_game_state()
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.set("game_mode", "solo_ai")
		get_tree().change_scene_to_file("res://scenes/arena.tscn")
	)
	deck_hb.add_child(battle_btn)


func _build_astra_card(astra_id: String) -> PanelContainer:
	var info := _get_astra_info(astra_id)
	var accent: Color = info["color"]

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD_DIM, 2, 10, 12, 10))
	_card_panels[astra_id] = panel

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	panel.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 10)
	vb.add_child(top_hb)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(64, 64)
	icon_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.13, 0.95), accent, 2, 8, 3, 3))
	top_hb.add_child(icon_box)

	var tex := _load_texture_safe("res://assets/icons/astra_%s.png" % astra_id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_box.add_child(tr)
	else:
		var glyph := Label.new()
		glyph.text = str(info["name"]).substr(0, 2).to_upper()
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.add_theme_font_size_override("font_size", 22)
		glyph.add_theme_color_override("font_color", accent.lightened(0.25))
		icon_box.add_child(glyph)

	var name_vb := VBoxContainer.new()
	name_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_child(name_vb)

	var name_lbl := Label.new()
	name_lbl.text = str(info["name"])
	name_lbl.add_theme_font_size_override("font_size", 17)
	name_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	name_vb.add_child(name_lbl)

	var elem_lbl := Label.new()
	elem_lbl.text = str(info["element"])
	elem_lbl.add_theme_font_size_override("font_size", 11)
	elem_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	name_vb.add_child(elem_lbl)

	var eq_lbl := Label.new()
	eq_lbl.name = "EquippedBadge"
	eq_lbl.text = ""
	eq_lbl.add_theme_font_size_override("font_size", 11)
	eq_lbl.add_theme_color_override("font_color", EMERALD)
	name_vb.add_child(eq_lbl)

	# Stats chips
	var stats_hb := HBoxContainer.new()
	stats_hb.add_theme_constant_override("separation", 6)
	vb.add_child(stats_hb)
	stats_hb.add_child(_make_chip("DMG %d" % int(info["damage"]), CRIMSON))
	stats_hb.add_child(_make_chip("EN %d" % int(info["energy"]), SAPPHIRE))
	stats_hb.add_child(_make_chip("CD %.0fs" % float(info["cooldown"]), GOLD))

	var desc := Label.new()
	desc.text = str(info["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", IVORY_MUTED)
	vb.add_child(desc)

	var equip_btn := _make_btn("EQUIP TO SLOT", false)
	equip_btn.name = "EquipBtn"
	equip_btn.custom_minimum_size = Vector2(0, 32)
	equip_btn.pressed.connect(func() -> void:
		_equip_astra(astra_id)
	)
	vb.add_child(equip_btn)

	return panel


func _build_loadout_slot(slot_idx: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(126, 76)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.13, 0.96), GOLD, 2, 8, 6, 4))

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(func() -> void:
		_play_sfx("ui_hover")
		_active_slot = slot_idx
		_refresh_visuals()
	)
	panel.add_child(btn)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var key_lbl := Label.new()
	key_lbl.text = "SLOT %d" % (slot_idx + 1)
	key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_lbl.add_theme_font_size_override("font_size", 10)
	key_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	vb.add_child(key_lbl)

	var icon_tr := TextureRect.new()
	icon_tr.name = "SlotIcon"
	icon_tr.custom_minimum_size = Vector2(34, 34)
	icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon_tr)

	var name_lbl := Label.new()
	name_lbl.name = "SlotName"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", IVORY)
	vb.add_child(name_lbl)

	return panel


func _equip_astra(astra_id: String) -> void:
	_play_sfx("ui_select")
	var existing := _loadout.find(astra_id)
	if existing != -1 and existing != _active_slot:
		var swap_id := _loadout[_active_slot]
		_loadout[_active_slot] = astra_id
		_loadout[existing] = swap_id
	else:
		_loadout[_active_slot] = astra_id
	_active_slot = (_active_slot + 1) % 5
	_sync_to_game_state()
	_refresh_visuals()


func _refresh_visuals() -> void:
	_hint_label.text = "Editing SLOT %d — Click any Astra card to assign it (duplicates swap automatically)." % (_active_slot + 1)

	for i in range(5):
		var sp := _slot_buttons[i]
		var astra_id := _loadout[i]
		var info := _get_astra_info(astra_id)
		var is_sel := i == _active_slot
		sp.add_theme_stylebox_override("panel", _make_panel_style(
			Color(0.14, 0.11, 0.05, 0.98) if is_sel else Color(0.06, 0.07, 0.13, 0.96),
			GOLD_BRIGHT if is_sel else GOLD_DIM, 3 if is_sel else 2, 8, 6, 4
		))
		var icon_tr := sp.find_child("SlotIcon", true, false) as TextureRect
		var name_lbl := sp.find_child("SlotName", true, false) as Label
		if icon_tr != null:
			icon_tr.texture = _load_texture_safe("res://assets/icons/astra_%s.png" % astra_id)
		if name_lbl != null:
			name_lbl.text = str(info["name"])

	for astra_id in ASTRA_ORDER:
		var panel: PanelContainer = _card_panels[astra_id]
		var slot_idx := _loadout.find(astra_id)
		var eq_lbl := panel.find_child("EquippedBadge", true, false) as Label
		var btn := panel.find_child("EquipBtn", true, false) as Button
		if slot_idx != -1:
			panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.10, 0.09, 0.95), EMERALD, 2, 10, 12, 10))
			if eq_lbl != null:
				eq_lbl.text = "★ EQUIPPED IN SLOT %d" % (slot_idx + 1)
			if btn != null:
				btn.text = "SWAP TO SLOT %d" % (_active_slot + 1)
		else:
			panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD_DIM, 2, 10, 12, 10))
			if eq_lbl != null:
				eq_lbl.text = ""
			if btn != null:
				btn.text = "EQUIP TO SLOT %d" % (_active_slot + 1)


func _get_astra_info(astra_id: String) -> Dictionary:
	var base: Dictionary = FALLBACK_ASTRAS.get(astra_id, FALLBACK_ASTRAS["agneyastra"]).duplicate(true)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("get_astra"):
		var ext: Variant = gs.call("get_astra", astra_id)
		if ext is Dictionary and not ext.is_empty():
			for k in ["name", "damage", "energy", "cooldown", "desc"]:
				if ext.has(k):
					base[k] = ext[k]
			if ext.has("energy_cost"):
				base["energy"] = ext["energy_cost"]
			if ext.has("description"):
				base["desc"] = ext["description"]
	return base


func _sync_to_game_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("selected_astras", _loadout.duplicate())


func _make_chip(text_str: String, accent: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _make_panel_style(Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.22, 0.85), accent, 1, 4, 7, 2))
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", IVORY)
	pc.add_child(lbl)
	return pc


func _make_btn(text_str: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text_str
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	var bg := Color(0.16, 0.11, 0.05, 0.95) if primary else Color(0.07, 0.08, 0.14, 0.92)
	var border := GOLD_BRIGHT if primary else GOLD
	b.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 2 if primary else 1, 7, 10, 5))
	b.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.12), GOLD_BRIGHT, 2, 7, 10, 5))
	b.add_theme_stylebox_override("pressed", _make_panel_style(bg.lightened(0.20), GOLD_BRIGHT, 2, 7, 10, 5))
	b.add_theme_color_override("font_color", GOLD_BRIGHT if primary else IVORY)
	b.mouse_entered.connect(func() -> void: _play_sfx("ui_hover"))
	return b


func _make_panel_style(bg: Color, border: Color, border_w: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _load_texture_safe(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _play_sfx(id: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", id)
