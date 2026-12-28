extends Node
## Mahayudha NetworkClient autoload.
## Manages room creation/joining over REST and real-time 2-player match sync over WebSocket.
## Safe no-op in offline Solo vs AI mode.

signal connected_to_room(room_code: String, player_id: String, is_host: bool)
signal opponent_joined(info: Dictionary)
signal match_started(data: Dictionary)
signal opponent_state_received(state: Dictionary)
signal opponent_fired(data: Dictionary)
signal opponent_cast_astra(data: Dictionary)
signal opponent_hit(data: Dictionary)
signal opponent_disconnected()
signal connection_error(msg: String)

# Additional convenience signals for lobby / endgame UX
signal room_updated(info: Dictionary)
signal ready_updated(player_id: String, is_ready: bool, all_ready: bool)
signal match_over_received(data: Dictionary)
signal rematch_requested(data: Dictionary)
signal chat_emote_received(data: Dictionary)

const CONFIG_PATH := "user://net_config.cfg"
const DEFAULT_BACKEND_URL := "https://mahayudha-backend-143874765115.asia-east1.run.app"
const PING_INTERVAL_SEC := 12.0

var backend_url: String = DEFAULT_BACKEND_URL
var room_code: String = ""
var player_id: String = ""
var is_host: bool = false
var is_online: bool = false
var current_room_info: Dictionary = {}
var local_player_info: Dictionary = {}

var _ws: WebSocketPeer = WebSocketPeer.new()
var _ws_active: bool = false
var _ws_opened_emitted: bool = false
var _ping_timer: float = 0.0
var _http_create: HTTPRequest
var _http_join: HTTPRequest
var _pending_join_info: Dictionary = {}


func _ready() -> void:
	_load_config()
	_setup_http_nodes()


func _setup_http_nodes() -> void:
	_http_create = HTTPRequest.new()
	_http_create.name = "HttpCreateRoom"
	_http_create.timeout = 12.0
	add_child(_http_create)
	_http_create.request_completed.connect(_on_create_room_completed)

	_http_join = HTTPRequest.new()
	_http_join.name = "HttpJoinRoom"
	_http_join.timeout = 12.0
	add_child(_http_join)
	_http_join.request_completed.connect(_on_join_room_completed)


func _load_config() -> void:
	var env_url := OS.get_environment("MAHAYUDHA_BACKEND_URL").strip_edges()
	if not env_url.is_empty():
		backend_url = _normalize_url(env_url)
		return

	var cfg := ConfigFile.new()
	var err := cfg.load(CONFIG_PATH)
	if err == OK:
		var saved := str(cfg.get_value("network", "backend_url", DEFAULT_BACKEND_URL)).strip_edges()
		if not saved.is_empty():
			backend_url = _normalize_url(saved)
			return

	backend_url = DEFAULT_BACKEND_URL


func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("network", "backend_url", backend_url)
	cfg.save(CONFIG_PATH)


func _normalize_url(url: String) -> String:
	var cleaned := url.strip_edges()
	while cleaned.ends_with("/"):
		cleaned = cleaned.substr(0, cleaned.length() - 1)
	if cleaned.is_empty():
		return DEFAULT_BACKEND_URL
	return cleaned


func _to_ws_url(http_url: String, ws_path: String) -> String:
	var base := _normalize_url(http_url)
	if base.begins_with("https://"):
		base = "wss://" + base.substr(8)
	elif base.begins_with("http://"):
		base = "ws://" + base.substr(7)
	elif not base.begins_with("ws://") and not base.begins_with("wss://"):
		base = "ws://" + base
	if not ws_path.begins_with("/"):
		ws_path = "/" + ws_path
	return base + ws_path


func set_backend_url(url: String) -> void:
	backend_url = _normalize_url(url)
	_save_config()


func get_backend_url() -> String:
	return backend_url


func is_in_room() -> bool:
	return not room_code.is_empty() and not player_id.is_empty()


func is_ws_connected() -> bool:
	return _ws_active and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func create_room(player_name: String, character_id: String, astra_ids: Array) -> void:
	leave_room()
	local_player_info = {
		"player_name": player_name,
		"character_id": character_id,
		"astra_ids": astra_ids,
	}
	var payload := JSON.stringify(local_player_info)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var url := backend_url + "/api/rooms"
	var err := _http_create.request(url, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		connection_error.emit("Failed to send create room request (%s)." % error_string(err))


func join_room(code: String, player_name: String, character_id: String, astra_ids: Array) -> void:
	leave_room()
	var norm_code := code.strip_edges().to_upper()
	if norm_code.is_empty():
		connection_error.emit("Please enter a valid 6-character room code.")
		return

	_pending_join_info = {
		"code": norm_code,
		"player_name": player_name,
		"character_id": character_id,
		"astra_ids": astra_ids,
	}
	local_player_info = {
		"player_name": player_name,
		"character_id": character_id,
		"astra_ids": astra_ids,
	}
	var payload := JSON.stringify(local_player_info)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var url := backend_url + "/api/rooms/%s/join" % norm_code
	var err := _http_join.request(url, headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		connection_error.emit("Failed to send join room request (%s)." % error_string(err))


func _on_create_room_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		connection_error.emit(_format_http_error("Create room failed", result, response_code, body))
		return

	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		connection_error.emit("Invalid response from server when creating room.")
		return

	room_code = str(data.get("room_code", ""))
	player_id = str(data.get("player_id", ""))
	is_host = bool(data.get("is_host", true))
	var ws_path := str(data.get("ws_path", "/ws/%s/%s" % [room_code, player_id]))
	_connect_ws(ws_path)


func _on_join_room_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		connection_error.emit(_format_http_error("Join room failed", result, response_code, body))
		return

	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		connection_error.emit("Invalid response from server when joining room.")
		return

	room_code = str(data.get("room_code", _pending_join_info.get("code", "")))
	player_id = str(data.get("player_id", ""))
	is_host = false
	var ws_path := str(data.get("ws_path", "/ws/%s/%s" % [room_code, player_id]))
	_connect_ws(ws_path)


func _format_http_error(prefix: String, result: int, response_code: int, body: PackedByteArray) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "%s: cannot reach %s (result=%d)." % [prefix, backend_url, result]
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("detail"):
		return "%s: %s" % [prefix, str(parsed["detail"])]
	return "%s (HTTP %d)." % [prefix, response_code]


func _connect_ws(ws_path: String) -> void:
	var ws_url := _to_ws_url(backend_url, ws_path)
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(ws_url)
	if err != OK:
		connection_error.emit("WebSocket connect failed: %s" % error_string(err))
		_ws_active = false
		return
	_ws_active = true
	_ws_opened_emitted = false
	_ping_timer = 0.0


func _process(delta: float) -> void:
	if not _ws_active:
		return

	_ws.poll()
	var state := _ws.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _ws_opened_emitted:
			_ws_opened_emitted = true
			is_online = true
			connected_to_room.emit(room_code, player_id, is_host)
			# Broadcast full player profile immediately after connecting
			if not local_player_info.is_empty():
				var join_msg := local_player_info.duplicate()
				join_msg["type"] = "join"
				_send_json(join_msg)

		_ping_timer += delta
		if _ping_timer >= PING_INTERVAL_SEC:
			_ping_timer = 0.0
			_send_json({"type": "ping", "t": Time.get_ticks_msec()})

		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			_handle_packet(pkt.get_string_from_utf8())

	elif state == WebSocketPeer.STATE_CLOSED:
		var was_online := is_online
		_ws_active = false
		_ws_opened_emitted = false
		is_online = false
		if was_online:
			opponent_disconnected.emit()
		else:
			var close_code := _ws.get_close_code()
			var close_reason := _ws.get_close_reason()
			if close_code != 1000:
				connection_error.emit("Connection closed (%d): %s" % [close_code, close_reason])


func _handle_packet(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var msg: Dictionary = parsed
	var msg_type := str(msg.get("type", ""))

	match msg_type:
		"room_snapshot":
			current_room_info = msg.get("room", {})
			room_updated.emit(current_room_info)
		"join":
			if msg.has("room"):
				current_room_info = msg.get("room", {})
				room_updated.emit(current_room_info)
			var info: Dictionary = msg.get("player", {})
			opponent_joined.emit(info)
		"ready":
			ready_updated.emit(
				str(msg.get("player_id", "")),
				bool(msg.get("ready", false)),
				bool(msg.get("all_ready", false))
			)
		"start_match":
			match_started.emit(msg)
		"state":
			opponent_state_received.emit(msg)
		"fire_arrow":
			opponent_fired.emit(msg)
		"cast_astra":
			opponent_cast_astra.emit(msg)
		"hit":
			opponent_hit.emit(msg)
		"match_over":
			match_over_received.emit(msg)
		"rematch":
			rematch_requested.emit(msg)
		"chat_emote":
			chat_emote_received.emit(msg)
		"opponent_disconnected":
			opponent_disconnected.emit()
		"error":
			connection_error.emit(str(msg.get("detail", "Server error")))
		"pong":
			pass


func _send_json(payload: Dictionary) -> void:
	if not is_ws_connected():
		return
	_ws.send_text(JSON.stringify(payload))


func send_ready(is_ready: bool = true) -> void:
	_send_json({"type": "ready", "ready": is_ready})


func send_start_match(extra: Dictionary = {}) -> void:
	var msg := extra.duplicate()
	msg["type"] = "start_match"
	_send_json(msg)


func send_state(state_dict: Dictionary) -> void:
	if not is_ws_connected():
		return
	var msg := state_dict.duplicate()
	msg["type"] = "state"
	_send_json(msg)


func send_fire_arrow(origin: Vector3, dir: Vector3, power: float, astra_id: String = "") -> void:
	if not is_ws_connected():
		return
	_send_json({
		"type": "fire_arrow",
		"origin": _vec3_to_arr(origin),
		"dir": _vec3_to_arr(dir),
		"power": power,
		"astra_id": astra_id,
	})


func send_cast_astra(astra_id: String, origin: Vector3, target: Vector3) -> void:
	if not is_ws_connected():
		return
	_send_json({
		"type": "cast_astra",
		"astra_id": astra_id,
		"origin": _vec3_to_arr(origin),
		"target": _vec3_to_arr(target),
	})


func send_hit(damage: float, new_hp: float) -> void:
	if not is_ws_connected():
		return
	_send_json({
		"type": "hit",
		"damage": damage,
		"new_hp": new_hp,
	})


func send_match_over(winner_id: String) -> void:
	_send_json({"type": "match_over", "winner_id": winner_id})


func send_rematch() -> void:
	_send_json({"type": "rematch"})


func send_chat_emote(emote: String) -> void:
	_send_json({"type": "chat_emote", "emote": emote})


func leave_room() -> void:
	if _ws_active:
		_ws.close(1000, "Client left room")
	_ws_active = false
	_ws_opened_emitted = false
	is_online = false
	room_code = ""
	player_id = ""
	is_host = false
	current_room_info = {}


static func _vec3_to_arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


static func arr_to_vec3(arr: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if typeof(arr) == TYPE_ARRAY and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback
