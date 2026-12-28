extends Control

# Mahayudha — Main Menu
# Deep obsidian-navy translucent panels, antique hammered gold borders (#D8A944),
# glowing parchment/ivory typography, animated sacred mandala backdrop,
# and Audio/API Settings modal wired to AudioManager and NetworkClient.

const GOLD := Color(0.847, 0.663, 0.267, 1.0)         # #D8A944
const GOLD_BRIGHT := Color(0.965, 0.835, 0.482, 1.0)  # #F6D57B
const GOLD_DIM := Color(0.55, 0.42, 0.16, 0.85)
const OBSIDIAN := Color(0.045, 0.055, 0.102, 0.90)
const OBSIDIAN_DEEP := Color(0.025, 0.030, 0.062, 0.96)
const IVORY := Color(0.965, 0.922, 0.812, 1.0)
const IVORY_MUTED := Color(0.78, 0.72, 0.58, 0.92)
const CRIMSON := Color(0.78, 0.20, 0.18, 1.0)
const EMERALD := Color(0.14, 0.74, 0.44, 1.0)

const LOGO_PATH := "res://assets/icons/mahayudha_logo.png"

var _backdrop: _MenuBackdrop
var _settings_overlay: Control
var _volume_slider: HSlider
var _volume_label: Label
var _mute_check: CheckButton
var _provider_option: OptionButton
var _api_key_edit: LineEdit
var _backend_url_edit: LineEdit
var _settings_status: Label

static var _welcome_played: bool = false


class _MenuBackdrop extends Control:
	var _t: float = 0.0
	var _motes: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 108
		for i in range(42):
			_motes.append({
				"x": rng.randf(),
				"y": rng.randf(),
				"r": rng.randf_range(1.2, 3.4),
				"speed": rng.randf_range(0.008, 0.026),
				"drift": rng.randf_range(-0.008, 0.008),
				"phase": rng.randf_range(0.0, TAU),
				"gold": rng.randf() > 0.3,
			})

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return

		# Rich Kurukshetra dusk-to-obsidian vertical gradient
		var bands := 18
		for i in range(bands):
			var f0: float = float(i) / float(bands)
			var f1: float = float(i + 1) / float(bands)
			var c: Color
			if f0 < 0.55:
				c = Color(0.04, 0.045, 0.095).lerp(Color(0.11, 0.075, 0.085), f0 / 0.55)
			else:
				c = Color(0.11, 0.075, 0.085).lerp(Color(0.20, 0.115, 0.055), (f0 - 0.55) / 0.45)
			draw_rect(Rect2(0.0, f0 * h, w, (f1 - f0) * h + 1.5), c)

		# Warm solar halo near bottom center horizon
		var center := Vector2(w * 0.5, h * 0.42)
		for ring in range(6):
			var rad: float = (180.0 + ring * 75.0) * (minf(w, h) / 720.0)
			var alpha: float = 0.055 - ring * 0.007
			draw_circle(Vector2(w * 0.5, h * 0.88), rad, Color(0.95, 0.62, 0.22, maxf(alpha, 0.01)))

		# Distant Kurukshetra mountain ridge silhouette
		var ridge := PackedVector2Array([
			Vector2(0.0, h),
			Vector2(0.0, h * 0.78),
			Vector2(w * 0.11, h * 0.70),
			Vector2(w * 0.23, h * 0.76),
			Vector2(w * 0.34, h * 0.66),
			Vector2(w * 0.46, h * 0.74),
			Vector2(w * 0.58, h * 0.68),
			Vector2(w * 0.71, h * 0.75),
			Vector2(w * 0.84, h * 0.64),
			Vector2(w * 0.94, h * 0.73),
			Vector2(w, h * 0.70),
			Vector2(w, h),
		])
		draw_colored_polygon(ridge, Color(0.035, 0.032, 0.062, 0.72))

		# Rotating sacred golden mandala / Chakra rings
		var base_r: float = minf(w, h) * 0.38
		draw_arc(center, base_r, 0.0, TAU, 96, Color(0.847, 0.663, 0.267, 0.12), 2.0)
		draw_arc(center, base_r * 0.88, 0.0, TAU, 96, Color(0.847, 0.663, 0.267, 0.09), 1.5)
		draw_arc(center, base_r * 0.62, 0.0, TAU, 64, Color(0.965, 0.835, 0.482, 0.08), 1.5)

		var spokes := 16
		var rot1: float = _t * 0.055
		for s in range(spokes):
			var a: float = rot1 + (float(s) / float(spokes)) * TAU
			var p0 := center + Vector2(cos(a), sin(a)) * (base_r * 0.62)
			var p1 := center + Vector2(cos(a), sin(a)) * base_r
			draw_line(p0, p1, Color(0.847, 0.663, 0.267, 0.075), 1.2)
			var diamond := PackedVector2Array([
				p1 + Vector2(cos(a), sin(a)) * 8.0,
				p1 + Vector2(cos(a + PI * 0.5), sin(a + PI * 0.5)) * 4.0,
				p1 - Vector2(cos(a), sin(a)) * 6.0,
				p1 + Vector2(cos(a - PI * 0.5), sin(a - PI * 0.5)) * 4.0,
			])
			draw_colored_polygon(diamond, Color(0.965, 0.835, 0.482, 0.11))

		# Drifting ember / dust motes
		for m in _motes:
			var fy: float = fposmod(float(m["y"]) - _t * float(m["speed"]), 1.0)
			var fx: float = fposmod(float(m["x"]) + sin(_t * 0.6 + float(m["phase"])) * 0.015 + _t * float(m["drift"]), 1.0)
			var alpha: float = (0.35 + 0.35 * sin(_t * 2.2 + float(m["phase"]))) * (1.0 - fy * 0.35)
			var col: Color = Color(0.98, 0.82, 0.42, alpha) if bool(m["gold"]) else Color(0.95, 0.50, 0.24, alpha)
			draw_circle(Vector2(fx * w, fy * h), float(m["r"]), col)


func _ready() -> void:
	_build_ui()
	_build_settings_modal()
	if not _welcome_played:
		_welcome_played = true
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_narrator"):
			am.call("play_narrator", "welcome")


func _build_ui() -> void:
	# Animated Kurukshetra backdrop
	_backdrop = _MenuBackdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	# Outer ornamental frame border
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 18
	frame.offset_top = 18
	frame.offset_right = -18
	frame.offset_bottom = -18
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(0, 0, 0, 0)
	frame_sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.42)
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", frame_sb)
	add_child(frame)

	var center_vbox := VBoxContainer.new()
	center_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_vbox.offset_left = 40
	center_vbox.offset_top = 28
	center_vbox.offset_right = -40
	center_vbox.offset_bottom = -28
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_theme_constant_override("separation", 9)
	add_child(center_vbox)

	# Epic Mahayudha title emblem
	var logo_box := VBoxContainer.new()
	logo_box.alignment = BoxContainer.ALIGNMENT_CENTER
	logo_box.add_theme_constant_override("separation", 6)
	center_vbox.add_child(logo_box)

	var logo_tex := _load_texture_safe(LOGO_PATH)
	if logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = logo_tex
		logo_rect.custom_minimum_size = Vector2(360, 128)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo_box.add_child(logo_rect)
	else:
		var emblem_panel := PanelContainer.new()
		emblem_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		emblem_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.05, 0.09, 0.72), GOLD_BRIGHT, 2, 12, 24, 10))
		var emblem_lbl := Label.new()
		emblem_lbl.text = "⚔  KURUKSHETRA  ⚔"
		emblem_lbl.add_theme_font_size_override("font_size", 16)
		emblem_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
		emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emblem_panel.add_child(emblem_lbl)
		logo_box.add_child(emblem_panel)

	var title := Label.new()
	title.text = "MAHAYUDHA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", GOLD_BRIGHT)
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.01, 0.95))
	title.add_theme_constant_override("outline_size", 6)
	logo_box.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "EPIC ARCHERY DUELS OF KURUKSHETRA"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", IVORY_MUTED)
	logo_box.add_child(subtitle)

	# Ornamental gold divider
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(360, 2)
	div.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	div.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.7)
	center_vbox.add_child(div)

	# Main button stack inside translucent obsidian card
	var menu_panel := PanelContainer.new()
	menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu_panel.custom_minimum_size = Vector2(410, 0)
	menu_panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD, 2, 10, 26, 20))
	center_vbox.add_child(menu_panel)

	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 7)
	menu_panel.add_child(btn_col)

	var play_btn := _make_epic_button("PLAY (SOLO DUEL)", true)
	play_btn.pressed.connect(_on_play_solo_pressed)
	btn_col.add_child(play_btn)

	var mace_btn := _make_epic_button("MACE DUEL (BHIMA VS DURYODHANA)", true)
	mace_btn.pressed.connect(func() -> void:
		_play_sfx("ui_select")
		add_child(MaceSelect.new())
	)
	btn_col.add_child(mace_btn)

	var chars_btn := _make_epic_button("CHARACTERS", false)
	chars_btn.pressed.connect(_on_characters_pressed)
	btn_col.add_child(chars_btn)

	var astras_btn := _make_epic_button("ASTRAS", false)
	astras_btn.pressed.connect(_on_astras_pressed)
	btn_col.add_child(astras_btn)

	var mp_btn := _make_epic_button("FRIENDLY BATTLE (MULTIPLAYER)", false)
	mp_btn.pressed.connect(_on_multiplayer_pressed)
	btn_col.add_child(mp_btn)

	var settings_btn := _make_epic_button("AUDIO / API SETTINGS", false)
	settings_btn.pressed.connect(_on_settings_pressed)
	btn_col.add_child(settings_btn)

	var quit_btn := _make_epic_button("QUIT", false, true)
	quit_btn.pressed.connect(_on_quit_pressed)
	btn_col.add_child(quit_btn)

	# Footer matchup preview
	var gs := get_node_or_null("/root/GameState")
	var p_name := "Arjuna"
	var o_name := "Karna"
	if gs != null:
		p_name = _get_char_name(gs, str(gs.get("selected_player_char")), "Arjuna")
		o_name = _get_char_name(gs, str(gs.get("selected_opponent_char")), "Karna")
	var footer := Label.new()
	footer.text = "Selected Duel:  %s  vs  %s   •   Controls: WASD + Mouse + 1–5 Astras + R Reload" % [p_name, o_name]
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 13)
	footer.add_theme_color_override("font_color", Color(IVORY_MUTED.r, IVORY_MUTED.g, IVORY_MUTED.b, 0.85))
	center_vbox.add_child(footer)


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
	header.text = "AUDIO & API SETTINGS"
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
	vol_row.add_child(_volume_slider)
	_volume_label = Label.new()
	_volume_label.text = "85%"
	_volume_label.custom_minimum_size = Vector2(46, 0)
	_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_volume_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	vol_row.add_child(_volume_label)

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
	get_tree().change_scene_to_file("res://scenes/arena.tscn")


func _on_characters_pressed() -> void:
	_play_sfx("ui_click")
	get_tree().change_scene_to_file("res://scenes/char_select.tscn")


func _on_astras_pressed() -> void:
	_play_sfx("ui_click")
	get_tree().change_scene_to_file("res://scenes/astra_select.tscn")


func _on_multiplayer_pressed() -> void:
	_play_sfx("ui_click")
	get_tree().change_scene_to_file("res://scenes/multiplayer_lobby.tscn")


func _on_settings_pressed() -> void:
	_play_sfx("ui_click")
	_settings_status.text = ""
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
