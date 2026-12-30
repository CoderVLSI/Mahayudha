extends Node
## Mahayudha AudioManager autoload.
## Provides deterministic procedural PCM sound effects (zero external assets required)
## plus optional AI SFX API integration ("backend_proxy" or "elevenlabs") with local
## caching under user://sfx_cache/ and seamless fallback to procedural audio.

signal sfx_config_changed(provider: String, has_key: bool, endpoint: String)
signal api_sfx_cached(sfx_id: String, path: String)
signal api_sfx_failed(sfx_id: String, reason: String)
signal mute_changed(muted: bool)
signal master_volume_changed(linear: float)

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 16
const CONFIG_PATH: String = "user://sfx_config.cfg"
const CACHE_DIR: String = "user://sfx_cache"
const VOICE_DIR: String = "res://assets/audio/voices"
const DEFAULT_ELEVENLABS_ENDPOINT: String = "https://api.elevenlabs.io/v1/sound-generation"
const DEFAULT_BACKEND_ENDPOINT: String = "http://localhost:8080/api/sfx/generate"

## Configurable AI SFX settings (never hardcode real secrets).
var sfx_api_key: String = ""
var sfx_api_provider: String = "procedural" ## "procedural", "backend_proxy", "elevenlabs"
var sfx_api_endpoint: String = ""

var _master_volume: float = 0.85
var music_volume: float = 0.7  # of the Music bus, under the master volume
var _muted: bool = false
var _ambient_enabled: bool = true

var _cache: Dictionary = {} ## String -> AudioStream
var _voice_cache: Dictionary = {} ## String -> AudioStream
var _in_flight: Dictionary = {} ## String -> bool
var _failed_api: Dictionary = {} ## String -> bool
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _ambient_player: AudioStreamPlayer = null
var _voice_player: AudioStreamPlayer = null
var _heart_player: AudioStreamPlayer = null
var _http_pool: Array[HTTPRequest] = []

## Canonical list of all procedural SFX IDs and their AI generation prompts.
const SFX_PROMPTS: Dictionary = {
	"bow_draw": "taut wooden war bow creaking as bowstring is drawn tightly, rising tension, clean game foley",
	"bow_release": "crisp heavy bowstring twang and wooden snap releasing a war arrow, punchy game sfx",
	"arrow_whoosh": "high speed feathered arrow flying past with Doppler wind whoosh",
	"hit_impact": "heavy arrow hitting armor with punchy thud and brief metallic ring",
	"mace_swing": "huge heavy war mace swung hard through the air, deep whoosh, punchy game sfx",
	"mace_hit": "massive iron mace smashing into armored body, deep crunching thud, punchy game sfx",
	"mace_clang": "two heavy iron war maces colliding, loud ringing metal clang, game sfx",
	"mace_slam": "giant mace smashing the earth, ground cracking, deep boom with falling debris",
	"hit_shield": "sharp resonant brass shield deflection clang against arrow",
	"astra_agneyastra": "roaring sacred fire pillar whoosh with blazing crackling flames, epic fantasy spell",
	"astra_varunastra": "surging tidal water wave sweep with crystalline mystical chime, epic fantasy spell",
	"astra_nagastra": "mystic emerald serpent hiss with low resonant coiled energy pulse, dark fantasy spell",
	"astra_indrastra": "sharp sky thunder crack with electric lightning crackle, epic fantasy spell",
	"astra_brahmastra": "deep cosmic drone rising into radiant divine beam and massive resonant boom, ultimate spell",
	"astra_pashupatastra": "crimson violet divine energy surge with roaring vortex and metallic bell overtone",
	"astra_narayanastra": "celestial choir chord burst followed by rapid radiant volley of divine arrows",
	"astra_vajrastra": "shattering diamond thunderbolt strike with intense sub bass and bright electric tail",
	"astra_vayavyastra": "howling gale burst sweeping across a plain, epic fantasy wind spell",
	"astra_garudastra": "great eagle screech with rushing golden wings, epic fantasy spell",
	"astra_suryastra": "searing sunbeam rising hum with bright bell shimmer, epic fantasy spell",
	"astra_parvatastra": "mountain rock tearing and boulders crashing, deep rumble",
	"astra_sammohanastra": "hypnotic shimmering veena chime with dreamy low pulse, illusion spell",
	"astra_bhargavastra": "sky splitting open with a storm of falling arrows, epic fantasy",
	"astra_vasavishakti": "celestial dart piercing thunder crack with ringing metal tail, ultimate spell",
	"astra_brahmashirsha": "four cataclysmic cosmic detonations over a dark roaring drone, ultimate spell",
	"ui_click": "crisp antique gold metallic UI click sound",
	"ui_hover": "soft delicate brass UI hover chime",
	"ui_select": "resonant golden temple bell UI confirm chime",
	"conch_start": "ancient Indian Shankha conch shell horn battle call blowing firmly across a plain",
	"conch_victory": "triumphant Indian Shankha conch shell horn fanfare with rich brassy harmonics",
	"conch_defeat": "somber descending Indian Shankha conch shell horn call echoing across a battlefield",
}

## Voicing for the layered astra synth: noise filter sweep, chord, sub weight, pulses, decay.
const ASTRA_SYNTH: Dictionary = {
	"astra_vayavyastra": {"cut": [0.03, 0.34], "tones": [196.0, 294.0], "sub": 0.15, "pulses": 1, "decay": 1.2},
	"astra_garudastra": {"cut": [0.1, 0.24], "tones": [1174.0, 1567.0], "sub": 0.1, "pulses": 3, "decay": 2.2},
	"astra_suryastra": {"cut": [0.02, 0.12], "tones": [392.0, 587.0, 1175.0], "sub": 0.35, "pulses": 1, "decay": 1.0},
	"astra_parvatastra": {"cut": [0.05, 0.03], "tones": [49.0, 73.0], "sub": 0.75, "pulses": 6, "decay": 1.0},
	"astra_sammohanastra": {"cut": [0.01, 0.02], "tones": [349.0, 370.0, 523.0], "sub": 0.15, "pulses": 2, "decay": 1.0},
	"astra_bhargavastra": {"cut": [0.2, 0.3], "tones": [147.0, 220.0], "sub": 0.3, "pulses": 14, "decay": 0.9},
	"astra_vasavishakti": {"cut": [0.4, 0.05], "tones": [880.0, 1320.0, 1760.0], "sub": 0.65, "pulses": 1, "decay": 2.0},
	"astra_brahmashirsha": {"cut": [0.06, 0.16], "tones": [55.0, 82.0, 110.0], "sub": 0.8, "pulses": 4, "decay": 0.8},
}

const SFX_DURATIONS: Dictionary = {
	"bow_draw": 0.45,
	"bow_release": 0.25,
	"arrow_whoosh": 0.35,
	"hit_impact": 0.30,
	"hit_shield": 0.40,
	"mace_swing": 0.42,
	"mace_hit": 0.5,
	"mace_clang": 0.95,
	"mace_slam": 1.1,
	"astra_agneyastra": 1.35,
	"astra_varunastra": 1.40,
	"astra_nagastra": 1.35,
	"astra_indrastra": 1.25,
	"astra_brahmastra": 2.40,
	"astra_pashupatastra": 1.75,
	"astra_narayanastra": 1.80,
	"astra_vajrastra": 1.30,
	"astra_vayavyastra": 1.5,
	"astra_garudastra": 1.4,
	"astra_suryastra": 1.5,
	"astra_parvatastra": 2.0,
	"astra_sammohanastra": 1.7,
	"astra_bhargavastra": 2.0,
	"astra_vasavishakti": 1.8,
	"astra_brahmashirsha": 2.4,
	"ui_click": 0.12,
	"ui_hover": 0.08,
	"ui_select": 0.26,
	"conch_start": 1.90,
	"conch_victory": 2.40,
	"conch_defeat": 2.20,
}


func _ready() -> void:
	_ensure_cache_dir()
	_setup_audio_pool()
	_load_sfx_config()
	_apply_master_volume()
	if _ambient_enabled and DisplayServer.get_name() != "headless":
		start_ambient_wind()


func _ensure_cache_dir() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and not dir.dir_exists("sfx_cache"):
		dir.make_dir_recursive("sfx_cache")


func _setup_audio_pool() -> void:
	_players.clear()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		p.bus = "Master"
		add_child(p)
		_players.append(p)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientWindPlayer"
	_ambient_player.bus = "Master"
	_ambient_player.volume_db = -20.0
	add_child(_ambient_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = "Master"
	_voice_player.volume_db = 2.0
	add_child(_voice_player)


func _load_sfx_config() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(CONFIG_PATH)
	if err == OK:
		sfx_api_provider = str(cfg.get_value("sfx", "provider", "procedural")).to_lower()
		sfx_api_key = str(cfg.get_value("sfx", "api_key", ""))
		sfx_api_endpoint = str(cfg.get_value("sfx", "endpoint", ""))
		_master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.7)), 0.0, 1.0)
		_muted = bool(cfg.get_value("audio", "muted", false))
		_ambient_enabled = bool(cfg.get_value("audio", "ambient_enabled", true))

	# Environment overrides (useful for headless tests or desktop launches)
	var env_key := OS.get_environment("SFX_API_KEY")
	if not env_key.is_empty():
		sfx_api_key = env_key
	var env_provider := OS.get_environment("SFX_API_PROVIDER").to_lower()
	if env_provider in ["procedural", "backend_proxy", "elevenlabs"]:
		sfx_api_provider = env_provider
	var env_endpoint := OS.get_environment("SFX_API_ENDPOINT")
	if not env_endpoint.is_empty():
		sfx_api_endpoint = env_endpoint

	if not (sfx_api_provider in ["procedural", "backend_proxy", "elevenlabs"]):
		sfx_api_provider = "procedural"


func _save_sfx_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sfx", "provider", sfx_api_provider)
	cfg.set_value("sfx", "api_key", sfx_api_key)
	cfg.set_value("sfx", "endpoint", sfx_api_endpoint)
	cfg.set_value("audio", "master_volume", _master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "muted", _muted)
	cfg.set_value("audio", "ambient_enabled", _ambient_enabled)
	cfg.save(CONFIG_PATH)


## Public API: Configure SFX provider, API key, and endpoint.
func set_sfx_config(provider: String, api_key: String, endpoint: String = "") -> void:
	var norm_provider := provider.strip_edges().to_lower()
	if not (norm_provider in ["procedural", "backend_proxy", "elevenlabs"]):
		norm_provider = "procedural"
	sfx_api_provider = norm_provider
	sfx_api_key = api_key.strip_edges()
	sfx_api_endpoint = endpoint.strip_edges()
	_failed_api.clear()
	_save_sfx_config()
	sfx_config_changed.emit(sfx_api_provider, not sfx_api_key.is_empty(), sfx_api_endpoint)


## Public API: Get current SFX configuration (masks raw API key for UI safety if desired).
func get_sfx_config() -> Dictionary:
	return {
		"provider": sfx_api_provider,
		"api_key": sfx_api_key,
		"has_api_key": not sfx_api_key.is_empty(),
		"endpoint": sfx_api_endpoint,
		"master_volume": _master_volume,
		"muted": _muted,
		"ambient_enabled": _ambient_enabled,
	}


## Public API: Set master volume in linear range [0.0, 1.0].
func set_master_volume(linear: float) -> void:
	_master_volume = clampf(linear, 0.0, 1.0)
	_apply_master_volume()
	_save_sfx_config()
	master_volume_changed.emit(_master_volume)


func set_music_volume(linear: float) -> void:
	music_volume = clampf(linear, 0.0, 1.0)
	_apply_master_volume()
	_save_sfx_config()


func get_master_volume() -> float:
	return _master_volume


## Public API: Toggle master audio mute. Returns new muted state.
func toggle_mute() -> bool:
	_muted = not _muted
	_apply_master_volume()
	_save_sfx_config()
	mute_changed.emit(_muted)
	return _muted


func is_muted() -> bool:
	return _muted


func _apply_master_volume() -> void:
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx < 0:
		return
	AudioServer.set_bus_mute(bus_idx, _muted)
	var db := -80.0 if _master_volume <= 0.0001 else linear_to_db(_master_volume)
	AudioServer.set_bus_volume_db(bus_idx, db)
	var tunes := AudioServer.get_bus_index("Music")
	if tunes < 0:
		tunes = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(tunes, "Music")
		AudioServer.set_bus_send(tunes, "Master")
	# 70 % is the loudness that the scenes were mixed at
	AudioServer.set_bus_volume_db(tunes, -80.0 if music_volume <= 0.0001 else linear_to_db(music_volume / 0.7))


## Public API: Toggle ambient battlefield wind loop.
func set_ambient_enabled(enabled: bool) -> void:
	_ambient_enabled = enabled
	if _ambient_enabled:
		start_ambient_wind()
	else:
		stop_ambient_wind()
	_save_sfx_config()


func is_ambient_enabled() -> bool:
	return _ambient_enabled


func start_ambient_wind() -> void:
	if _ambient_player == null:
		return
	if _ambient_player.stream == null:
		if ResourceLoader.exists("res://assets/audio/music/ambience_battlefield.ogg"):
			var bed := load("res://assets/audio/music/ambience_battlefield.ogg") as AudioStreamOggVorbis
			bed.loop = true
			_ambient_player.stream = bed
		else:
			_ambient_player.stream = _generate_ambient_wind()
	if not _ambient_player.playing:
		_ambient_player.play()


var _music: AudioStreamPlayer = null
var _music_id := ""


## Fade over to a piece in assets/audio/music, or to silence with "".
func play_music(id: String) -> void:
	if id == _music_id:
		return
	_music_id = id
	if _music:
		var old := _music
		_music = null
		var out := old.create_tween()
		out.tween_property(old, "volume_db", -50.0, 1.2)
		out.tween_callback(old.queue_free)
	if id.is_empty():
		return
	var tune := load("res://assets/audio/music/%s.ogg" % id) as AudioStreamOggVorbis
	tune.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = tune
	_music.bus = "Music"
	_music.volume_db = -40.0
	add_child(_music)
	_music.play()
	_music.create_tween().tween_property(_music, "volume_db", -9.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_heartbeat(on: bool) -> void:
	if on and _heart_player == null:
		var beat := (load("res://assets/audio/sfx/heartbeat_loop.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		beat.loop_mode = AudioStreamWAV.LOOP_FORWARD
		beat.loop_end = int(beat.get_length() * beat.mix_rate)
		_heart_player = AudioStreamPlayer.new()
		_heart_player.stream = beat
		_heart_player.volume_db = -3.0
		add_child(_heart_player)
	if _heart_player and _heart_player.playing != on:
		_heart_player.playing = on


func stop_ambient_wind() -> void:
	if _ambient_player != null and _ambient_player.playing:
		_ambient_player.stop()


## Public API: Play a sound effect by ID with optional pitch and volume adjustments.
func play_sfx(id: String, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	var key := id.strip_edges().to_lower()
	if key.is_empty():
		return

	var stream := _get_or_create_stream(key)
	if stream == null:
		return

	var player := _acquire_player()
	if player == null:
		return
	player.stream = stream
	player.pitch_scale = clampf(pitch_scale, 0.25, 4.0)
	player.volume_db = volume_db
	player.play()


## Public API: Play a bundled ElevenLabs voice line by key (e.g. "narrator_welcome").
func play_voice(voice_key: String, volume_db: float = 2.0) -> void:
	var key := voice_key.strip_edges().to_lower()
	if key.is_empty() or _voice_player == null:
		return

	var stream := _load_voice_stream(key)
	if stream == null:
		return

	_voice_player.stream = stream
	_voice_player.volume_db = volume_db
	_voice_player.play()


## Public API: Play a narrator voice cue (loads "narrator_<cue>.mp3").
func play_narrator(cue: String) -> void:
	var c := cue.strip_edges().to_lower()
	if c.is_empty():
		return
	play_voice("narrator_" + c)


## Public API: Play hero selection voice line (loads "<hero_id>_select.mp3").
func play_hero_select_voice(hero_id: String) -> void:
	var h := hero_id.strip_edges().to_lower()
	if h.is_empty():
		return
	play_voice(h + "_select")


## Public API: Play hero Astra chant voice line.
## Falls back to "arjuna_astra_<astra_id>.mp3" when a hero-specific clip is not present.
func play_hero_astra_voice(hero_id: String, astra_id: String) -> void:
	var h := hero_id.strip_edges().to_lower()
	var a := astra_id.strip_edges().to_lower()
	if a.is_empty():
		return
	var primary_key := "%s_astra_%s" % [h, a]
	if not h.is_empty() and _load_voice_stream(primary_key) != null:
		play_voice(primary_key)
		return
	var fallback_key := "arjuna_astra_%s" % a
	if _load_voice_stream(fallback_key) != null:
		play_voice(fallback_key)


## Public API: Stop any currently playing voice line.
func stop_voice() -> void:
	if _voice_player != null and _voice_player.playing:
		_voice_player.stop()


func _load_voice_stream(voice_key: String) -> AudioStream:
	if _voice_cache.has(voice_key):
		return _voice_cache[voice_key]

	var path := "%s/%s.mp3" % [VOICE_DIR, voice_key]
	var loaded: AudioStream = null

	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AudioStream:
			loaded = res as AudioStream

	# Fallback for unimported raw MP3 files during CLI/headless runs
	if loaded == null and FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.size() > 128:
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			loaded = mp3

	if loaded != null:
		_voice_cache[voice_key] = loaded
	return loaded


## Public API: List all built-in procedural sound effect IDs.
func list_sfx_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in SFX_PROMPTS.keys():
		ids.append(str(k))
	ids.sort()
	return ids


## Public API: Explicitly fetch & cache an SFX from the configured AI API provider.
func prefetch_sfx_from_api(id: String) -> void:
	var key := id.strip_edges().to_lower()
	if not _should_try_api(key):
		return
	_request_api_sfx(key)


## Returns the cached AudioStream (API cache if available, else procedural PCM).
func get_sfx_stream(id: String) -> AudioStream:
	return _get_or_create_stream(id.strip_edges().to_lower())


func _acquire_player() -> AudioStreamPlayer:
	if _players.is_empty():
		return null
	for _i in range(_players.size()):
		var p := _players[_next_player_idx]
		_next_player_idx = (_next_player_idx + 1) % _players.size()
		if not p.playing:
			return p
	var fallback := _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	return fallback


func _get_or_create_stream(id: String) -> AudioStream:
	if _cache.has(id):
		return _cache[id]

	# Check disk cache for previously downloaded API audio when using a non-procedural provider.
	if sfx_api_provider != "procedural":
		var disk_stream := _load_cached_api_stream(id)
		if disk_stream != null:
			_cache[id] = disk_stream
			return disk_stream
		if _should_try_api(id):
			_request_api_sfx(id)

	# Recorded sound shipped with the game; the synthesiser covers whatever is missing.
	var path := "res://assets/audio/sfx/%s.wav" % id
	if ResourceLoader.exists(path):
		_cache[id] = load(path)
		return _cache[id]

	var proc_stream := _synthesize_sfx(id)
	_cache[id] = proc_stream
	return proc_stream


func _should_try_api(id: String) -> bool:
	if sfx_api_provider == "procedural":
		return false
	if _in_flight.has(id) or _failed_api.has(id):
		return false
	if sfx_api_provider == "elevenlabs":
		return not sfx_api_key.is_empty()
	if sfx_api_provider == "backend_proxy":
		var endpoint := sfx_api_endpoint if not sfx_api_endpoint.is_empty() else DEFAULT_BACKEND_ENDPOINT
		return not endpoint.is_empty()
	return false


func _load_cached_api_stream(id: String) -> AudioStream:
	var mp3_path := "%s/%s.mp3" % [CACHE_DIR, id]
	if FileAccess.file_exists(mp3_path):
		var bytes := FileAccess.get_file_as_bytes(mp3_path)
		if bytes.size() > 128:
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3

	var wav_path := "%s/%s.wav" % [CACHE_DIR, id]
	if FileAccess.file_exists(wav_path):
		var bytes := FileAccess.get_file_as_bytes(wav_path)
		var wav := _parse_wav_bytes(bytes)
		if wav != null:
			return wav

	return null


func _request_api_sfx(id: String) -> void:
	_in_flight[id] = true
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)
	_http_pool.append(req)
	req.request_completed.connect(_on_api_request_completed.bind(id, req))

	var prompt: String = str(SFX_PROMPTS.get(id, "epic ancient Indian battlefield sound effect: " + id))
	var duration_sec: float = float(SFX_DURATIONS.get(id, 1.0))

	var url: String = ""
	var headers := PackedStringArray(["Content-Type: application/json"])
	var body_dict: Dictionary = {}

	if sfx_api_provider == "elevenlabs":
		url = sfx_api_endpoint if not sfx_api_endpoint.is_empty() else DEFAULT_ELEVENLABS_ENDPOINT
		headers.append("xi-api-key: " + sfx_api_key)
		body_dict = {
			"text": prompt,
			"duration_seconds": clampf(duration_sec, 0.5, 10.0),
			"prompt_influence": 0.45,
		}
	else:
		# backend_proxy
		url = sfx_api_endpoint if not sfx_api_endpoint.is_empty() else DEFAULT_BACKEND_ENDPOINT
		if not sfx_api_key.is_empty():
			headers.append("X-SFX-API-Key: " + sfx_api_key)
		body_dict = {
			"sfx_id": id,
			"prompt": prompt,
			"duration_seconds": clampf(duration_sec, 0.5, 10.0),
		}

	var err := req.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify(body_dict))
	if err != OK:
		_cleanup_http(req, id)
		_failed_api[id] = true
		api_sfx_failed.emit(id, "HTTPRequest failed to start (code %d)" % err)


func _on_api_request_completed(
	result: int,
	response_code: int,
	headers: PackedStringArray,
	body: PackedByteArray,
	id: String,
	req: HTTPRequest
) -> void:
	_cleanup_http(req, id)

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_failed_api[id] = true
		api_sfx_failed.emit(id, "HTTP %d (result %d)" % [response_code, result])
		return

	if body.size() < 64:
		_failed_api[id] = true
		api_sfx_failed.emit(id, "Empty audio response")
		return

	var content_type := _get_header_value(headers, "content-type").to_lower()
	if content_type.contains("application/json"):
		var text := body.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("fallback"):
			_failed_api[id] = true
			api_sfx_failed.emit(id, str(parsed.get("reason", "Server requested procedural fallback")))
			return
		_failed_api[id] = true
		api_sfx_failed.emit(id, "Unexpected JSON response from SFX endpoint")
		return

	var is_wav := content_type.contains("wav") or (
		body.size() > 12
		and body[0] == 0x52 and body[1] == 0x49 and body[2] == 0x46 and body[3] == 0x46 # "RIFF"
	)

	var ext := "wav" if is_wav else "mp3"
	var out_path := "%s/%s.%s" % [CACHE_DIR, id, ext]
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(body)
		f.close()

	var loaded: AudioStream = null
	if is_wav:
		loaded = _parse_wav_bytes(body)
	else:
		var mp3 := AudioStreamMP3.new()
		mp3.data = body
		loaded = mp3

	if loaded != null:
		_cache[id] = loaded
		api_sfx_cached.emit(id, out_path)
	else:
		_failed_api[id] = true
		api_sfx_failed.emit(id, "Failed to decode cached audio stream")


func _cleanup_http(req: HTTPRequest, id: String) -> void:
	_in_flight.erase(id)
	_http_pool.erase(req)
	if is_instance_valid(req):
		req.queue_free()


func _get_header_value(headers: PackedStringArray, name_lower: String) -> String:
	for h in headers:
		var idx := h.find(":")
		if idx > 0 and h.substr(0, idx).strip_edges().to_lower() == name_lower:
			return h.substr(idx + 1).strip_edges()
	return ""


## Lightweight RIFF/WAV PCM decoder (supports 8/16-bit mono/stereo uncompressed PCM).
func _parse_wav_bytes(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	if bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null

	var pos: int = 12
	var audio_format: int = 1
	var num_channels: int = 1
	var sample_rate: int = SAMPLE_RATE
	var bits_per_sample: int = 16
	var pcm_data := PackedByteArray()

	while pos + 8 <= bytes.size():
		var chunk_id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var chunk_size: int = bytes.decode_u32(pos + 4)
		pos += 8
		if chunk_id == "fmt " and chunk_size >= 16 and pos + chunk_size <= bytes.size():
			audio_format = bytes.decode_u16(pos)
			num_channels = bytes.decode_u16(pos + 2)
			sample_rate = bytes.decode_u32(pos + 4)
			bits_per_sample = bytes.decode_u16(pos + 14)
		elif chunk_id == "data" and pos + chunk_size <= bytes.size():
			pcm_data = bytes.slice(pos, pos + chunk_size)
			break
		pos += chunk_size
		if (chunk_size % 2) == 1:
			pos += 1

	if audio_format != 1 or pcm_data.is_empty():
		return null

	var wav := AudioStreamWAV.new()
	wav.mix_rate = sample_rate
	wav.stereo = (num_channels >= 2)
	wav.format = AudioStreamWAV.FORMAT_16_BITS if bits_per_sample == 16 else AudioStreamWAV.FORMAT_8_BITS
	wav.data = pcm_data
	return wav


# ==============================================================================
# Procedural PCM Synthesizer (100% Deterministic, Zero External Assets)
# ==============================================================================

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var count := samples.size()
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var s := clampf(samples[i], -0.99, 0.99)
		var iv := int(round(s * 32767.0))
		pcm.encode_s16(i * 2, iv)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav


func _rng_for(id: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var seed_val: int = 1337
	for i in range(id.length()):
		seed_val = int((seed_val * 31 + id.unicode_at(i)) & 0x7FFFFFFF)
	rng.seed = seed_val
	return rng


func _env_adsr(t: float, dur: float, a: float, d: float, s_level: float, r: float) -> float:
	if t < 0.0 or t > dur:
		return 0.0
	if t < a:
		return t / maxf(a, 0.0001)
	if t < a + d:
		return lerpf(1.0, s_level, (t - a) / maxf(d, 0.0001))
	if t > dur - r:
		return lerpf(s_level, 0.0, (t - (dur - r)) / maxf(r, 0.0001))
	return s_level


func _synthesize_sfx(id: String) -> AudioStreamWAV:
	match id:
		"bow_draw":
			return _gen_bow_draw()
		"bow_release":
			return _gen_bow_release()
		"arrow_whoosh":
			return _gen_arrow_whoosh()
		"hit_impact":
			return _gen_hit_impact()
		"hit_shield":
			return _gen_hit_shield()
		"mace_swing", "mace_hit", "mace_clang", "mace_slam":
			return _gen_mace(id)
		"astra_agneyastra":
			return _gen_astra_agneyastra()
		"astra_varunastra":
			return _gen_astra_varunastra()
		"astra_nagastra":
			return _gen_astra_nagastra()
		"astra_indrastra":
			return _gen_astra_indrastra()
		"astra_brahmastra":
			return _gen_astra_brahmastra()
		"astra_pashupatastra":
			return _gen_astra_pashupatastra()
		"astra_narayanastra":
			return _gen_astra_narayanastra()
		"astra_vajrastra":
			return _gen_astra_vajrastra()
		"ui_click":
			return _gen_ui_click()
		"ui_hover":
			return _gen_ui_hover()
		"ui_select":
			return _gen_ui_select()
		"conch_start":
			return _gen_conch_start()
		"conch_victory":
			return _gen_conch_victory()
		"conch_defeat":
			return _gen_conch_defeat()
		_:
			if ASTRA_SYNTH.has(id):
				return _gen_astra_layered(id)
			return _gen_ui_click()


## Weight for the maces: air, body, ringing iron and breaking earth from the same parts.
func _gen_mace(id: String) -> AudioStreamWAV:
	var dur: float = {"mace_swing": 0.42, "mace_hit": 0.5, "mace_clang": 0.95, "mace_slam": 1.1}[id]
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for(id)
	var phase: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var x := 0.0
		if id == "mace_swing":
			var swell := pow(sin(PI * clampf(t / dur, 0.0, 1.0)), 2.2)
			lp = lerpf(lp, white, 0.03 + 0.10 * swell)
			lp2 = lerpf(lp2, lp, 0.25)
			x = lp2 * 2.6 * swell
		else:
			var deep: float = {"mace_hit": 62.0, "mace_clang": 90.0, "mace_slam": 41.0}[id]
			phase += TAU * (deep + deep * 2.2 * exp(-t * 34.0)) / float(SAMPLE_RATE)
			x = sin(phase) * exp(-t * {"mace_hit": 13.0, "mace_clang": 20.0, "mace_slam": 5.0}[id]) * 0.85
			lp = lerpf(lp, white, 0.22 if id == "mace_hit" else 0.07)
			x += white * exp(-t * 120.0) * 0.5
			if id == "mace_clang":
				for f in [[523.0, 5.0, 0.22], [1187.0, 6.0, 0.2], [1873.0, 8.0, 0.16], [2741.0, 11.0, 0.12], [3929.0, 16.0, 0.08]]:
					x += sin(TAU * f[0] * t) * exp(-t * f[1]) * f[2]
			elif id == "mace_hit":
				x += lp * exp(-t * 22.0) * 0.9
			else:
				x += lp * exp(-t * 4.2) * (0.9 + 0.9 * maxf(0.0, sin(t * 61.0) * sin(t * 23.0)))
		out[i] = clampf(x, -1.0, 1.0) * minf(1.0, (dur - t) * 40.0)
	return _make_wav(out)


func _gen_bow_draw() -> AudioStreamWAV:
	var dur: float = 0.45
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("bow_draw")
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var freq := lerpf(95.0, 260.0, u * u) + sin(TAU * 18.0 * t) * 14.0
		phase += TAU * freq / float(SAMPLE_RATE)
		# Stick-slip wooden creak envelope
		var creak_gate := 0.45 + 0.55 * maxf(0.0, sin(TAU * lerpf(9.0, 24.0, u) * t))
		var wood := (sin(phase) * 0.6 + sin(phase * 2.13) * 0.25) * creak_gate
		var white := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, white, 0.08 + 0.14 * u)
		var env := _env_adsr(t, dur, 0.04, 0.1, 0.65, 0.12)
		out[i] = (wood * 0.35 + lp * 0.25 * u) * env
	return _make_wav(out)


func _gen_bow_release() -> AudioStreamWAV:
	var dur: float = 0.25
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("bow_release")
	var phase: float = 0.0
	var hp_prev: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		# Plucked bowstring pitch drop
		var freq := 135.0 + 190.0 * exp(-t * 28.0)
		phase += TAU * freq / float(SAMPLE_RATE)
		var string_twang := (sin(phase) * 0.65 + sin(phase * 2.0) * 0.3 + sin(phase * 3.0) * 0.12) * exp(-t * 14.0)
		var snap_noise := (rng.randf_range(-1.0, 1.0) - hp_prev) * 0.45 * exp(-t * 75.0)
		hp_prev = rng.randf_range(-1.0, 1.0)
		out[i] = (string_twang * 0.72 + snap_noise * 0.6)
	return _make_wav(out)


func _gen_arrow_whoosh() -> AudioStreamWAV:
	var dur: float = 0.35
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("arrow_whoosh")
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var white := rng.randf_range(-1.0, 1.0)
		# Doppler bandpass sweep
		var cutoff := lerpf(0.06, 0.38, sin(PI * u))
		lp1 = lerpf(lp1, white, cutoff)
		lp2 = lerpf(lp2, lp1, cutoff * 0.5)
		var band := lp1 - lp2
		var env := sin(PI * u) * sin(PI * u)
		var whistle := sin(TAU * lerpf(1600.0, 720.0, u) * t) * 0.08 * env
		out[i] = band * 1.45 * env + whistle
	return _make_wav(out)


func _gen_hit_impact() -> AudioStreamWAV:
	var dur: float = 0.30
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("hit_impact")
	var phase: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var f_body := 68.0 + 140.0 * exp(-t * 36.0)
		phase += TAU * f_body / float(SAMPLE_RATE)
		var thud := sin(phase) * exp(-t * 16.0)
		var metallic := (sin(TAU * 760.0 * t) * 0.4 + sin(TAU * 1190.0 * t) * 0.25) * exp(-t * 22.0)
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 65.0)
		out[i] = thud * 0.72 + metallic * 0.28 + crack * 0.35
	return _make_wav(out)


func _gen_hit_shield() -> AudioStreamWAV:
	var dur: float = 0.40
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("hit_shield")
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var clang := (
			sin(TAU * 520.0 * t) * 0.35
			+ sin(TAU * 814.0 * t) * 0.30
			+ sin(TAU * 1340.0 * t) * 0.22
			+ sin(TAU * 1985.0 * t) * 0.13
		) * exp(-t * 9.5)
		var transient := rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.4
		out[i] = clang * 0.78 + transient
	return _make_wav(out)


func _gen_astra_layered(id: String) -> AudioStreamWAV:
	var cfg: Dictionary = ASTRA_SYNTH[id]
	var dur: float = SFX_DURATIONS[id]
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for(id)
	var lp: float = 0.0
	var tones: Array = cfg["tones"]
	var pulses: float = float(cfg["pulses"])
	var decay: float = cfg["decay"]
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(cfg["cut"][0], cfg["cut"][1], u))
		var pt := fmod(u * pulses, 1.0) * dur / pulses
		var hit := exp(-pt * (3.0 + pulses * 0.8))
		var tone := 0.0
		for f in tones:
			tone += sin(TAU * f * t + 0.6 * sin(TAU * 5.0 * t))
		tone *= 0.30 / tones.size() * exp(-t * decay)
		var sub := sin(TAU * (44.0 + 90.0 * exp(-pt * 12.0)) * pt) * float(cfg["sub"]) * hit
		var env := _env_adsr(t, dur, 0.04, 0.2, 0.8, dur * 0.4)
		out[i] = clampf((lp * (0.5 + 1.1 * hit) + sub + tone) * env, -0.98, 0.98)
	return _make_wav(out)


func _gen_astra_agneyastra() -> AudioStreamWAV:
	var dur: float = 1.35
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_agneyastra")
	var lp: float = 0.0
	var sub_phase: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var white := rng.randf_range(-1.0, 1.0)
		var roar_cut := lerpf(0.05, 0.26, sin(PI * clampf(u * 1.1, 0.0, 1.0)))
		lp = lerpf(lp, white, roar_cut)
		# Crackling embers
		var crackle := 0.0
		if rng.randf() > 0.985:
			crackle = rng.randf_range(-1.0, 1.0) * 0.75
		sub_phase += TAU * lerpf(55.0, 110.0, u * 0.5) / float(SAMPLE_RATE)
		var rumble := sin(sub_phase) * 0.35
		var env := _env_adsr(t, dur, 0.08, 0.20, 0.78, 0.45)
		out[i] = (lp * 0.85 + rumble + crackle * 0.4) * env
	return _make_wav(out)


func _gen_astra_varunastra() -> AudioStreamWAV:
	var dur: float = 1.40
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_varunastra")
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var white := rng.randf_range(-1.0, 1.0)
		var wave_mod := 0.5 + 0.5 * sin(TAU * 1.8 * t)
		var cut := lerpf(0.04, 0.30, wave_mod * sin(PI * u))
		lp1 = lerpf(lp1, white, cut)
		lp2 = lerpf(lp2, lp1, cut * 0.45)
		var surf := lp1 * 0.7 + (lp1 - lp2) * 0.4
		# Crystalline water chime
		var chime := (
			sin(TAU * 528.0 * t) * 0.14
			+ sin(TAU * 792.0 * t) * 0.09
			+ sin(TAU * 1056.0 * t) * 0.06
		) * exp(-t * 2.4)
		var env := _env_adsr(t, dur, 0.15, 0.25, 0.72, 0.50)
		out[i] = surf * env * 0.95 + chime
	return _make_wav(out)


func _gen_astra_nagastra() -> AudioStreamWAV:
	var dur: float = 1.35
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_nagastra")
	var lp: float = 0.0
	var prev_w: float = 0.0
	var coil_phase: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var w := rng.randf_range(-1.0, 1.0)
		# Serpent high-frequency hiss
		var hp := w - prev_w
		prev_w = w
		lp = lerpf(lp, hp, 0.35)
		var hiss_env := _env_adsr(t, dur, 0.06, 0.2, 0.65, 0.45)
		# Mystic emerald coil pulse
		var pulse_freq := lerpf(160.0, 290.0, 0.5 + 0.5 * sin(TAU * 5.2 * t))
		coil_phase += TAU * pulse_freq / float(SAMPLE_RATE)
		var coil := (sin(coil_phase) * 0.6 + sin(coil_phase * 1.5) * 0.28) * (0.55 + 0.45 * sin(TAU * 6.5 * t))
		out[i] = (lp * 0.48 + coil * 0.42) * hiss_env
	return _make_wav(out)


func _gen_astra_indrastra() -> AudioStreamWAV:
	var dur: float = 1.25
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_indrastra")
	var lp: float = 0.0
	var sub_phase: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		# Sharp lightning snap
		var crack := w * exp(-t * 28.0) * 0.95
		# Rolling thunder body
		lp = lerpf(lp, w, 0.07)
		var thunder := lp * exp(-maxf(t - 0.04, 0.0) * 2.4) * 1.15
		sub_phase += TAU * (52.0 + 40.0 * exp(-t * 5.0)) / float(SAMPLE_RATE)
		var sub := sin(sub_phase) * exp(-t * 3.0) * 0.45
		# Electric arcs
		var zap := 0.0
		if rng.randf() > 0.96 and t < 0.7:
			zap = sin(TAU * rng.randf_range(1400.0, 3200.0) * t) * 0.35 * exp(-t * 3.2)
		out[i] = clampf(crack + thunder + sub + zap, -0.98, 0.98)
	return _make_wav(out)


func _gen_astra_brahmastra() -> AudioStreamWAV:
	var dur: float = 2.40
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_brahmastra")
	var drone_phase: float = 0.0
	var beam_phase: float = 0.0
	var lp: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		# Deep cosmic Om-like choir drone
		var base := 73.42 # D2
		drone_phase += TAU * base / float(SAMPLE_RATE)
		var choir := (
			sin(drone_phase) * 0.35
			+ sin(drone_phase * 1.5) * 0.22
			+ sin(drone_phase * 2.0) * 0.18
			+ sin(drone_phase * 3.0) * 0.10
		)
		# Rising divine energy beam (0..0.95s)
		var rise_u := clampf(t / 0.95, 0.0, 1.0)
		var beam_f := lerpf(146.8, 880.0, rise_u * rise_u)
		beam_phase += TAU * beam_f / float(SAMPLE_RATE)
		var beam := sin(beam_phase) * 0.22 * _env_adsr(t, 1.15, 0.10, 0.10, 0.90, 0.25)
		# Massive cosmic detonation at t=0.85s
		var boom := 0.0
		var roar := 0.0
		if t >= 0.85:
			var bt := t - 0.85
			boom = sin(TAU * (50.0 + 95.0 * exp(-bt * 8.0)) * bt) * exp(-bt * 2.2) * 0.65
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.12)
			roar = lp * exp(-bt * 1.8) * 0.72
		var global_env := _env_adsr(t, dur, 0.18, 0.20, 0.88, 0.60)
		out[i] = (choir * 0.65 + beam) * global_env + boom + roar
	return _make_wav(out)


func _gen_astra_pashupatastra() -> AudioStreamWAV:
	var dur: float = 1.75
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_pashupatastra")
	var lp: float = 0.0
	var p1: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var f := lerpf(65.0, 130.0, sin(PI * u))
		p1 += TAU * f / float(SAMPLE_RATE)
		var vortex := sin(p1) * 0.45 + sin(p1 * 1.498) * 0.30
		var bell := (sin(TAU * 440.0 * t) * 0.20 + sin(TAU * 660.0 * t) * 0.14 + sin(TAU * 1100.0 * t) * 0.09) * exp(-t * 2.8)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.10 + 0.12 * sin(PI * u))
		var env := _env_adsr(t, dur, 0.12, 0.2, 0.80, 0.55)
		out[i] = (vortex * 0.6 + lp * 0.55) * env + bell
	return _make_wav(out)


func _gen_astra_narayanastra() -> AudioStreamWAV:
	var dur: float = 1.80
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_narayanastra")
	var lp: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		# Radiant celestial chord
		var chord := (
			sin(TAU * 261.63 * t) * 0.18
			+ sin(TAU * 329.63 * t) * 0.16
			+ sin(TAU * 392.00 * t) * 0.16
			+ sin(TAU * 523.25 * t) * 0.14
		) * _env_adsr(t, dur, 0.08, 0.3, 0.55, 0.65)
		# Rapid volley shimmer ticks simulating hundreds of divine arrows
		var tick_phase := fmod(t * 14.0, 1.0)
		var volley := 0.0
		if t > 0.15 and t < 1.35:
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
			volley = lp * exp(-tick_phase * 9.0) * 0.55
		out[i] = chord + volley
	return _make_wav(out)


func _gen_astra_vajrastra() -> AudioStreamWAV:
	var dur: float = 1.30
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("astra_vajrastra")
	var lp: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		# Diamond shatter burst
		var burst := w * exp(-t * 32.0) * 0.85
		# Sub-bass punch
		var sub := sin(TAU * (46.0 + 130.0 * exp(-t * 14.0)) * t) * exp(-t * 3.8) * 0.65
		# Bright crystalline harmonic tail
		var crystal := (sin(TAU * 1318.5 * t) * 0.18 + sin(TAU * 1760.0 * t) * 0.12) * exp(-t * 5.0)
		lp = lerpf(lp, w, 0.16)
		var tail := lp * exp(-t * 3.5) * 0.42
		out[i] = burst + sub + crystal + tail
	return _make_wav(out)


func _gen_ui_click() -> AudioStreamWAV:
	var dur: float = 0.12
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var s := (sin(TAU * 980.0 * t) * 0.5 + sin(TAU * 1960.0 * t) * 0.3) * exp(-t * 42.0)
		out[i] = s * 0.65
	return _make_wav(out)


func _gen_ui_hover() -> AudioStreamWAV:
	var dur: float = 0.08
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var s := sin(TAU * 1240.0 * t) * exp(-t * 48.0) * 0.32
		out[i] = s
	return _make_wav(out)


func _gen_ui_select() -> AudioStreamWAV:
	var dur: float = 0.26
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var bell := (
			sin(TAU * 660.0 * t) * 0.40
			+ sin(TAU * 990.0 * t) * 0.28
			+ sin(TAU * 1320.0 * t) * 0.18
		) * exp(-t * 11.5)
		out[i] = bell * 0.72
	return _make_wav(out)


## Synthesizes the iconic Mahabharata Shankha (conch shell horn) using brassy formant harmonics.
func _synthesize_conch_samples(dur: float, f_start: float, f_peak: float, f_end: float, seed_name: String) -> PackedFloat32Array:
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for(seed_name)
	var phase: float = 0.0
	var breath_lp: float = 0.0

	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := t / dur
		var freq: float
		if u < 0.22:
			freq = lerpf(f_start, f_peak, u / 0.22)
		elif u < 0.75:
			freq = f_peak + sin(TAU * 4.8 * t) * 4.0
		else:
			freq = lerpf(f_peak, f_end, (u - 0.75) / 0.25)

		phase += TAU * freq / float(SAMPLE_RATE)
		# Formant-weighted conch harmonics (warm nasal brass cavity resonance)
		var horn := (
			sin(phase) * 0.44
			+ sin(phase * 2.0) * 0.34
			+ sin(phase * 3.0) * 0.24
			+ sin(phase * 4.0) * 0.15
			+ sin(phase * 5.0) * 0.09
			+ sin(phase * 6.0) * 0.05
		)
		# Breath turbulence
		breath_lp = lerpf(breath_lp, rng.randf_range(-1.0, 1.0), 0.14)
		var env := _env_adsr(t, dur, 0.20, 0.18, 0.85, 0.45)
		out[i] = (horn * 0.68 + breath_lp * 0.14) * env
	return out


func _gen_conch_start() -> AudioStreamWAV:
	return _make_wav(_synthesize_conch_samples(1.90, 215.0, 246.94, 242.0, "conch_start"))


func _gen_conch_victory() -> AudioStreamWAV:
	var a := _synthesize_conch_samples(0.95, 220.0, 261.63, 261.63, "conch_victory_a")
	var b := _synthesize_conch_samples(1.45, 261.63, 329.63, 326.0, "conch_victory_b")
	var total := PackedFloat32Array()
	total.resize(a.size() + b.size() - int(0.18 * SAMPLE_RATE))
	for i in range(a.size()):
		total[i] += a[i]
	var offset := a.size() - int(0.18 * SAMPLE_RATE)
	for i in range(b.size()):
		total[offset + i] += b[i]
	return _make_wav(total)


func _gen_conch_defeat() -> AudioStreamWAV:
	return _make_wav(_synthesize_conch_samples(2.20, 233.08, 220.0, 164.81, "conch_defeat"))


func _generate_ambient_wind() -> AudioStreamWAV:
	var dur: float = 4.0
	var n: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng_for("ambient_wind")
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var w := rng.randf_range(-1.0, 1.0)
		var gust := 0.55 + 0.45 * sin(TAU * 0.25 * t)
		lp1 = lerpf(lp1, w, 0.02 + 0.03 * gust)
		lp2 = lerpf(lp2, lp1, 0.06)
		# Gentle crossfade at loop boundaries for seamless looping
		var edge := 1.0
		if t < 0.25:
			edge = t / 0.25
		elif t > dur - 0.25:
			edge = (dur - t) / 0.25
		out[i] = (lp2 * 0.9 + lp1 * 0.25) * gust * edge * 0.65
	return _make_wav(out, true)
