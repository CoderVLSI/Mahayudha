extends Control

# Mahayudha — Main Menu
# A live battlefield (MenuStage) fills the screen; each choice has its own camera shot.
# Also holds the Audio/API Settings modal wired to AudioManager and NetworkClient.

const GOLD := Color(0.847, 0.663, 0.267, 1.0)         # #D8A944
const GOLD_BRIGHT := Color(0.965, 0.835, 0.482, 1.0)  # #F6D57B
const GOLD_DIM := Color(0.55, 0.42, 0.16, 0.85)
const OBSIDIAN := Color(0.045, 0.055, 0.102, 0.90)
const OBSIDIAN_DEEP := Color(0.025, 0.030, 0.062, 0.96)
const IVORY := Color(0.965, 0.922, 0.812, 1.0)
const IVORY_MUTED := Color(0.78, 0.72, 0.58, 0.92)
const CRIMSON := Color(0.78, 0.20, 0.18, 1.0)
const EMERALD := Color(0.14, 0.74, 0.44, 1.0)

const LEVELS := ["EASY", "NORMAL", "HARD"]

var _stage: MenuStage
var _ui: Control
var _items: Array[MenuItem] = []
var _caption: Label
var _caption_title: Label
var _level_btn: Button
var _curtain: ColorRect
var _leaving := false
var _settings_overlay: Control
var _volume_slider: HSlider
var _volume_label: Label
var _music_slider: HSlider
var _aim_slider: HSlider
var _buzz_check: CheckButton
var _mute_check: CheckButton
var _provider_option: OptionButton
var _api_key_edit: LineEdit
var _backend_url_edit: LineEdit
var _settings_status: Label

static var _welcome_played: bool = false


func _ready() -> void:
	_build_ui()
	_build_settings_modal()
	if not _welcome_played:
		_welcome_played = true
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_narrator"):
			am.call("play_narrator", "welcome")


func _build_ui() -> void:
	_stage = MenuStage.claim(self, "menu")
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = ShaderMaterial.new()
	shade.material.shader = load("res://shaders/menu_shade.gdshader")
	_ui.add_child(shade)

	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 64
	col.offset_right = 700
	col.offset_top = 24
	col.offset_bottom = -24
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(col)

	var version := Label.new()  # so that nobody has to guess which build is on the phone
	version.name = "Version"
	version.text = "VERSION " + str(ProjectSettings.get_setting("application/config/version", ""))
	version.add_theme_font_size_override("font_size", 14)
	version.add_theme_color_override("font_color", Color(1.0, 0.93, 0.80, 0.75))
	version.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	version.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -28
	version.offset_top = 16
	_ui.add_child(version)

	var title := Label.new()
	title.text = "MAHAYUDHA"
	title.add_theme_font_size_override("font_size", 78)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.01, 0.75))
	title.material = ShaderMaterial.new()
	title.material.shader = load("res://shaders/gold_title.gdshader")
	title.material.set_shader_parameter("height", 104.0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "T H E   G R E A T   W A R   O F   K U R U K S H E T R A"
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color(0.95, 0.80, 0.56))
	subtitle.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	col.add_child(subtitle)

	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	col.add_child(gap)

	var gs := get_node("/root/GameState")
	var duel := "%s  vs  %s" % [_get_char_name(gs, gs.selected_player_char, "Arjuna"), _get_char_name(gs, gs.selected_opponent_char, "Karna")]
	var war := get_node("/root/Campaign")
	var next := mini(war.won, WarDays.READY - 1)
	_add_item(col, "THE EIGHTEEN DAYS", true, "wide", "%s:  %s" % [WarDays.label(next).capitalize(), WarDays.DAYS[next]["title"]], func() -> void:
		_play_sfx("ui_click")
		_go("war"))
	_add_item(col, "ARCHERY DUEL", true, "archery", duel, _on_play_solo_pressed)
	_add_item(col, "MACE DUEL", true, "mace", "Bhima  vs  Duryodhana", _on_mace_pressed)
	_add_item(col, "WARRIORS", false, "warrior", "Choose your archer and your rival", _on_characters_pressed)
	_add_item(col, "DIVINE ASTRAS", false, "astra", "Pick the five astras you carry into battle", _on_astras_pressed)
	_add_item(col, "BHAGAVAD GITA", false, "chariot", "All 700 verses, in Sanskrit, English and Hindi", func() -> void:
		_play_sfx("ui_click")
		war.back_to = "main_menu"
		_go("gita"))
	_add_item(col, "PLAY WITH A FRIEND", false, "chariot", "Share a room code and duel online", _on_multiplayer_pressed)
	_add_item(col, "SETTINGS", false, "wide", "Sound, voices and server", _on_settings_pressed)
	if not OS.has_feature("web"):
		_add_item(col, "QUIT", false, "wide", "Leave the field", _on_quit_pressed)
	for i in _items.size():
		_items[i].focus_neighbor_top = _items[i - 1].get_path()
		_items[i].focus_neighbor_bottom = _items[(i + 1) % _items.size()].get_path()

	_build_caption()
	_curtain = ColorRect.new()
	_curtain.color = Color.BLACK
	_curtain.z_index = 50
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_curtain)
	_open()


func _add_item(col: Control, text: String, big: bool, shot: String, about: String, action: Callable) -> void:
	var item := MenuItem.make(text, big)
	item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	item.set_meta("about", about)
	item.focus_entered.connect(func() -> void:
		_play_sfx("ui_hover")
		_caption_title.text = text
		_caption.text = about
		_stage.show_shot(shot)
	)
	item.pressed.connect(action)
	col.add_child(item)
	_items.append(item)


## Bottom right: what the chosen line does, and how hard the rival fights.
func _build_caption() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -56
	box.offset_bottom = -36
	box.add_theme_constant_override("separation", 2)
	_ui.add_child(box)
	_caption_title = Label.new()
	_caption_title.add_theme_font_size_override("font_size", 24)
	_caption_title.add_theme_color_override("font_color", GOLD_BRIGHT)
	_caption = Label.new()
	_caption.add_theme_font_size_override("font_size", 19)
	_caption.add_theme_color_override("font_color", IVORY)
	for l: Label in [_caption_title, _caption]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_y", 2)
		box.add_child(l)
	_level_btn = _make_epic_button("", false)
	_level_btn.custom_minimum_size = Vector2(230, 46)
	_level_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_level_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		var gs := get_node("/root/GameState")
		gs.difficulty = (gs.difficulty + 1) % 3
		_show_level()
	)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	box.add_child(gap)
	box.add_child(_level_btn)
	_show_level()


func _show_level() -> void:
	_level_btn.text = "DIFFICULTY:  " + LEVELS[get_node("/root/GameState").difficulty]


## Rise from black while the lines arrive one after another.
func _open() -> void:
	_items[0].set_block_signals(true)  # chosen quietly: no sound, and the wide shot stays
	_items[0].grab_focus()
	_items[0].set_block_signals(false)
	_caption_title.text = _items[0].label
	_caption.text = _items[0].get_meta("about")
	_curtain.color.a = 1.0 if _stage.fresh else 0.0
	create_tween().tween_property(_curtain, "color:a", 0.0, 1.1).set_delay(0.1)
	for i in _items.size():
		_items[i].modulate.a = 0.0
		create_tween().tween_property(_items[i], "modulate:a", 1.0, 0.45).set_delay(0.35 + i * 0.07)


func _go(scene: String) -> void:
	if _leaving:
		return
	_leaving = true
	EpicScreen.leave(self, _stage, _ui, scene)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _settings_overlay.visible:
			_settings_overlay.visible = false
			_items[0].grab_focus()
		elif has_node("MaceSelect"):
			get_node("MaceSelect").queue_free()
		get_viewport().set_input_as_handled()


func _build_settings_modal() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.01, 0.03, 0.78)
	_settings_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(center)

	var modal := PanelContainer.new()
	modal.custom_minimum_size = Vector2(540, 0)
	modal.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN_DEEP, GOLD_BRIGHT, 2, 12, 28, 24))
	center.add_child(modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	modal.add_child(vb)

	var header := Label.new()
	header.text = "SETTINGS"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", GOLD_BRIGHT)
	vb.add_child(header)

	var sub := Label.new()
	sub.text = "Use Procedural SFX out of the box, or plug in ElevenLabs / Backend Proxy."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", IVORY_MUTED)
	vb.add_child(sub)

	# Master Volume row
	var vol_row := HBoxContainer.new()
	vol_row.add_theme_constant_override("separation", 10)
	vb.add_child(vol_row)
	var vol_title := Label.new()
	vol_title.text = "Master Volume"
	vol_title.custom_minimum_size = Vector2(150, 0)
	vol_title.add_theme_color_override("font_color", IVORY)
	vol_row.add_child(vol_title)
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.05
	_volume_slider.value = 0.85
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.value_changed.connect(_on_volume_changed)
	_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_slider.add_theme_stylebox_override("slider", _make_panel_style(Color(0.16, 0.13, 0.12), GOLD_DIM, 1, 4, 0, 3))
	_volume_slider.add_theme_stylebox_override("grabber_area", _make_panel_style(GOLD, GOLD, 0, 4, 0, 3))
	_volume_slider.add_theme_stylebox_override("grabber_area_highlight", _make_panel_style(GOLD_BRIGHT, GOLD_BRIGHT, 0, 4, 0, 3))
	vol_row.add_child(_volume_slider)
	_volume_label = Label.new()
	_volume_label.text = "85%"
	_volume_label.custom_minimum_size = Vector2(46, 0)
	_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_volume_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	vol_row.add_child(_volume_label)

	# Music volume
	var audio := get_node("/root/AudioManager")
	var tune_row := HBoxContainer.new()
	tune_row.add_theme_constant_override("separation", 10)
	vb.add_child(tune_row)
	var tune_title := Label.new()
	tune_title.text = "Music Volume"
	tune_title.custom_minimum_size = Vector2(150, 0)
	tune_title.add_theme_color_override("font_color", IVORY)
	tune_row.add_child(tune_title)
	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.05
	_music_slider.value = audio.music_volume
	_music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for n in ["slider", "grabber_area", "grabber_area_highlight"]:
		_music_slider.add_theme_stylebox_override(n, _volume_slider.get_theme_stylebox(n))
	tune_row.add_child(_music_slider)
	var tune_label := Label.new()
	tune_label.text = "%d%%" % roundi(audio.music_volume * 100.0)
	tune_label.custom_minimum_size = Vector2(46, 0)
	tune_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tune_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	tune_row.add_child(tune_label)
	_music_slider.value_changed.connect(func(v: float) -> void:
		tune_label.text = "%d%%" % roundi(v * 100.0)
		audio.set_music_volume(v))

	# Mute toggle
	var mute_row := HBoxContainer.new()
	vb.add_child(mute_row)
	var mute_lbl := Label.new()
	mute_lbl.text = "Mute All Audio"
	mute_lbl.custom_minimum_size = Vector2(150, 0)
	mute_lbl.add_theme_color_override("font_color", IVORY)
	mute_row.add_child(mute_lbl)
	_mute_check = CheckButton.new()
	_mute_check.toggled.connect(_on_mute_toggled)
	mute_row.add_child(_mute_check)

	# Controls
	var gs := get_node("/root/GameState")
	var aim_row := HBoxContainer.new()
	aim_row.add_theme_constant_override("separation", 10)
	vb.add_child(aim_row)
	var aim_title := Label.new()
	aim_title.text = "Aim Speed"
	aim_title.custom_minimum_size = Vector2(150, 0)
	aim_title.add_theme_color_override("font_color", IVORY)
	aim_row.add_child(aim_title)
	_aim_slider = HSlider.new()
	_aim_slider.min_value = 0.4
	_aim_slider.max_value = 2.0
	_aim_slider.step = 0.1
	_aim_slider.value = gs.aim_speed
	_aim_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aim_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for n in ["slider", "grabber_area", "grabber_area_highlight"]:
		_aim_slider.add_theme_stylebox_override(n, _volume_slider.get_theme_stylebox(n))
	aim_row.add_child(_aim_slider)
	var aim_label := Label.new()
	aim_label.text = "%d%%" % roundi(gs.aim_speed * 100.0)
	aim_label.custom_minimum_size = Vector2(46, 0)
	aim_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	aim_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	aim_row.add_child(aim_label)
	_aim_slider.value_changed.connect(func(v: float) -> void:
		aim_label.text = "%d%%" % roundi(v * 100.0)
		gs.aim_speed = v
		gs.save_controls())
	var buzz_row := HBoxContainer.new()
	vb.add_child(buzz_row)
	var buzz_title := Label.new()
	buzz_title.text = "Vibration"
	buzz_title.custom_minimum_size = Vector2(150, 0)
	buzz_title.add_theme_color_override("font_color", IVORY)
	buzz_row.add_child(buzz_title)
	_buzz_check = CheckButton.new()
	_buzz_check.button_pressed = gs.vibration
	_buzz_check.toggled.connect(func(on: bool) -> void:
		gs.vibration = on
		gs.save_controls()
		if on:
			Input.vibrate_handheld(40))
	buzz_row.add_child(_buzz_check)

	if gs.is_desktop_game():  # there is nothing to vibrate on a computer
		buzz_title.text = "Full Screen (F11)"
		_buzz_check.free()
		_buzz_check = CheckButton.new()
		_buzz_check.button_pressed = gs.full_screen
		_buzz_check.toggled.connect(gs.set_full_screen)
		buzz_row.add_child(_buzz_check)

	# SFX Provider dropdown
	var prov_row := HBoxContainer.new()
	prov_row.add_theme_constant_override("separation", 10)
	vb.add_child(prov_row)
	var prov_lbl := Label.new()
	prov_lbl.text = "SFX Provider"
	prov_lbl.custom_minimum_size = Vector2(150, 0)
	prov_lbl.add_theme_color_override("font_color", IVORY)
	prov_row.add_child(prov_lbl)
	_provider_option = OptionButton.new()
	_provider_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_provider_option.add_item("Procedural", 0)
	_provider_option.add_item("Backend Proxy", 1)
	_provider_option.add_item("ElevenLabs", 2)
	prov_row.add_child(_provider_option)

	# SFX API Key password field
	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 10)
	vb.add_child(key_row)
	var key_lbl := Label.new()
	key_lbl.text = "SFX API Key"
	key_lbl.custom_minimum_size = Vector2(150, 0)
	key_lbl.add_theme_color_override("font_color", IVORY)
	key_row.add_child(key_lbl)
	_api_key_edit = LineEdit.new()
	_api_key_edit.placeholder_text = "Optional — leave blank for procedural SFX"
	_api_key_edit.secret = true
	_api_key_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_api_key_edit)
	key_row.add_child(_api_key_edit)

	# Backend URL field
	var url_row := HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 10)
	vb.add_child(url_row)
	var url_lbl := Label.new()
	url_lbl.text = "Backend URL"
	url_lbl.custom_minimum_size = Vector2(150, 0)
	url_lbl.add_theme_color_override("font_color", IVORY)
	url_row.add_child(url_lbl)
	_backend_url_edit = LineEdit.new()
	_backend_url_edit.placeholder_text = "http://localhost:8080"
	_backend_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_backend_url_edit)
	url_row.add_child(_backend_url_edit)

	_settings_status = Label.new()
	_settings_status.text = ""
	_settings_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_status.add_theme_font_size_override("font_size", 13)
	_settings_status.add_theme_color_override("font_color", EMERALD)
	vb.add_child(_settings_status)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	var save_btn := _make_epic_button("SAVE SETTINGS", true)
	save_btn.custom_minimum_size = Vector2(190, 44)
	save_btn.pressed.connect(_on_save_settings_pressed)
	btn_row.add_child(save_btn)

	var close_btn := _make_epic_button("CLOSE", false)
	close_btn.custom_minimum_size = Vector2(140, 44)
	close_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		_settings_overlay.visible = false
	)
	btn_row.add_child(close_btn)


func _on_play_solo_pressed() -> void:
	_play_sfx("ui_select")
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("game_mode", "solo_ai")
	if _stage.archer and _stage.archer.pose.nocked:
		_play_sfx("bow_release")
	_stage.loose_arrow()
	_go("arena")


func _on_mace_pressed() -> void:
	if has_node("MaceSelect"):
		return
	_play_sfx("ui_select")
	add_child(MaceSelect.new())


func _on_characters_pressed() -> void:
	_play_sfx("ui_click")
	_go("char_select")


func _on_astras_pressed() -> void:
	_play_sfx("ui_click")
	_go("astra_select")


func _on_multiplayer_pressed() -> void:
	_play_sfx("ui_click")
	_go("multiplayer_lobby")


func _on_settings_pressed() -> void:
	_play_sfx("ui_click")
	_settings_status.text = ""
	var gs := get_node("/root/GameState")
	if gs.is_desktop_game():
		_buzz_check.set_pressed_no_signal(gs.full_screen)
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("get_sfx_config"):
		var cfg: Dictionary = am.call("get_sfx_config")
		var prov: String = str(cfg.get("provider", "procedural")).to_lower()
		if prov == "backend_proxy":
			_provider_option.select(1)
		elif prov == "elevenlabs":
			_provider_option.select(2)
		else:
			_provider_option.select(0)
		_api_key_edit.text = str(cfg.get("api_key", ""))
		if cfg.has("endpoint") and str(cfg["endpoint"]) != "":
			_backend_url_edit.text = str(cfg["endpoint"])
		if cfg.has("volume"):
			_volume_slider.value = float(cfg["volume"])
		if cfg.has("muted"):
			_mute_check.set_pressed_no_signal(bool(cfg["muted"]))
		elif am.has_method("is_muted"):
			_mute_check.set_pressed_no_signal(bool(am.call("is_muted")))
		if cfg.has("master_volume"):
			_volume_slider.set_value_no_signal(float(cfg["master_volume"]))
			_volume_label.text = "%d%%" % int(round(float(cfg["master_volume"]) * 100.0))
		elif am.has_method("get_master_volume"):
			var mv := float(am.call("get_master_volume"))
			_volume_slider.set_value_no_signal(mv)
			_volume_label.text = "%d%%" % int(round(mv * 100.0))

	var nc := get_node_or_null("/root/NetworkClient")
	if nc != null and nc.get("backend_url") != null and str(nc.get("backend_url")) != "":
		_backend_url_edit.text = str(nc.get("backend_url"))
	elif _backend_url_edit.text == "":
		_backend_url_edit.text = "http://localhost:8080"

	_settings_overlay.visible = true


func _on_volume_changed(val: float) -> void:
	_volume_label.text = "%d%%" % int(round(val * 100.0))
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_master_volume"):
		am.call("set_master_volume", val)


func _on_mute_toggled(toggled: bool) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("set_muted"):
			am.call("set_muted", toggled)
		elif am.has_method("is_muted") and am.has_method("toggle_mute"):
			if bool(am.call("is_muted")) != toggled:
				am.call("toggle_mute")
		elif am.has_method("toggle_mute"):
			am.call("toggle_mute")


func _on_save_settings_pressed() -> void:
	_play_sfx("ui_select")
	var prov_idx: int = _provider_option.selected
	var prov_id := "procedural"
	if prov_idx == 1:
		prov_id = "backend_proxy"
	elif prov_idx == 2:
		prov_id = "elevenlabs"

	var api_key: String = _api_key_edit.text.strip_edges()
	var backend_url: String = _backend_url_edit.text.strip_edges()
	if backend_url == "":
		backend_url = "http://localhost:8080"

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_sfx_config"):
		am.call("set_sfx_config", prov_id, api_key, backend_url)

	var nc := get_node_or_null("/root/NetworkClient")
	if nc != null and nc.has_method("set_backend_url"):
		nc.call("set_backend_url", backend_url)

	_settings_status.text = "Settings saved (%s)." % _provider_option.get_item_text(prov_idx)


func _on_quit_pressed() -> void:
	_play_sfx("ui_click")
	get_tree().quit()


func _make_epic_button(label_text: String, primary: bool, danger: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(360, 44 if not primary else 50)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 17 if primary else 15)

	var bg_normal := Color(0.14, 0.10, 0.05, 0.94) if primary else Color(0.07, 0.08, 0.14, 0.92)
	var bg_hover := Color(0.24, 0.16, 0.06, 0.98) if primary else Color(0.13, 0.14, 0.22, 0.96)
	var bg_press := Color(0.32, 0.21, 0.07, 1.0) if primary else Color(0.18, 0.16, 0.10, 1.0)
	var border_col := GOLD_BRIGHT if primary else (CRIMSON if danger else GOLD)
	var text_col := GOLD_BRIGHT if primary else (Color(0.98, 0.72, 0.70) if danger else IVORY)

	btn.add_theme_stylebox_override("normal", _make_panel_style(bg_normal, border_col, 2 if primary else 1, 7, 16, 8))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg_hover, GOLD_BRIGHT, 2, 7, 16, 8))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg_press, GOLD_BRIGHT, 2, 7, 16, 8))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.mouse_entered.connect(func() -> void: _play_sfx("ui_hover"))
	return btn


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


func _style_line_edit(le: LineEdit) -> void:
	le.add_theme_stylebox_override("normal", _make_panel_style(Color(0.04, 0.05, 0.09, 0.95), GOLD_DIM, 1, 5, 10, 6))
	le.add_theme_stylebox_override("focus", _make_panel_style(Color(0.06, 0.07, 0.13, 1.0), GOLD_BRIGHT, 2, 5, 10, 6))
	le.add_theme_color_override("font_color", IVORY)
	le.add_theme_color_override("font_placeholder_color", Color(0.62, 0.58, 0.48, 0.7))


func _get_char_name(gs: Node, char_id: String, fallback: String) -> String:
	if gs.has_method("get_character"):
		var data: Variant = gs.call("get_character", char_id)
		if data is Dictionary and data.has("name"):
			return str(data["name"])
	return fallback


func _play_sfx(id: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", id)
