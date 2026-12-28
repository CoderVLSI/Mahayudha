extends Control

# Mahayudha — Character Select (6 Mahabharata Archers)
# Select YOUR ARCHER and OPPONENT with portrait cards, bow names, lore lines,
# and stat bars (Power, Speed, Defense, Astra Mastery), plus classic epic presets.

const GOLD := Color(0.847, 0.663, 0.267, 1.0)
const GOLD_BRIGHT := Color(0.965, 0.835, 0.482, 1.0)
const GOLD_DIM := Color(0.50, 0.39, 0.16, 0.8)
const OBSIDIAN := Color(0.045, 0.055, 0.105, 0.92)
const IVORY := Color(0.965, 0.922, 0.812, 1.0)
const IVORY_MUTED := Color(0.76, 0.70, 0.56, 0.9)
const EMERALD := Color(0.14, 0.78, 0.44, 1.0)
const CRIMSON := Color(0.86, 0.24, 0.22, 1.0)
const SAPPHIRE := Color(0.24, 0.58, 0.96, 1.0)
const AMBER := Color(0.94, 0.62, 0.16, 1.0)

const HERO_ORDER := ["arjuna", "karna", "bhishmacharya", "dronacharya", "kripacharya", "ashwatthama"]

const FALLBACK_HEROES := {
	"arjuna": {
		"name": "Arjuna",
		"title": "Pandava Prince",
		"bow": "Gandiva",
		"lore": "Peerless master of concentration; wielder of the celestial Gandiva.",
		"accent": Color(0.26, 0.62, 0.98),
		"stats": {"power": 82, "speed": 90, "defense": 78, "mastery": 96},
	},
	"karna": {
		"name": "Karna",
		"title": "Anga King",
		"bow": "Vijaya",
		"lore": "Sun-born titan clad in divine Kavach and Kundala, relentless in valor.",
		"accent": Color(0.94, 0.34, 0.20),
		"stats": {"power": 96, "speed": 80, "defense": 88, "mastery": 90},
	},
	"bhishmacharya": {
		"name": "Bhishmacharya",
		"title": "Grand Patriarch",
		"bow": "Kaurava Silver Bow",
		"lore": "Invincible grandsire of Kurukshetra whose glacial volleys shatter lines.",
		"accent": Color(0.76, 0.86, 0.96),
		"stats": {"power": 88, "speed": 70, "defense": 98, "mastery": 92},
	},
	"dronacharya": {
		"name": "Dronacharya",
		"title": "Supreme Guru",
		"bow": "Brahmic Gilded Bow",
		"lore": "Master of all military arts; swift tactical cooldowns and lethal arrays.",
		"accent": Color(0.95, 0.64, 0.18),
		"stats": {"power": 85, "speed": 84, "defense": 80, "mastery": 98},
	},
	"kripacharya": {
		"name": "Kripacharya",
		"title": "Royal Preceptor",
		"bow": "Ash Recurve Bow",
		"lore": "Agile immortal preceptor prized for rapid precision and fierce counters.",
		"accent": Color(0.18, 0.78, 0.50),
		"stats": {"power": 78, "speed": 96, "defense": 76, "mastery": 86},
	},
	"ashwatthama": {
		"name": "Ashwatthama",
		"title": "Son of Drona",
		"bow": "Rudra Warbow",
		"lore": "Drona's deathless son, born with a gem upon his brow and Rudra's wrath in his arrows.",
		"accent": Color(1.0, 0.38, 0.18),
		"stats": {"power": 92, "speed": 87, "defense": 66, "mastery": 94},
	},
}

var _player_id: String = "arjuna"
var _opponent_id: String = "karna"
var _assign_target: String = "player" # "player" or "opponent"

var _cards_row: HBoxContainer
var _player_btn: Button
var _opponent_btn: Button
var _vs_label: Label
var _card_panels: Dictionary = {}


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var sp := str(gs.get("selected_player_char"))
		var so := str(gs.get("selected_opponent_char"))
		if sp != "":
			_player_id = sp
		if so != "":
			_opponent_id = so
	_build_ui()
	_refresh_selection_visuals()


func _build_ui() -> void:
	# Dark obsidian-gold gradient background
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.038, 0.044, 0.088, 1.0)
	add_child(bg)

	var top_glow := ColorRect.new()
	top_glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_glow.custom_minimum_size = Vector2(0, 120)
	top_glow.color = Color(0.24, 0.16, 0.06, 0.24)
	add_child(top_glow)

	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.offset_left = 26
	root_vb.offset_top = 18
	root_vb.offset_right = -26
	root_vb.offset_bottom = -18
	root_vb.add_theme_constant_override("separation", 12)
	add_child(root_vb)

	# Header
	var hdr_row := HBoxContainer.new()
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vb.add_child(hdr_row)

	var back_btn := _make_btn("← MENU", false)
	back_btn.custom_minimum_size = Vector2(120, 38)
	back_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	hdr_row.add_child(back_btn)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_row.add_child(title_vb)

	var title := Label.new()
	title.text = "CHOOSE YOUR MAHARATHI"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD_BRIGHT)
	title_vb.add_child(title)

	_vs_label = Label.new()
	_vs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs_label.add_theme_font_size_override("font_size", 15)
	_vs_label.add_theme_color_override("font_color", IVORY)
	title_vb.add_child(_vs_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(120, 0)
	hdr_row.add_child(spacer)

	# Mode toggle bar: assigning YOUR ARCHER vs OPPONENT + classic epic presets
	var mode_bar := HBoxContainer.new()
	mode_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_bar.add_theme_constant_override("separation", 12)
	root_vb.add_child(mode_bar)

	_player_btn = _make_btn("SELECTING: YOUR ARCHER", true)
	_player_btn.custom_minimum_size = Vector2(240, 38)
	_player_btn.pressed.connect(func() -> void:
		_play_sfx("ui_hover")
		_assign_target = "player"
		_refresh_selection_visuals()
	)
	mode_bar.add_child(_player_btn)

	_opponent_btn = _make_btn("SELECTING: OPPONENT", false)
	_opponent_btn.custom_minimum_size = Vector2(240, 38)
	_opponent_btn.pressed.connect(func() -> void:
		_play_sfx("ui_hover")
		_assign_target = "opponent"
		_refresh_selection_visuals()
	)
	mode_bar.add_child(_opponent_btn)

	var preset_lbl := Label.new()
	preset_lbl.text = "  Epic Duels:"
	preset_lbl.add_theme_font_size_override("font_size", 13)
	preset_lbl.add_theme_color_override("font_color", IVORY_MUTED)
	mode_bar.add_child(preset_lbl)

	var presets := [
		["Bhishma vs Arjuna", "bhishmacharya", "arjuna"],
		["Drona vs Arjuna", "dronacharya", "arjuna"],
		["Kripa vs Karna", "kripacharya", "karna"],
		["Ashwatthama vs Arjuna", "ashwatthama", "arjuna"],
	]
	for p in presets:
		var pb := _make_btn(str(p[0]), false)
		pb.custom_minimum_size = Vector2(150, 34)
		pb.add_theme_font_size_override("font_size", 12)
		var pid: String = str(p[1])
		var oid: String = str(p[2])
		pb.pressed.connect(func() -> void:
			_play_sfx("ui_select")
			_player_id = pid
			_opponent_id = oid
			_sync_to_game_state()
			_refresh_selection_visuals()
		)
		mode_bar.add_child(pb)

	# 6 Hero Roster Cards
	_cards_row = HBoxContainer.new()
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_row.add_theme_constant_override("separation", 14)
	root_vb.add_child(_cards_row)

	for hero_id in HERO_ORDER:
		var card := _build_hero_card(hero_id)
		_cards_row.add_child(card)

	# Bottom navigation
	var bottom_bar := HBoxContainer.new()
	bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_bar.add_theme_constant_override("separation", 18)
	root_vb.add_child(bottom_bar)

	var astra_btn := _make_btn("CUSTOMIZE ASTRAS →", false)
	astra_btn.custom_minimum_size = Vector2(250, 46)
	astra_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		_sync_to_game_state()
		get_tree().change_scene_to_file("res://scenes/astra_select.tscn")
	)
	bottom_bar.add_child(astra_btn)

	var battle_btn := _make_btn("ENTER KURUKSHETRA (BATTLE)", true)
	battle_btn.custom_minimum_size = Vector2(300, 46)
	battle_btn.pressed.connect(func() -> void:
		_play_sfx("ui_select")
		_sync_to_game_state()
		var gs := get_node_or_null("/root/GameState")
		if gs != null:
			gs.set("game_mode", "solo_ai")
		get_tree().change_scene_to_file("res://scenes/arena.tscn")
	)
	bottom_bar.add_child(battle_btn)


func _build_hero_card(hero_id: String) -> PanelContainer:
	var info := _get_hero_info(hero_id)
	var accent: Color = info["accent"]

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD_DIM, 2, 10, 12, 12))
	_card_panels[hero_id] = panel

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	# Badge strip (YOU / FOE)
	var badge_lbl := Label.new()
	badge_lbl.name = "RoleBadge"
	badge_lbl.text = " "
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(badge_lbl)

	# Portrait frame
	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(0, 155)
	portrait_frame.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.09, 0.16, 0.95), accent, 2, 8, 4, 4))
	vb.add_child(portrait_frame)

	var tex := _load_texture_safe("res://assets/icons/portrait_%s.png" % hero_id)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait_frame.add_child(tr)
	else:
		var monogram := Label.new()
		monogram.text = str(info["name"]).substr(0, 1)
		monogram.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		monogram.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		monogram.add_theme_font_size_override("font_size", 56)
		monogram.add_theme_color_override("font_color", GOLD_BRIGHT)
		portrait_frame.add_child(monogram)

	var name_lbl := Label.new()
	name_lbl.text = str(info["name"])
	name_lbl.clip_text = true
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_font_size_override("font_size", 20)
	name_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	vb.add_child(name_lbl)

	var bow_lbl := Label.new()
	bow_lbl.text = "%s  •  %s" % [str(info["title"]), str(info["bow"])]
	bow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bow_lbl.clip_text = true
	bow_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bow_lbl.add_theme_font_size_override("font_size", 11)
	bow_lbl.add_theme_color_override("font_color", accent.lightened(0.25))
	vb.add_child(bow_lbl)

	var lore_lbl := Label.new()
	lore_lbl.text = str(info["lore"])
	lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_lbl.custom_minimum_size = Vector2(0, 48)
	lore_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lore_lbl.add_theme_font_size_override("font_size", 11)
	lore_lbl.add_theme_color_override("font_color", IVORY_MUTED)
	vb.add_child(lore_lbl)

	# Stat bars
	var stats: Dictionary = info["stats"]
	vb.add_child(_make_stat_row("POWER", int(stats.get("power", 80)), CRIMSON))
	vb.add_child(_make_stat_row("SPEED", int(stats.get("speed", 80)), EMERALD))
	vb.add_child(_make_stat_row("DEFENSE", int(stats.get("defense", 80)), SAPPHIRE))
	vb.add_child(_make_stat_row("MASTERY", int(stats.get("mastery", 80)), AMBER))

	var pick_spacer := Control.new()
	pick_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pick_spacer)

	var pick_btn := _make_btn("SELECT", false)
	pick_btn.custom_minimum_size = Vector2(0, 36)
	pick_btn.pressed.connect(func() -> void:
		_play_sfx("ui_select")
		_play_hero_voice(hero_id)
		if _assign_target == "player":
			_player_id = hero_id
		else:
			_opponent_id = hero_id
		_sync_to_game_state()
		_refresh_selection_visuals()
	)
	vb.add_child(pick_btn)

	return panel


func _make_stat_row(label_text: String, val: int, bar_color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(62, 0)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", IVORY_MUTED)
	row.add_child(lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = 100
	pb.value = val
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, 10)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.08, 0.09, 0.14, 0.95)
	bg_sb.set_corner_radius_all(3)
	var fg_sb := StyleBoxFlat.new()
	fg_sb.bg_color = bar_color
	fg_sb.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg_sb)
	pb.add_theme_stylebox_override("fill", fg_sb)
	row.add_child(pb)

	var val_lbl := Label.new()
	val_lbl.text = str(val)
	val_lbl.custom_minimum_size = Vector2(24, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 10)
	val_lbl.add_theme_color_override("font_color", IVORY)
	row.add_child(val_lbl)

	return row


func _refresh_selection_visuals() -> void:
	var p_info := _get_hero_info(_player_id)
	var o_info := _get_hero_info(_opponent_id)
	_vs_label.text = "YOUR ARCHER:  %s   ⚔   OPPONENT:  %s" % [str(p_info["name"]), str(o_info["name"])]

	_player_btn.add_theme_stylebox_override("normal", _make_panel_style(
		Color(0.08, 0.24, 0.16, 0.95) if _assign_target == "player" else Color(0.07, 0.08, 0.14, 0.92),
		EMERALD if _assign_target == "player" else GOLD_DIM, 2, 7, 12, 6
	))
	_opponent_btn.add_theme_stylebox_override("normal", _make_panel_style(
		Color(0.28, 0.08, 0.09, 0.95) if _assign_target == "opponent" else Color(0.07, 0.08, 0.14, 0.92),
		CRIMSON if _assign_target == "opponent" else GOLD_DIM, 2, 7, 12, 6
	))

	for hero_id in HERO_ORDER:
		var panel: PanelContainer = _card_panels[hero_id]
		var badge: Label = panel.find_child("RoleBadge", true, false) as Label
		var is_p: bool = hero_id == _player_id
		var is_o: bool = hero_id == _opponent_id

		if is_p and is_o:
			panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.09, 0.14, 0.96), GOLD_BRIGHT, 3, 10, 12, 12))
			badge.text = "★ YOU & OPPONENT ★"
			badge.add_theme_color_override("font_color", GOLD_BRIGHT)
		elif is_p:
			panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.12, 0.10, 0.96), EMERALD, 3, 10, 12, 12))
			badge.text = "◆ YOUR ARCHER ◆"
			badge.add_theme_color_override("font_color", EMERALD)
		elif is_o:
			panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.05, 0.07, 0.96), CRIMSON, 3, 10, 12, 12))
			badge.text = "◆ OPPONENT ◆"
			badge.add_theme_color_override("font_color", CRIMSON)
		else:
			panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD_DIM, 2, 10, 12, 12))
			badge.text = " "


func _get_hero_info(hero_id: String) -> Dictionary:
	var base: Dictionary = FALLBACK_HEROES.get(hero_id, FALLBACK_HEROES["arjuna"]).duplicate(true)
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("get_character"):
		var ext: Variant = gs.call("get_character", hero_id)
		if ext is Dictionary and not ext.is_empty():
			if ext.has("name"):
				base["name"] = str(ext["name"])
			if ext.has("title"):
				base["title"] = str(ext["title"])
			if ext.has("bow"):
				base["bow"] = str(ext["bow"])
			if ext.has("lore"):
				base["lore"] = str(ext["lore"])
			if ext.has("power") and ext.has("speed"):
				base["stats"] = {
					"power": int(ext.get("power", base["stats"]["power"])),
					"speed": int(ext.get("speed", base["stats"]["speed"])),
					"defense": int(ext.get("defense", base["stats"]["defense"])),
					"mastery": int(ext.get("mastery", base["stats"]["mastery"])),
				}
	return base


func _sync_to_game_state() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("selected_player_char", _player_id)
		gs.set("selected_opponent_char", _opponent_id)


func _make_btn(text_str: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text_str
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	var bg := Color(0.16, 0.11, 0.05, 0.95) if primary else Color(0.07, 0.08, 0.14, 0.92)
	var border := GOLD_BRIGHT if primary else GOLD
	b.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 2 if primary else 1, 7, 12, 6))
	b.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.12), GOLD_BRIGHT, 2, 7, 12, 6))
	b.add_theme_stylebox_override("pressed", _make_panel_style(bg.lightened(0.20), GOLD_BRIGHT, 2, 7, 12, 6))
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


func _play_hero_voice(hero_id: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_hero_select_voice"):
		am.call("play_hero_select_voice", hero_id)
