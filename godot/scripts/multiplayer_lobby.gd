extends Control

# Mahayudha — Friendly Battle Multiplayer Lobby
# Create or join a 6-char room code (e.g. MAHA42) via NetworkClient to battle a friend.

const GOLD := Color(0.847, 0.663, 0.267, 1.0)
const GOLD_BRIGHT := Color(0.965, 0.835, 0.482, 1.0)
const GOLD_DIM := Color(0.48, 0.37, 0.15, 0.82)
const OBSIDIAN := Color(0.045, 0.055, 0.105, 0.92)
const IVORY := Color(0.965, 0.922, 0.812, 1.0)
const IVORY_MUTED := Color(0.76, 0.70, 0.56, 0.9)
const EMERALD := Color(0.14, 0.78, 0.44, 1.0)
const CRIMSON := Color(0.86, 0.26, 0.24, 1.0)
const SAPPHIRE := Color(0.26, 0.62, 0.96, 1.0)

var _name_edit: LineEdit
var _url_edit: LineEdit
var _join_code_edit: LineEdit
var _room_code_label: Label
var _copy_btn: Button
var _start_btn: Button
var _status_label: Label
var _error_banner: PanelContainer
var _error_label: Label

var _p1_name: Label
var _p1_char: Label
var _p1_portrait: TextureRect
var _p1_state: Label

var _p2_name: Label
var _p2_char: Label
var _p2_portrait: TextureRect
var _p2_state: Label

var _current_room: String = ""
var _is_host: bool = false
var _opponent_present: bool = false


func _ready() -> void:
	_build_ui()
	_load_defaults()
	_connect_network_signals()


func _exit_tree() -> void:
	_disconnect_network_signals()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.036, 0.042, 0.084, 1.0)
	add_child(bg)

	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.offset_left = 36
	root_vb.offset_top = 20
	root_vb.offset_right = -36
	root_vb.offset_bottom = -20
	root_vb.add_theme_constant_override("separation", 14)
	add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)

	var back_btn := _make_btn("← MENU", false)
	back_btn.custom_minimum_size = Vector2(120, 38)
	back_btn.pressed.connect(func() -> void:
		_play_sfx("ui_click")
		var nc := get_node_or_null("/root/NetworkClient")
		if nc != null and nc.has_method("leave_room"):
			nc.call("leave_room")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	hdr.add_child(back_btn)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_vb)

	var title := Label.new()
	title.text = "FRIENDLY BATTLE LOBBY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD_BRIGHT)
	title_vb.add_child(title)

	var sub := Label.new()
	sub.text = "Create a room code and share it with your friend (Desktop or Android APK)"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", IVORY_MUTED)
	title_vb.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(120, 0)
	hdr.add_child(spacer)

	# Config bar: Player Name + Backend URL
	var cfg_panel := PanelContainer.new()
	cfg_panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD_DIM, 2, 10, 18, 12))
	root_vb.add_child(cfg_panel)

	var cfg_hb := HBoxContainer.new()
	cfg_hb.add_theme_constant_override("separation", 18)
	cfg_panel.add_child(cfg_hb)

	var name_lbl := Label.new()
	name_lbl.text = "Your Name:"
	name_lbl.add_theme_color_override("font_color", IVORY)
	cfg_hb.add_child(name_lbl)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Warrior Name"
	_name_edit.custom_minimum_size = Vector2(200, 36)
	_style_line_edit(_name_edit)
	cfg_hb.add_child(_name_edit)

	var url_lbl := Label.new()
	url_lbl.text = "Backend Server:"
	url_lbl.add_theme_color_override("font_color", IVORY)
	cfg_hb.add_child(url_lbl)

	_url_edit = LineEdit.new()
	_url_edit.placeholder_text = "http://localhost:8080"
	_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_edit.custom_minimum_size = Vector2(260, 36)
	_style_line_edit(_url_edit)
	cfg_hb.add_child(_url_edit)

	# Error banner
	_error_banner = PanelContainer.new()
	_error_banner.visible = false
	_error_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.06, 0.07, 0.96), CRIMSON, 2, 8, 14, 8))
	root_vb.add_child(_error_banner)
	_error_label = Label.new()
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.80))
	_error_banner.add_child(_error_label)

	# Middle 2 columns: Host Create Room | Join Room
	var actions_hb := HBoxContainer.new()
	actions_hb.add_theme_constant_override("separation", 18)
	root_vb.add_child(actions_hb)

	# CREATE ROOM Card
	var create_card := PanelContainer.new()
	create_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_card.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD, 2, 10, 20, 16))
	actions_hb.add_child(create_card)

	var c_vb := VBoxContainer.new()
	c_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vb.add_theme_constant_override("separation", 10)
	create_card.add_child(c_vb)

	var c_title := Label.new()
	c_title.text = "HOST A ROOM"
	c_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c_title.add_theme_font_size_override("font_size", 18)
	c_title.add_theme_color_override("font_color", GOLD_BRIGHT)
	c_vb.add_child(c_title)

	var create_btn := _make_btn("CREATE ROOM", true)
	create_btn.custom_minimum_size = Vector2(220, 44)
	create_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	create_btn.pressed.connect(_on_create_room_pressed)
	c_vb.add_child(create_btn)

	var code_hb := HBoxContainer.new()
	code_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	code_hb.add_theme_constant_override("separation", 10)
	c_vb.add_child(code_hb)

	var code_frame := PanelContainer.new()
	code_frame.custom_minimum_size = Vector2(220, 56)
	code_frame.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.04, 0.08, 1.0), GOLD_BRIGHT, 2, 8, 12, 4))
	code_hb.add_child(code_frame)

	_room_code_label = Label.new()
	_room_code_label.text = "------"
	_room_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_code_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_room_code_label.add_theme_font_size_override("font_size", 30)
	_room_code_label.add_theme_color_override("font_color", GOLD_BRIGHT)
	code_frame.add_child(_room_code_label)

	_copy_btn = _make_btn("COPY", false)
	_copy_btn.custom_minimum_size = Vector2(84, 56)
	_copy_btn.disabled = true
	_copy_btn.pressed.connect(func() -> void:
		if _current_room != "":
			DisplayServer.clipboard_set(_current_room)
			_status_label.text = "Copied room code %s to clipboard!" % _current_room
			_play_sfx("ui_click")
	)
	code_hb.add_child(_copy_btn)

	# JOIN ROOM Card
	var join_card := PanelContainer.new()
	join_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_card.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, GOLD, 2, 10, 20, 16))
	actions_hb.add_child(join_card)

	var j_vb := VBoxContainer.new()
	j_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	j_vb.add_theme_constant_override("separation", 10)
	join_card.add_child(j_vb)

	var j_title := Label.new()
	j_title.text = "JOIN A FRIEND"
	j_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	j_title.add_theme_font_size_override("font_size", 18)
	j_title.add_theme_color_override("font_color", GOLD_BRIGHT)
	j_vb.add_child(j_title)

	_join_code_edit = LineEdit.new()
	_join_code_edit.placeholder_text = "ENTER 6-CHAR CODE (e.g. MAHA42)"
	_join_code_edit.max_length = 8
	_join_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_code_edit.custom_minimum_size = Vector2(280, 48)
	_join_code_edit.add_theme_font_size_override("font_size", 20)
	_style_line_edit(_join_code_edit)
	j_vb.add_child(_join_code_edit)

	var join_btn := _make_btn("JOIN ROOM", true)
	join_btn.custom_minimum_size = Vector2(220, 44)
	join_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	join_btn.pressed.connect(_on_join_room_pressed)
	j_vb.add_child(join_btn)

	# Live Player Slots
	var slots_hb := HBoxContainer.new()
	slots_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots_hb.add_theme_constant_override("separation", 24)
	root_vb.add_child(slots_hb)

	var p1_slot := _build_player_slot("PLAYER 1 (YOU)", EMERALD)
	_p1_name = p1_slot["name"]
	_p1_char = p1_slot["char"]
	_p1_portrait = p1_slot["portrait"]
	_p1_state = p1_slot["state"]
	slots_hb.add_child(p1_slot["panel"])

	var vs_lbl := Label.new()
	vs_lbl.text = "VS"
	vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_lbl.add_theme_font_size_override("font_size", 32)
	vs_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	slots_hb.add_child(vs_lbl)

	var p2_slot := _build_player_slot("PLAYER 2 (OPPONENT)", CRIMSON)
	_p2_name = p2_slot["name"]
	_p2_char = p2_slot["char"]
	_p2_portrait = p2_slot["portrait"]
	_p2_state = p2_slot["state"]
	slots_hb.add_child(p2_slot["panel"])

	# Status & Start Battle
	_status_label = Label.new()
	_status_label.text = "Ready to create or join a Friendly Battle room."
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", IVORY)
	root_vb.add_child(_status_label)

	_start_btn = _make_btn("START BATTLE", true)
	_start_btn.custom_minimum_size = Vector2(280, 50)
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_btn.disabled = true
	_start_btn.pressed.connect(_on_start_battle_pressed)
	root_vb.add_child(_start_btn)


func _build_player_slot(header_text: String, accent: Color) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(OBSIDIAN, accent, 2, 10, 16, 12))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	panel.add_child(hb)

	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(96, 96)
	portrait_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.13, 0.95), accent, 2, 8, 3, 3))
	hb.add_child(portrait_box)

	var portrait := TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait_box.add_child(portrait)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)

	var hdr := Label.new()
	hdr.text = header_text
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", accent.lightened(0.25))
	vb.add_child(hdr)

	var name_lbl := Label.new()
	name_lbl.text = "Waiting..."
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", GOLD_BRIGHT)
	vb.add_child(name_lbl)

	var char_lbl := Label.new()
	char_lbl.text = "—"
	char_lbl.add_theme_font_size_override("font_size", 13)
	char_lbl.add_theme_color_override("font_color", IVORY_MUTED)
	vb.add_child(char_lbl)

	var state_lbl := Label.new()
	state_lbl.text = "Disconnected"
	state_lbl.add_theme_font_size_override("font_size", 12)
	state_lbl.add_theme_color_override("font_color", IVORY_MUTED)
	vb.add_child(state_lbl)

	return {"panel": panel, "name": name_lbl, "char": char_lbl, "portrait": portrait, "state": state_lbl}


func _load_defaults() -> void:
	var gs := get_node_or_null("/root/GameState")
	var my_name := "Warrior"
	var my_char := "arjuna"
	if gs != null:
		var gn := str(gs.get("player_name"))
		if gn != "":
			my_name = gn
		var gc := str(gs.get("selected_player_char"))
		if gc != "":
			my_char = gc
	_name_edit.text = my_name

	var nc := get_node_or_null("/root/NetworkClient")
	if nc != null and nc.get("backend_url") != null and str(nc.get("backend_url")) != "":
		_url_edit.text = str(nc.get("backend_url"))
	else:
		_url_edit.text = "http://localhost:8080"

	_p1_name.text = my_name
	_p1_char.text = my_char.capitalize()
	_p1_portrait.texture = _load_texture_safe("res://assets/icons/portrait_%s.png" % my_char)
	_p1_state.text = "Ready to connect"
	_p1_state.add_theme_color_override("font_color", SAPPHIRE)


func _on_create_room_pressed() -> void:
	_hide_error()
	_play_sfx("ui_select")
	_apply_player_inputs()
	var nc := get_node_or_null("/root/NetworkClient")
	if nc == null or not nc.has_method("create_room"):
		_show_error("NetworkClient autoload is not available.")
		return
	var info := _get_local_loadout()
	_status_label.text = "Creating room on %s ..." % _url_edit.text.strip_edges()
	nc.call("create_room", info["name"], info["char"], info["astras"])


func _on_join_room_pressed() -> void:
	_hide_error()
	var code := _join_code_edit.text.strip_edges().to_upper()
	if code.length() < 4:
		_show_error("Please enter a valid 6-character room code (e.g. MAHA42).")
		return
	_play_sfx("ui_select")
	_apply_player_inputs()
	var nc := get_node_or_null("/root/NetworkClient")
	if nc == null or not nc.has_method("join_room"):
		_show_error("NetworkClient autoload is not available.")
		return
	var info := _get_local_loadout()
	_status_label.text = "Joining room %s ..." % code
	nc.call("join_room", code, info["name"], info["char"], info["astras"])


func _on_start_battle_pressed() -> void:
	_play_sfx("ui_select")
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("game_mode", "multiplayer")
	var nc := get_node_or_null("/root/NetworkClient")
	if nc != null and nc.has_method("send_ready"):
		nc.call("send_ready")
	_status_label.text = "Ready signal sent — entering Kurukshetra..."
	_start_btn.disabled = true


func _apply_player_inputs() -> void:
	var p_name := _name_edit.text.strip_edges()
	if p_name == "":
		p_name = "Warrior"
	var url := _url_edit.text.strip_edges()
	if url == "":
		url = "http://localhost:8080"
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("player_name", p_name)
	var nc := get_node_or_null("/root/NetworkClient")
	if nc != null and nc.has_method("set_backend_url"):
		nc.call("set_backend_url", url)
	_p1_name.text = p_name


func _get_local_loadout() -> Dictionary:
	var p_name := _name_edit.text.strip_edges()
	if p_name == "":
		p_name = "Warrior"
	var char_id := "arjuna"
	var astras: Array = ["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"]
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var c := str(gs.get("selected_player_char"))
		if c != "":
			char_id = c
		var sa: Variant = gs.get("selected_astras")
		if sa is Array and sa.size() > 0:
			astras = sa.duplicate()
	return {"name": p_name, "char": char_id, "astras": astras}


func _connect_network_signals() -> void:
	var nc := get_node_or_null("/root/NetworkClient")
	if nc == null:
		return
	if nc.has_signal("connected_to_room"):
		nc.connect("connected_to_room", _on_connected_to_room)
	if nc.has_signal("opponent_joined"):
		nc.connect("opponent_joined", _on_opponent_joined)
	if nc.has_signal("match_started"):
		nc.connect("match_started", _on_match_started)
	if nc.has_signal("opponent_disconnected"):
		nc.connect("opponent_disconnected", _on_opponent_disconnected)
	if nc.has_signal("connection_error"):
		nc.connect("connection_error", _on_connection_error)


func _disconnect_network_signals() -> void:
	var nc := get_node_or_null("/root/NetworkClient")
	if nc == null:
		return
	if nc.has_signal("connected_to_room") and nc.is_connected("connected_to_room", _on_connected_to_room):
		nc.disconnect("connected_to_room", _on_connected_to_room)
	if nc.has_signal("opponent_joined") and nc.is_connected("opponent_joined", _on_opponent_joined):
		nc.disconnect("opponent_joined", _on_opponent_joined)
	if nc.has_signal("match_started") and nc.is_connected("match_started", _on_match_started):
		nc.disconnect("match_started", _on_match_started)
	if nc.has_signal("opponent_disconnected") and nc.is_connected("opponent_disconnected", _on_opponent_disconnected):
		nc.disconnect("opponent_disconnected", _on_opponent_disconnected)
	if nc.has_signal("connection_error") and nc.is_connected("connection_error", _on_connection_error):
		nc.disconnect("connection_error", _on_connection_error)


func _on_connected_to_room(room_code: String, _player_id: String, is_host: bool) -> void:
	_current_room = room_code
	_is_host = is_host
	_room_code_label.text = room_code
	_copy_btn.disabled = false
	_p1_state.text = "Connected (%s)" % ("Host" if is_host else "Guest")
	_p1_state.add_theme_color_override("font_color", EMERALD)
	_status_label.text = "Room %s connected! Share this code with your friend." % room_code if is_host else "Joined room %s! Waiting for match start..." % room_code
	_start_btn.disabled = not _opponent_present


func _on_opponent_joined(info: Dictionary) -> void:
	_opponent_present = true
	var opp_name := str(info.get("name", info.get("player_name", "Challenger")))
	var opp_char := str(info.get("character_id", info.get("character", "karna")))
	_p2_name.text = opp_name
	_p2_char.text = opp_char.capitalize()
	_p2_portrait.texture = _load_texture_safe("res://assets/icons/portrait_%s.png" % opp_char)
	_p2_state.text = "Connected & Ready"
	_p2_state.add_theme_color_override("font_color", EMERALD)
	_start_btn.disabled = false
	_status_label.text = "%s joined the room! Press START BATTLE." % opp_name
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("selected_opponent_char", opp_char)


func _on_match_started(_data: Dictionary) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.set("game_mode", "multiplayer")
	get_tree().change_scene_to_file("res://scenes/arena.tscn")


func _on_opponent_disconnected() -> void:
	_opponent_present = false
	_p2_name.text = "Waiting..."
	_p2_char.text = "—"
	_p2_portrait.texture = null
	_p2_state.text = "Disconnected"
	_p2_state.add_theme_color_override("font_color", CRIMSON)
	_start_btn.disabled = true
	_status_label.text = "Opponent disconnected. Waiting for another warrior..."


func _on_connection_error(msg: String) -> void:
	_show_error(msg)
	_status_label.text = "Connection failed. Check backend URL and try again."


func _show_error(msg: String) -> void:
	_error_label.text = "⚠  %s" % msg
	_error_banner.visible = true


func _hide_error() -> void:
	_error_banner.visible = false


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


func _play_sfx(id: String) -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", id)
