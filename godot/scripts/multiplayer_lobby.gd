extends EpicScreen
## Play with a friend: one hosts and reads out a code, the other types it. The friend's hero walks
## onto the field when they join, and the duel starts once both have pressed START.

var _name_edit: LineEdit
var _url_edit: LineEdit
var _code_edit: LineEdit
var _code: Label
var _status: Label
var _choose: Control
var _room: Control
var _start: Button
var _copy: Button
var _plates := {}
var _friend_here := false
@onready var _gs := get_node("/root/GameState")
@onready var _nc := get_node("/root/NetworkClient")


func _ready() -> void:
	open("lobby", "PLAY WITH A FRIEND")
	var card := EpicUI.glass(Vector2(26, 20))
	card.custom_minimum_size.x = 420
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	_choose = VBoxContainer.new()
	_choose.add_theme_constant_override("separation", 10)
	v.add_child(_choose)
	_choose.add_child(_centred(EpicUI.text("YOUR NAME", 15, EpicUI.MUTED)))
	_name_edit = EpicUI.field("Warrior")
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.max_length = 20
	_name_edit.text = _gs.player_name
	_name_edit.text_changed.connect(func(_s: String) -> void: _refresh_plates())
	_choose.add_child(_name_edit)
	_choose.add_child(EpicUI.gap(4))
	var host := button("HOST A DUEL", _host, true, Vector2(360, 58))
	_choose.add_child(host)
	_choose.add_child(_centred(EpicUI.text("or type your friend's code", 16, EpicUI.MUTED)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_code_edit = EpicUI.field("CODE", Vector2(210, 56))
	_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_edit.max_length = 8
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.add_theme_font_size_override("font_size", 26)
	_code_edit.text_submitted.connect(func(_s: String) -> void: _join())
	row.add_child(_code_edit)
	row.add_child(button("JOIN", _join, false, Vector2(130, 56)))
	_choose.add_child(row)

	_room = VBoxContainer.new()
	_room.add_theme_constant_override("separation", 10)
	_room.visible = false
	v.add_child(_room)
	_room.add_child(_centred(EpicUI.text("DUEL CODE", 15, EpicUI.MUTED)))
	_code = _centred(EpicUI.gold("", 60))
	_room.add_child(_code)
	_copy = button("COPY CODE", func() -> void:
		DisplayServer.clipboard_set(_nc.room_code)
		_say("Code copied. Send it to your friend."), false, Vector2(360, 46))
	_room.add_child(_copy)
	_start = button("START", _ready_up, true, Vector2(360, 60))
	_start.disabled = true
	_room.add_child(_start)

	_status = _centred(EpicUI.text("Host a duel, or join with a code.", 17))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(360, 48)
	v.add_child(_status)
	place(card, Control.PRESET_CENTER, Vector2(0, 14))

	for spec in [["you", Control.PRESET_BOTTOM_LEFT, 64.0, HORIZONTAL_ALIGNMENT_LEFT], ["foe", Control.PRESET_BOTTOM_RIGHT, -64.0, HORIZONTAL_ALIGNMENT_RIGHT]]:
		var plate := VBoxContainer.new()
		plate.add_theme_constant_override("separation", 0)
		var who := EpicUI.text("", 28, Color(1.0, 0.88, 0.62), true)
		var hero := EpicUI.text("", 18, EpicUI.YOU if spec[0] == "you" else EpicUI.FOE)
		for l: Label in [who, hero]:
			l.horizontal_alignment = spec[3]
			plate.add_child(l)
		_plates[spec[0]] = [who, hero]
		place(plate, spec[1], Vector2(spec[2], -34))

	# The server address is for people who run their own; it stays folded away.
	var server := HBoxContainer.new()
	server.add_theme_constant_override("separation", 8)
	_url_edit = EpicUI.field("https://", Vector2(420, 40))
	_url_edit.text = _nc.backend_url
	_url_edit.add_theme_font_size_override("font_size", 15)
	_url_edit.visible = false
	server.add_child(_url_edit)
	server.add_child(button("SERVER", func() -> void: _url_edit.visible = not _url_edit.visible, false, Vector2(110, 40)))
	place(server, Control.PRESET_TOP_RIGHT, Vector2(-48, 34))

	_nc.connected_to_room.connect(_on_connected)
	_nc.room_updated.connect(_on_room)
	_nc.opponent_joined.connect(_on_friend)
	_nc.ready_updated.connect(_on_ready_updated)
	_nc.match_started.connect(_on_started)
	_nc.opponent_disconnected.connect(_on_friend_left)
	_nc.connection_error.connect(_on_error)
	_refresh_plates()
	host.grab_focus()


func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _say(s: String, bad := false) -> void:
	_status.text = s
	_status.add_theme_color_override("font_color", Color(1.0, 0.62, 0.52) if bad else EpicUI.IVORY)


func _refresh_plates(friend := "", hero := "") -> void:
	_plates["you"][0].text = _my_name()
	_plates["you"][1].text = _gs.get_character(_gs.selected_player_char)["name"]
	_plates["foe"][0].text = friend if _friend_here else "Waiting..."
	_plates["foe"][1].text = _gs.get_character(hero)["name"] if _friend_here else "your friend's hero"


func _my_name() -> String:
	var n := _name_edit.text.strip_edges()
	return n if not n.is_empty() else "Warrior"


func _prepare() -> void:
	sfx("ui_select")
	_gs.player_name = _my_name()
	var url := _url_edit.text.strip_edges()
	if not url.is_empty() and url != _nc.backend_url:
		_nc.set_backend_url(url)


func _host() -> void:
	_prepare()
	_say("Opening a duel...")
	_nc.create_room(_my_name(), _gs.selected_player_char, _gs.selected_astras.duplicate())


func _join() -> void:
	var code := _code_edit.text.strip_edges().to_upper()
	if code.length() < 4:
		_say("Type the code your friend sees on their screen.", true)
		return
	_prepare()
	_say("Joining %s..." % code)
	_nc.join_room(code, _my_name(), _gs.selected_player_char, _gs.selected_astras.duplicate())


func _on_connected(code: String, _id: String, host: bool) -> void:
	_gs.is_multiplayer_host = host  # decides who stands on which side
	_gs.current_room_code = code
	_choose.visible = false
	_room.visible = true
	_code.text = code
	_copy.visible = host
	if not _friend_here:
		_say("Send this code to your friend." if host else "Joined. Waiting for the host...")


## The one who joins second learns about the host from the room itself.
func _on_room(info: Dictionary) -> void:
	for p: Dictionary in info.get("players", []):
		if str(p.get("player_id")) != _nc.player_id and p.get("connected", false):
			_on_friend(p)


func _on_friend(info: Dictionary) -> void:
	var hero := str(info.get("character_id", ""))
	if not _gs.CHARACTERS.has(hero):
		hero = "karna"
	var first := not _friend_here
	_friend_here = true
	var who := str(info.get("player_name", "Challenger"))
	_gs.selected_opponent_char = hero
	_gs.opponent_name = who
	_refresh_plates(who, hero)
	stage.set_hero("foe", hero)
	stage.show_foe(true)
	if first:
		sfx("ui_select")
		_start.disabled = false
		_say("%s has come. Press START when you are ready." % who)


func _ready_up() -> void:
	sfx("ui_select")
	_start.disabled = true
	_say("Waiting for %s to press START..." % _gs.opponent_name)
	_nc.send_ready()


func _on_ready_updated(id: String, is_ready: bool, all_ready: bool) -> void:
	if all_ready:
		if _nc.is_host:  # one side opens the duel for both
			_nc.send_start_match()
	elif is_ready and id != _nc.player_id:
		_say("%s is ready. Press START!" % _gs.opponent_name)


func _on_started(_data: Dictionary) -> void:
	_gs.game_mode = "multiplayer"
	go("arena")


func _on_friend_left() -> void:
	if _leaving:
		return
	var alone: bool = _nc.is_online  # the server is still there, the friend is not
	_friend_here = false
	_start.disabled = true
	stage.show_foe(false)
	_refresh_plates()
	# The server keeps the empty place taken, so a new duel needs a new code.
	_nc.leave_room()
	_choose.visible = true
	_room.visible = false
	_say("Your friend left. Host a new duel to play again." if alone else "The connection was lost.", true)


func _on_error(msg: String) -> void:
	_say(msg, true)


func back_pressed() -> void:
	_nc.leave_room()
	super()
