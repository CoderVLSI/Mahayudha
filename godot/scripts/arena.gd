extends Node3D
## Main Kurukshetra 3D archery battlefield scene controller.
## Builds the environment (with Blender .glb props and procedural fallbacks),
## spawns Player & Opponent archers, drives the 5:00 timer, camera shake/orbit,
## VFX sky mood hooks, NetworkClient multiplayer sync, and HUD integration.

const ArcherScript = preload("res://scripts/archer.gd")

const MATCH_TIME_SECONDS: float = 300.0
const PLAYER_SPAWN: Vector3 = Vector3(-12.0, 0.0, 11.0)
const OPPONENT_SPAWN: Vector3 = Vector3(12.0, 0.0, -11.0)

var player_archer: Node3D = null
var opponent_archer: Node3D = null
var hud: Node = null
var vfx_spawner: Node = null
var projectile_root: Node3D = null
var camera_rig: Node3D = null
var camera: Camera3D = null
var world_env: WorldEnvironment = null
var sky_material: Material = null
var sun_light: DirectionalLight3D = null

var time_remaining: float = MATCH_TIME_SECONDS
var match_active: bool = false
var match_ended: bool = false
var is_paused: bool = false
var _low_time_voice_played: bool = false
var _rematch_asked: bool = false
var _war := {}  # the battle of the eighteen days being fought, if any (see WarDays)
var _cues := []
var _call := ""  # an astra the foe is about to call

# Camera & crosshair feel
var _cam_shake: float = 0.0
var camera_yaw_offset: float = 0.0
var _touch_drag := Vector2.ZERO  # since the last frame
var _astra_aim: AstraAim
var _felt_full_draw := false
var camera_pitch_offset: float = 0.0
var _aim_idle_timer: float = 2.0
var _cam_orbit_time: float = 0.0
var _crosshair_tint: Color = Color(0.95, 0.78, 0.32)
var _crosshair_tint_timer: float = 0.0
var _sky_mood_timer: float = 0.0
var _sky_mood_duration: float = 1.0
var _sky_mood_tint: Color = Color.WHITE
var _base_sun_color: Color = Color(1.0, 0.88, 0.72)
var _base_sun_energy: float = 1.15
var _base_ambient_energy: float = 0.34

# Built-in fallback overlay if hud.tscn is not yet available
var _fallback_overlay: CanvasLayer = null
var _fallback_status_label: Label = null


func _ready() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and gs.has_method("reset_match_state"):
		gs.reset_match_state()
	_war = get_node("/root/Campaign").battle()
	time_remaining = float(_war.get("time", gs.get("match_duration"))) if gs else MATCH_TIME_SECONDS

	projectile_root = Node3D.new()
	projectile_root.name = "Projectiles"
	add_child(projectile_root)

	_setup_environment()
	_setup_vfx_spawner()
	_setup_battlefield_ground()
	_setup_battlefield_props()
	_setup_camera()
	_spawn_archers()
	if not _war.is_empty():
		_apply_war()
	get_node("/root/AudioManager").play_music("" if _war.is_empty() else "war")
	_setup_hud()
	if player_archer is MahayudhaArcher and camera:
		AstraFX.warm_up(camera, player_archer.equipped_astras + opponent_archer.equipped_astras)
	_connect_network_signals()

	# Start the battle with Shankha conch call, followed by Sudha narrator cue
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("conch_start", 1.0, 0.0)
	if audio and audio.has_method("play_narrator"):
		get_tree().create_timer(1.1).timeout.connect(func():
			if is_instance_valid(self) and match_active and not match_ended:
				var a := get_node_or_null("/root/AudioManager")
				if a and a.has_method("play_narrator"):
					a.play_narrator("battle_start")
		)

	# The arena keeps running while paused so it can un-pause; the battle does not.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in [player_archer, opponent_archer, projectile_root, vfx_spawner]:
		if n:
			n.process_mode = Node.PROCESS_MODE_PAUSABLE
	_set_combat_input(true)
	if hud and hud.has_method("show_feedback"):
		var hint := _intro_hint(hud.is_touch_mode())
		hud.show_feedback(hint if _war.is_empty() else String(_war["goal"]).to_upper() + "\n" + hint, Color(0.97, 0.92, 0.8), 4.5)

	match_active = true
	match_ended = false
	if player_archer:
		player_archer.match_active = true
	if opponent_archer:
		opponent_archer.match_active = true


func _intro_hint(touch: bool) -> String:
	if touch:
		return "HOLD FIRE TO DRAW  -  RELEASE ON THE FLASH FOR A PERFECT SHOT\nTAP AN ASTRA TO CAST  -  HOLD AND SLIDE TO AIM IT"
	return "MOUSE TO AIM  -  HOLD LEFT BUTTON, RELEASE ON THE FLASH\n1 - 5 TAP TO CAST AN ASTRA  -  HOLD TO AIM IT"


func _stats_line() -> String:
	var st: Dictionary = player_archer.stats
	return "Arrows %d   Accuracy %d%%   Headshots %d\nPerfect shots %d   Evades %d   Damage %d" % [st["fired"], int(round(100.0 * st["hit"] / maxf(1.0, st["fired"]))), st["headshots"], st["perfect"], st["evaded"], int(st["damage"])]


## Combat captures the mouse on desktop; on touch it stops fingers from faking
## mouse clicks (which used to fire the bow whenever the joystick was touched).
func _set_combat_input(active: bool) -> void:
	if hud and hud.has_method("is_touch_mode") and hud.is_touch_mode():
		Input.emulate_mouse_from_touch = not active
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE
	if not active:
		if hud and hud.has_method("release_all_touches"):
			hud.release_all_touches()
		if is_instance_valid(player_archer):
			player_archer.set_fire_held(false)
			if player_archer is MahayudhaArcher:
				player_archer.cancel_astra_aim()


func _exit_tree() -> void:
	get_node("/root/AudioManager").set_heartbeat(false)
	if get_tree():
		get_tree().paused = false
	Input.emulate_mouse_from_touch = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if match_active and not is_paused and DisplayServer.get_name() != "headless":
			_toggle_pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_toggle_pause()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and match_active and not is_paused and not (hud and hud.has_method("is_touch_mode") and hud.is_touch_mode()):
		# Slower while drawing for precise shots.
		var sens: float = 0.55 if player_archer and player_archer.is_drawing else 0.8
		_on_aim_dragged_2d(event.relative * sens * _aim_speed())


func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_shader_path := "res://shaders/kurukshetra_sky.gdshader"
	if ResourceLoader.exists(sky_shader_path):
		var sh := load(sky_shader_path) as Shader
		if sh:
			var smat := ShaderMaterial.new()
			smat.shader = sh
			smat.set_shader_parameter("panorama", load("res://assets/textures/sky/sky_battlefield.jpg"))
			sky_material = smat
			sky.sky_material = smat
	if sky_material == null:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color(0.20, 0.31, 0.48)
		psky.sky_horizon_color = Color(0.76, 0.56, 0.38)
		psky.ground_bottom_color = Color(0.24, 0.19, 0.13)
		psky.ground_horizon_color = Color(0.56, 0.44, 0.31)
		psky.sun_angle_max = 18.0
		sky_material = psky
		sky.sky_material = psky

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Cool slate-blue shadow fill so golden sunlight creates dramatic depth
	env.ambient_light_color = Color(0.42, 0.48, 0.58)
	env.ambient_light_energy = _base_ambient_energy
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.56, 0.47)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_strength = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.35
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "KurukshetraSun"
	sun_light.light_color = _base_sun_color
	sun_light.light_energy = _base_sun_energy
	sun_light.rotation_degrees = Vector3(-30.0, 42.0, 0.0)
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS  # phones
	sun_light.shadow_opacity = 0.72
	sun_light.directional_shadow_max_distance = 60.0
	add_child(sun_light)
	_aim_sky()


## Put the photographed sunset under the real sun.
func _aim_sky() -> void:
	if sky_material is ShaderMaterial:
		var to_sun := sun_light.basis.z
		(sky_material as ShaderMaterial).set_shader_parameter("sun_dir", to_sun)
		(sky_material as ShaderMaterial).set_shader_parameter("panorama_turn", 0.5999 - (atan2(to_sun.x, -to_sun.z) / TAU + 0.5))


func _setup_battlefield_ground() -> void:
	# Wide textured Kurukshetra plain (ochre earth blended with olive dry grass)
	var ground_body := StaticBody3D.new()
	ground_body.name = "Ground"
	ground_body.collision_layer = 4
	ground_body.collision_mask = 0

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(260.0, 1.0, 260.0)
	col.shape = box_shape
	col.position = Vector3(0, -0.5, 0)
	ground_body.add_child(col)

	var plain := MeshInstance3D.new()
	var plane_mesh := PlaneMesh.new()
	plane_mesh.size = Vector2(300.0, 300.0)
	plain.mesh = plane_mesh
	plain.material_override = Battlefield.ground_material(_clearing())
	ground_body.add_child(plain)
	add_child(ground_body)

	# Ceremonial worn bronze arena combat ring (muted so it doesn't bloom white)
	var ring := MeshInstance3D.new()
	var tmesh := TorusMesh.new()
	tmesh.inner_radius = 33.8
	tmesh.outer_radius = 34.45
	ring.mesh = tmesh
	ring.position = Vector3(0, 0.0, 0)
	ring.scale.y = 0.16
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.56, 0.42, 0.18)
	rmat.metallic = 0.1
	rmat.roughness = 0.95
	rmat.metallic_specular = 0.1
	rmat.emission_enabled = true
	rmat.emission = Color(0.42, 0.30, 0.10)
	rmat.emission_energy_multiplier = 0.15
	ring.material_override = rmat
	add_child(ring)

	add_child(Battlefield.mountains())


## Bare trampled earth inside this radius.
func _clearing() -> float:
	return 7.0


func _setup_battlefield_props() -> void:
	var props_root := Node3D.new()
	props_root.name = "BattlefieldProps"
	add_child(props_root)

	# Placement ring around the combat plain: [model_name, pos, rot_y_deg, scale]
	var placements: Array = [
		["kurukshetra_palace", Vector3(0.0, 0.0, -78.0), 0.0, 2.0],
		["war_tent_blue", Vector3(-38.0, 0.0, 32.0), 35.0, 1.3],
		["war_tent_blue", Vector3(-44.0, 0.0, 16.0), 65.0, 1.2],
		["war_tent_red", Vector3(38.0, 0.0, -32.0), -145.0, 1.3],
		["war_tent_red", Vector3(44.0, 0.0, -16.0), -115.0, 1.2],
		["royal_chariot", Vector3(-28.0, 0.0, -14.0), 205.0, 1.0],
		["royal_chariot", Vector3(29.0, 0.0, 15.0), 30.0, 1.0],
		# What lies about in the two camps
		["armoury_stand", Vector3(-34.5, 0.0, 25.5), -128.0, 1.0],
		["war_quiver", Vector3(-33.6, 0.27, 26.9), -100.0, 1.0],
		["coal_brazier", Vector3(-33.0, 0.0, 29.5), 0.0, 1.35],
		["coal_brazier", Vector3(-39.5, 0.0, 21.5), 70.0, 1.35],
		["archery_target", Vector3(-37.5, 0.0, 9.5), -75.0, 1.1],
		["nagara", Vector3(-30.0, 0.0, 31.5), 20.0, 1.3],
		["armoury_stand", Vector3(34.5, 0.0, -25.5), 52.0, 1.0],
		["war_quiver", Vector3(33.6, 0.27, -26.9), 80.0, 1.0],
		["coal_brazier", Vector3(33.0, 0.0, -29.5), 0.0, 1.35],
		["coal_brazier", Vector3(39.5, 0.0, -21.5), 70.0, 1.35],
		["archery_target", Vector3(37.5, 0.0, -9.5), 105.0, 1.1],
		["nagara", Vector3(30.0, 0.0, -31.5), 200.0, 1.3],
		["banyan_tree", Vector3(-46.0, 0.0, -28.0), 12.0, 1.4],
		["banyan_tree", Vector3(48.0, 0.0, 26.0), -40.0, 1.35],
		["banner_blue", Vector3(-26.0, 0.0, 24.0), 20.0, 1.2],
		["banner_blue", Vector3(-20.0, 0.0, 29.0), 10.0, 1.1],
		["banner_red", Vector3(26.0, 0.0, -24.0), -160.0, 1.2],
		["banner_red", Vector3(20.0, 0.0, -29.0), -170.0, 1.1],
		["env_rock_b", Vector3(-37.0, -0.3, 0.0), 40.0, 0.8],
		["env_rock_a", Vector3(-35.0, -0.1, 5.5), 10.0, 1.2],
		["env_rock_b", Vector3(38.0, -0.3, 2.0), 110.0, 0.9],
		["env_rock_a", Vector3(-6.0, -0.1, -41.0), 75.0, 1.7],
		["env_rock_a", Vector3(8.0, -0.1, 42.0), 15.0, 1.5],
		["env_rock_b", Vector3(-58.0, -1.0, -48.0), 200.0, 2.2],
		["env_rock_b", Vector3(56.0, -1.0, 48.0), 30.0, 2.0],
		["env_rock_c", Vector3(-14.0, 0.0, 33.0), 0.0, 1.3],
		["env_rock_c", Vector3(17.0, 0.0, -36.0), 90.0, 1.4],
		["env_rock_c", Vector3(33.0, 0.0, 9.0), 200.0, 1.2],
		["env_rock_c", Vector3(-31.0, 0.0, -6.0), 300.0, 1.1],
		["env_dead_tree", Vector3(-24.0, 0.0, -34.0), 25.0, 0.13],
		["env_dead_tree", Vector3(30.0, 0.0, 34.0), -50.0, 0.12],
	]

	for entry in placements:
		var model_name: String = str(entry[0])
		var pos: Vector3 = entry[1]
		var rot_y: float = float(entry[2])
		var scl: float = float(entry[3])
		var prop_node := _instantiate_prop(model_name)
		prop_node.position = pos
		prop_node.rotation_degrees.y = rot_y
		prop_node.scale = Vector3(scl, scl, scl)
		props_root.add_child(prop_node)
		Battlefield.dress(prop_node)
		if model_name == "coal_brazier":
			AstraFX._flame(prop_node, Vector3(0, 0.98, 0), Vector2(0.75, 0.95), AstraFX.EMBER, AstraFX.FIRE, {"speed": 1.5, "density": 0.55})

	props_root.add_child(WarCamp.behind(WarField.BLUE, true))
	props_root.add_child(WarCamp.behind(-WarField.BLUE, false))

	for h in [["war_horse_white", Vector3(-35.5, 0.0, 35.0), -140.0], ["war_horse_bay", Vector3(35.5, 0.0, -35.0), 40.0]]:
		var horse := WarBeast.new().setup(h[0])
		horse.position = h[1]
		horse.rotation_degrees.y = h[2]
		props_root.add_child(horse)

	# Dark billowing smoke plumes over distant burning chariots
	if vfx_spawner and vfx_spawner.has_method("spawn_smoke_plume"):
		vfx_spawner.spawn_smoke_plume(props_root, Vector3(-28.0, 0.8, -14.0), true, 300.0, 1.15)
		vfx_spawner.spawn_smoke_plume(props_root, Vector3(29.0, 0.8, 15.0), true, 300.0, 1.05)

	props_root.add_child(Battlefield.grass(1500, _clearing(), 62.0))
	props_root.add_child(Battlefield.planted_arrows("arjuna", 14, 5.0, 30.0, 4))
	props_root.add_child(Battlefield.planted_arrows("karna", 14, 5.0, 30.0, 9))


func _instantiate_prop(model_name: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_name
	if WarGear.PROPS.has(model_name):
		return WarGear.prop(model_name)
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			if inst:
				return inst

	# Graceful procedural fallback props so the scene ALWAYS looks epic
	var root := Node3D.new()
	root.name = "Fallback_%s" % model_name
	var mesh_inst := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.85

	if model_name.begins_with("war_tent"):
		var cone := CylinderMesh.new()
		cone.top_radius = 0.25
		cone.bottom_radius = 4.2
		cone.height = 5.4
		mesh_inst.mesh = cone
		mesh_inst.position = Vector3(0, 2.7, 0)
		mat.albedo_color = Color(0.68, 0.14, 0.14) if "red" in model_name else Color(0.16, 0.30, 0.66)
	elif model_name.begins_with("banner"):
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.1
		pm.height = 7.0
		pole.mesh = pm
		pole.position = Vector3(0, 3.5, 0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.84, 0.66, 0.24)
		pmat.metallic = 0.7
		pole.material_override = pmat
		root.add_child(pole)
		var flag := BoxMesh.new()
		flag.size = Vector3(2.2, 1.3, 0.08)
		mesh_inst.mesh = flag
		mesh_inst.position = Vector3(1.1, 6.0, 0)
		mat.albedo_color = Color(0.76, 0.14, 0.14) if "red" in model_name else Color(0.18, 0.36, 0.78)
	elif model_name == "kurukshetra_palace":
		var box := BoxMesh.new()
		box.size = Vector3(22.0, 12.0, 8.0)
		mesh_inst.mesh = box
		mesh_inst.position = Vector3(0, 6.0, 0)
		mat.albedo_color = Color(0.68, 0.48, 0.32)
	elif model_name == "banyan_tree":
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.6
		tm.bottom_radius = 1.0
		tm.height = 5.0
		trunk.mesh = tm
		trunk.position = Vector3(0, 2.5, 0)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.36, 0.24, 0.14)
		trunk.material_override = tmat
		root.add_child(trunk)
		var canopy := SphereMesh.new()
		canopy.radius = 4.2
		canopy.height = 4.6
		mesh_inst.mesh = canopy
		mesh_inst.position = Vector3(0, 6.2, 0)
		mat.albedo_color = Color(0.22, 0.42, 0.20)
	elif model_name == "battle_chariot":
		var cart := BoxMesh.new()
		cart.size = Vector3(2.4, 1.4, 3.2)
		mesh_inst.mesh = cart
		mesh_inst.position = Vector3(0, 1.3, 0)
		mat.albedo_color = Color(0.52, 0.32, 0.14)
	else:
		var rock := SphereMesh.new()
		rock.radius = 1.6
		rock.height = 1.8
		mesh_inst.mesh = rock
		mesh_inst.position = Vector3(0, 0.65, 0)
		mat.albedo_color = Color(0.48, 0.40, 0.32)

	mesh_inst.material_override = mat
	root.add_child(mesh_inst)
	return root


func _setup_vfx_spawner() -> void:
	var vfx_path := "res://scripts/vfx_spawner.gd"
	if ResourceLoader.exists(vfx_path):
		var script := load(vfx_path) as Script
		if script:
			vfx_spawner = script.new()
			vfx_spawner.name = "VFXSpawner"
			add_child(vfx_spawner)
			if vfx_spawner.has_signal("sky_mood_requested"):
				vfx_spawner.sky_mood_requested.connect(_on_sky_mood_requested)


func _setup_camera() -> void:
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)

	camera = Camera3D.new()
	camera.name = "BattleCamera"
	camera.fov = 56.0
	camera.near = 0.2
	camera.far = 350.0
	camera.current = true
	camera_rig.add_child(camera)


func _spawn_archers() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var player_char_id: String = str(gs.get("selected_player_char")) if gs else "arjuna"
	var opp_char_id: String = str(gs.get("selected_opponent_char")) if gs else "bhishmacharya"
	var player_astras: Array = gs.get("selected_astras") if gs else ["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"]
	var p_name: String = str(gs.get("player_name")) if gs else "Arjuna"
	var o_name: String = str(gs.get("opponent_name")) if gs else "Bhishmacharya"
	var is_mp: bool = (str(gs.get("game_mode")) == "multiplayer") if gs else false
	var is_host: bool = bool(gs.get("is_multiplayer_host")) if gs else true

	var opp_astras: Array = ["agneyastra", "varunastra", "nagastra", "indrastra", "brahmastra"]
	if gs and gs.HERO_ASTRAS.has(opp_char_id):
		opp_astras = gs.HERO_ASTRAS[opp_char_id]

	if not _war.is_empty():
		player_char_id = _war["hero"]
		opp_char_id = _war["foe"]
		player_astras = get_node("/root/Campaign").astras
		opp_astras = _war.get("foe_astras", gs.HERO_ASTRAS[opp_char_id])
		p_name = WarDays.NAMES[player_char_id]
		o_name = WarDays.NAMES[opp_char_id]

	player_archer = ArcherScript.new()
	player_archer.name = "PlayerArcher"
	player_archer.configure(player_char_id, p_name, true, false, false, player_astras, gs)
	player_archer.projectile_parent = projectile_root
	player_archer.vfx_spawner = vfx_spawner
	player_archer.camera_node = camera
	add_child(player_archer)
	player_archer.global_position = PLAYER_SPAWN if is_host else OPPONENT_SPAWN

	opponent_archer = ArcherScript.new()
	opponent_archer.name = "OpponentArcher"
	opponent_archer.configure(opp_char_id, o_name, false, not is_mp, is_mp, opp_astras, gs)
	opponent_archer.projectile_parent = projectile_root
	opponent_archer.vfx_spawner = vfx_spawner
	add_child(opponent_archer)
	opponent_archer.global_position = OPPONENT_SPAWN if is_host else PLAYER_SPAWN

	player_archer.opponent_node = opponent_archer
	opponent_archer.opponent_node = player_archer

	var gs_level: int = get_node("/root/GameState").difficulty
	opponent_archer.ai_skill = [0.05, 0.45, 0.9][clampi(gs_level, 0, 2)]
	opponent_archer._ai_astra_delay = lerpf(7.0, 3.0, opponent_archer.ai_skill)
	# Each hero's own chariot waits behind them, off the line of fire.
	for pair in [[player_archer, 0.30], [opponent_archer, 0.30]]:
		if not _war.is_empty() and _board(pair[0]):
			continue
		var home: Vector3 = pair[0].global_position
		_park_chariot(pair[0].character_id, home.normalized().rotated(Vector3.UP, pair[1]) * 26.0)

	player_archer.stats_changed.connect(_on_player_stats_changed)
	opponent_archer.stats_changed.connect(_on_opponent_stats_changed)
	player_archer.astra_cooldown_changed.connect(_on_player_astra_cooldown)
	player_archer.astra_cast.connect(_on_any_astra_cast)
	opponent_archer.astra_cast.connect(_on_any_astra_cast)
	player_archer.fired_arrow.connect(_on_player_fired_arrow)
	player_archer.took_damage.connect(_on_player_took_damage)
	player_archer.perfect_shot.connect(func(_a: Node) -> void: _feedback("PERFECT!", Color(1.0, 0.93, 0.55)))
	player_archer.draw_state_changed.connect(func(_on: bool, ratio: float) -> void:
		if ratio >= 1.0 and not _felt_full_draw:
			_buzz(18, 0.45)  # let go now
		_felt_full_draw = ratio >= 1.0)
	player_archer.evaded.connect(func(_a: Node) -> void: _feedback("EVADED  +ENERGY", Color(0.55, 0.9, 1.0)))
	opponent_archer.evaded.connect(func(_a: Node) -> void: _feedback("DODGED", Color(0.85, 0.85, 0.9)))
	opponent_archer.took_damage.connect(_on_opponent_took_damage)
	player_archer.defeated.connect(_on_archer_defeated)
	opponent_archer.defeated.connect(_on_archer_defeated)


## A battle of the eighteen days: its light, its armies, and how the foe fights.
func _apply_war() -> void:
	WarField.light(self, _war["light"])
	for army: Node3D in WarField.armies(self, 110):
		army.get_node("Men").free()
	# They fight all round the two, and between them; near the maces a ring is left free.
	var mace := opponent_archer is MaceFighter
	var keep := [[player_archer.global_position, 5.0], [opponent_archer.global_position, 5.0]]
	if _war.get("peace", false):  # the war is over, and only its dead are left
		WarField.fallen(self, 34, keep)
	else:
		_fill_field(keep, mace)
	opponent_archer.max_hp *= float(_war["hp"])
	opponent_archer.hp = opponent_archer.max_hp
	opponent_archer.ai_skill = get_node("/root/Campaign").foe_skill()
	var might: float = get_node("/root/Campaign").foe_might()
	if opponent_archer is MaceFighter:
		opponent_archer.power *= might
	else:
		opponent_archer.might = might
		opponent_archer._ai_astra_delay = lerpf(9.0, 3.0, opponent_archer.ai_skill)
	# Most of these men live to fight another day.
	opponent_archer.yields = not _war.get("falls", false)
	player_archer.yields = _war["hero"] != "abhimanyu"
	_cues = (_war["cues"] as Array).duplicate()


var _brawls: Array = []
var _din := 0.0


func _fill_field(keep: Array, mace: bool) -> void:
	_brawls = [WarField.melee(self, 62, 17.0 if mace else 31.5, 43.0, keep, 0.0)]
	if not mace:
		_brawls.append(WarField.melee(self, 24, 9.0, 30.0, keep, 0.0))


## What is said and done when the foe weakens.
func _run_cues() -> void:
	if not _cues.is_empty() and opponent_archer.hp > 0.0 and opponent_archer.hp <= opponent_archer.max_hp * float(_cues[0][0]):
		var c: Array = _cues.pop_front()
		if hud:
			hud.show_feedback(c[1], Color(1.0, 0.86, 0.5), 2.8)
		if "PRESSES THE CHARIOT" in String(c[1]) and player_archer.mount:
			player_archer.mount.press()
		if c[2] == "slow":
			opponent_archer.ai_skill = 0.0
			opponent_archer.move_speed *= 0.35
			if opponent_archer.mount:
				opponent_archer.mount.stuck = opponent_archer.character_id == "karna"
		else:
			_call = c[2]
	if not _call.is_empty():
		var slot: int = opponent_archer.equipped_astras.find(_call)
		if slot < 0:
			_call = ""
			return
		opponent_archer.energy = opponent_archer.max_energy
		opponent_archer.astra_cooldowns[slot] = 0.0
		if opponent_archer.trigger_astra(slot):
			_call = ""


## In the war the archers fight from their chariots, as the epic tells it.
func _board(who: Node3D) -> bool:
	if _war.get("on_foot", []).has(who.character_id):
		return true  # nor does it wait for him
	var c := WarChariot.new()
	if not c.setup(who.character_id):
		c.free()
		return false
	add_child(c)
	var to := -who.global_position
	who.board(c, _war.get("drivers", {}).get(who.character_id, CHARIOTEERS.get(who.character_id, "sanjaya")), atan2(to.x, to.z) + 1.1)
	return true


const CHARIOTEERS := {"arjuna": "krishna"}


func _park_chariot(hero: String, at: Vector3) -> void:
	var c := WarChariot.new()
	if not c.setup(hero):
		c.free()
		return
	add_child(c)
	c.position = at
	# Three-quarter view towards the middle of the field, so crest and horses both read.
	c.rotation.y = atan2(-at.x, -at.z) + 0.75
	c.add_to_group("chariots")


func _setup_hud() -> void:
	var hud_path := "res://scenes/hud.tscn"
	if ResourceLoader.exists(hud_path):
		var packed := load(hud_path) as PackedScene
		if packed:
			hud = packed.instantiate()
			add_child(hud)
			_bind_hud()
			return

	# Minimal fallback HUD so arena stays playable even standalone
	_fallback_overlay = CanvasLayer.new()
	_fallback_status_label = Label.new()
	_fallback_status_label.position = Vector2(24, 24)
	_fallback_status_label.add_theme_font_size_override("font_size", 22)
	_fallback_overlay.add_child(_fallback_status_label)
	add_child(_fallback_overlay)


func _bind_hud() -> void:
	if not hud:
		return
	if hud.has_method("setup_match"):
		hud.setup_match(
			player_archer.character_id,
			opponent_archer.character_id,
			player_archer.equipped_astras,
			player_archer.display_name,
			opponent_archer.display_name
		)
	if hud.has_signal("rematch_requested"):
		hud.rematch_requested.connect(_on_rematch_requested)
	if hud.has_signal("menu_requested"):
		hud.menu_requested.connect(_on_menu_requested)
	if player_archer is MahayudhaArcher:
		hud.astra_button_down.connect(func(slot: int): if player_archer: player_archer.begin_astra_aim(slot))
		hud.astra_button_up.connect(func(cancelled: bool):
			if not player_archer:
				return
			if cancelled:
				player_archer.cancel_astra_aim()
			else:
				player_archer.release_astra_aim())
		player_archer.astra_refused.connect(func(slot: int, why: String):
			hud.refuse_astra(slot)
			_feedback(why, Color(1.0, 0.55, 0.42))
			_buzz(20, 0.3))
	if hud.has_signal("fire_pressed"):
		hud.fire_pressed.connect(func(): if player_archer: player_archer.set_fire_held(true))
	if hud.has_signal("fire_released"):
		hud.fire_released.connect(func(): if player_archer: player_archer.set_fire_held(false))
	if hud.has_signal("pause_pressed"):
		hud.pause_pressed.connect(_toggle_pause)
	if hud.has_signal("touch_detected"):
		hud.touch_detected.connect(func(): _set_combat_input(match_active and not is_paused))
	if hud.has_signal("reload_pressed"):
		hud.reload_pressed.connect(func(): if player_archer: player_archer.trigger_reload())
	if hud.has_signal("dodge_pressed"):
		hud.dodge_pressed.connect(func(): if player_archer: player_archer.trigger_dodge())
	if hud.has_signal("jump_pressed"):
		hud.jump_pressed.connect(func(): if player_archer: player_archer.trigger_jump())
	if hud.has_signal("move_input_changed"):
		hud.move_input_changed.connect(func(dir: Vector2): if player_archer: player_archer.set_touch_move(dir))
	if hud.has_signal("aim_dragged_2d"):
		hud.aim_dragged_2d.connect(func(drag: Vector2): _touch_drag += drag)
	elif hud.has_signal("aim_dragged"):
		hud.aim_dragged.connect(func(dx: float): _on_aim_dragged_2d(Vector2(dx, 0.0)))

	# Push initial state
	_on_player_stats_changed(player_archer.hp, player_archer.max_hp, player_archer.energy, player_archer.max_energy, player_archer.quiver, player_archer.max_quiver)
	_on_opponent_stats_changed(opponent_archer.hp, opponent_archer.max_hp, opponent_archer.energy, opponent_archer.max_energy, opponent_archer.quiver, opponent_archer.max_quiver)
	if hud.has_method("update_timer"):
		hud.update_timer(time_remaining)


func _connect_network_signals() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if not gs or str(gs.get("game_mode")) != "multiplayer":
		return
	var nc: Node = get_node_or_null("/root/NetworkClient")
	if not nc:
		return
	if nc.has_signal("opponent_state_received"):
		nc.opponent_state_received.connect(_on_remote_state)
	if nc.has_signal("opponent_fired"):
		nc.opponent_fired.connect(_on_remote_fired)
	if nc.has_signal("opponent_cast_astra"):
		nc.opponent_cast_astra.connect(_on_remote_cast_astra)
	if nc.has_signal("opponent_hit"):
		nc.opponent_hit.connect(_on_remote_hit)
	if nc.has_signal("opponent_disconnected"):
		nc.opponent_disconnected.connect(_on_remote_disconnected)
	if nc.has_signal("rematch_requested"):
		nc.rematch_requested.connect(_on_remote_rematch)
	if nc.has_signal("match_over_received"):
		nc.match_over_received.connect(_on_remote_match_over)


func _process(delta: float) -> void:
	_update_heartbeat()
	if Input.is_action_just_pressed("pause"):
		_toggle_pause()

	_apply_touch_drag(delta)
	_update_camera(delta)
	_update_crosshair_aim(delta)
	_update_astra_aim()
	_update_sky_mood(delta)
	if not _brawls.is_empty():
		_din -= delta
		if _din < 0.0:
			_din = WarField.din(get_node_or_null("/root/AudioManager"))
	for m: Node3D in _brawls:
		WarField.give_way(m.get_meta("paint"), [player_archer, opponent_archer])

	if match_active and not match_ended and not get_tree().paused:
		time_remaining = max(0.0, time_remaining - delta)
		if not _war.is_empty():
			_run_cues()
			if _war["rule"] == "sunset":
				WarField.light(self, _war["light"], "dusk", 1.0 - time_remaining / float(_war["time"]))
		if hud and hud.has_method("update_timer"):
			hud.update_timer(time_remaining)
		elif _fallback_status_label and player_archer and opponent_archer:
			_fallback_status_label.text = "%02d:%02d  |  %s: %.0f HP  vs  %s: %.0f HP" % [
				int(time_remaining) / 60, int(time_remaining) % 60,
				player_archer.display_name, player_archer.hp,
				opponent_archer.display_name, opponent_archer.hp,
			]
		if not _low_time_voice_played and time_remaining <= 30.0:
			_low_time_voice_played = true
			var audio := get_node_or_null("/root/AudioManager")
			if audio and audio.has_method("play_narrator"):
				audio.play_narrator("low_time")
		if time_remaining <= 0.0:
			_resolve_timeout_winner()


func _aim_speed() -> float:
	return get_node("/root/GameState").aim_speed


## Thumb aiming: slow slides are fine work, quick flicks swing wide, and the view drags a little on the foe.
func _apply_touch_drag(delta: float) -> void:
	if _touch_drag == Vector2.ZERO:
		return
	var px_per_sec: float = _touch_drag.length() / maxf(delta, 0.001)
	var gain: float = lerpf(0.6, 1.5, smoothstep(60.0, 1500.0, px_per_sec)) * _aim_speed()
	if player_archer is MahayudhaArcher and player_archer.aim_target != null:
		gain *= 0.65
	_on_aim_dragged_2d(_touch_drag * gain)
	_touch_drag = Vector2.ZERO


func _update_astra_aim() -> void:
	var slot: int = player_archer.aiming_slot if player_archer is MahayudhaArcher and match_active else -1
	# A quick tap casts without the marker flashing up.
	if slot < 0 or player_archer.aim_time < 0.14:
		if _astra_aim:
			_astra_aim.hide()
		return
	if _astra_aim == null:
		_astra_aim = AstraAim.new()
		add_child(_astra_aim)
	var id: String = player_archer.equipped_astras[slot]
	var ad: Dictionary = get_node("/root/GameState").get_astra(id)
	_astra_aim.show_aim(id, ad, player_archer.astra_aim(id), opponent_archer)
	_crosshair_tint = ad.get("color_primary", _crosshair_tint)
	_crosshair_tint_timer = 0.1
	_aim_idle_timer = 0.0


func _buzz(ms: int, strength: float) -> void:
	if get_node("/root/GameState").vibration and hud and hud.is_touch_mode():
		Input.vibrate_handheld(ms, strength)


func _on_aim_dragged_2d(drag: Vector2) -> void:
	camera_yaw_offset = clamp(camera_yaw_offset - drag.x * 0.0042, -0.78, 0.78)
	camera_pitch_offset = clamp(camera_pitch_offset - drag.y * 0.0034, -0.38, 0.42)
	_aim_idle_timer = 0.0
	if player_archer and player_archer.has_method("add_touch_aim_delta_2d"):
		player_archer.add_touch_aim_delta_2d(drag)


func _update_camera(delta: float) -> void:
	if not camera or not is_instance_valid(player_archer):
		return

	_cam_orbit_time += delta
	_aim_idle_timer += delta
	# Gentle soft re-center toward opponent only when user hasn't dragged recently
	var touch: bool = hud != null and hud.has_method("is_touch_mode") and hud.is_touch_mode()
	if touch and _aim_idle_timer > 2.2 and not player_archer.is_drawing:
		camera_yaw_offset = lerp(camera_yaw_offset, 0.0, clamp(1.1 * delta, 0.0, 1.0))
		camera_pitch_offset = lerp(camera_pitch_offset, 0.0, clamp(0.85 * delta, 0.0, 1.0))

	var back_dir: Vector3 = player_archer.global_transform.basis.z
	var look_target: Vector3 = player_archer.global_position + Vector3(0, 1.85, 0) - back_dir * 20.0

	if is_instance_valid(opponent_archer):
		var to_opp: Vector3 = opponent_archer.global_position - player_archer.global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.1:
			back_dir = -to_opp.normalized()
		look_target = opponent_archer.global_position + Vector3(0, 1.3, 0)

	# Rotate camera back vector by player yaw offset & compute forward aim direction
	var rotated_back: Vector3 = back_dir.rotated(Vector3.UP, camera_yaw_offset).normalized()
	var right_vec := Vector3(-rotated_back.z, 0.0, rotated_back.x)
	var sway: float = sin(_cam_orbit_time * 0.42) * 0.18
	var draw_zoom: float = player_archer.get_draw_ratio() if player_archer.has_method("get_draw_ratio") else 0.0
	var cam_dist: float = lerp(7.8, 6.2, draw_zoom)
	var shoulder := 1.45 + sway
	if player_archer.mount:
		cam_dist += 2.2
		shoulder = -1.9 + sway  # over the other shoulder, or the buttons hide the chariot
	var desired_pos: Vector3 = player_archer.global_position + rotated_back * cam_dist + right_vec * shoulder + Vector3(0, lerp(3.45, 2.75, draw_zoom), 0)

	camera.global_position = camera.global_position.lerp(desired_pos, clamp(8.5 * delta, 0.0, 1.0))

	# Aim target responds directly to yaw & pitch offsets so center crosshair steers smoothly
	# With no offset the crosshair rests on the opponent's chest; offsets steer around it.
	var rest: Vector3 = (look_target - camera.global_position).rotated(Vector3.UP, camera_yaw_offset)
	var side: Vector3 = rest.cross(Vector3.UP).normalized()
	var steered_look: Vector3 = camera.global_position + rest.rotated(side, camera_pitch_offset)

	# Camera shake decay
	if _cam_shake > 0.0:
		_cam_shake = max(0.0, _cam_shake - delta * 2.8)
		var shake_amt: float = _cam_shake * 0.35
		camera.global_position += Vector3(
			randf_range(-shake_amt, shake_amt),
			randf_range(-shake_amt, shake_amt),
			randf_range(-shake_amt, shake_amt)
		)

	camera.look_at(steered_look, Vector3.UP)


func _update_crosshair_aim(delta: float) -> void:
	if not camera or not is_instance_valid(player_archer):
		return

	if _crosshair_tint_timer > 0.0:
		_crosshair_tint_timer = max(0.0, _crosshair_tint_timer - delta)
		if _crosshair_tint_timer <= 0.0:
			_crosshair_tint = Color(0.95, 0.78, 0.32)

	var ray_origin: Vector3 = camera.global_position
	var ray_dir: Vector3 = (-camera.global_transform.basis.z).normalized()
	var reach: float = 65.0
	if is_instance_valid(opponent_archer):
		# Aim at the opponent's depth, so leading a runner puts the arrow where you point.
		reach = maxf(6.0, (opponent_archer.global_position - ray_origin).dot(ray_dir))
	var aim_point: Vector3 = ray_origin + ray_dir * reach
	var is_locked_on: bool = false

	# Intersect ground plane (y = 0) if aiming downward
	if ray_dir.y < -0.02:
		var t_ground: float = -ray_origin.y / ray_dir.y
		if t_ground > 2.0 and t_ground < reach:
			aim_point = ray_origin + ray_dir * t_ground

	# Soft aim-assist lock check against opponent torso sphere (feels crisp on mobile)
	if is_instance_valid(opponent_archer) and not opponent_archer.is_dead:
		# Snap to the nearest point on the body, keeping the height you aimed at (headshots count).
		var foot: Vector3 = opponent_archer.global_position
		var pts := Geometry3D.get_closest_points_between_segments(ray_origin, ray_origin + ray_dir * 90.0, foot + Vector3(0, 0.6, 0), foot + Vector3(0, 1.74, 0))
		var magnet: float = 1.25 if hud and hud.has_method("is_touch_mode") and hud.is_touch_mode() else 0.8
		if pts[0].distance_to(pts[1]) <= magnet:
			is_locked_on = true
			aim_point = pts[1]
	player_archer.aim_target = opponent_archer if is_locked_on else null
	player_archer.aim_assist_lead = 0.85 if hud and hud.has_method("is_touch_mode") and hud.is_touch_mode() else 0.75

	if player_archer.has_method("set_aim_point"):
		player_archer.set_aim_point(aim_point)

	if hud and hud.has_method("update_crosshair"):
		var draw_ratio: float = player_archer.get_draw_ratio() if player_archer.has_method("get_draw_ratio") else 0.0
		hud.update_crosshair(draw_ratio, is_locked_on, _crosshair_tint, player_archer.is_perfect_window())
		hud.set_reload_cooldown(player_archer.reload_timer if player_archer.is_reloading else 0.0, player_archer.RELOAD_TIME)


func add_camera_shake(amount: float) -> void:
	_cam_shake = clamp(_cam_shake + amount, 0.0, 2.2)


func _on_sky_mood_requested(tint: Color, duration: float) -> void:
	_sky_mood_tint = tint
	_sky_mood_duration = max(0.25, duration)
	_sky_mood_timer = _sky_mood_duration


func _update_sky_mood(delta: float) -> void:
	if _sky_mood_timer <= 0.0:
		return
	_sky_mood_timer = max(0.0, _sky_mood_timer - delta)
	var w: float = _sky_mood_timer / _sky_mood_duration
	if sun_light:
		sun_light.light_color = _base_sun_color.lerp(_sky_mood_tint, w * 0.65)
		sun_light.light_energy = lerp(_base_sun_energy, _base_sun_energy * 0.52, w * 0.7)
	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = lerp(_base_ambient_energy, 0.32, w * 0.7)
	if sky_material is ShaderMaterial:
		var smat := sky_material as ShaderMaterial
		smat.set_shader_parameter("storm_tint", _sky_mood_tint)
		smat.set_shader_parameter("storm_amount", w * 0.78)


func _on_player_stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, quiver: int, max_quiver: int) -> void:
	if hud and hud.has_method("update_player_stats"):
		hud.update_player_stats(hp, max_hp, energy, max_energy, quiver, max_quiver)


func _on_opponent_stats_changed(hp: float, max_hp: float, energy: float, max_energy: float, _quiver: int, _max_quiver: int) -> void:
	if hud and hud.has_method("update_opponent_stats"):
		hud.update_opponent_stats(hp, max_hp, energy, max_energy)


func _on_player_astra_cooldown(slot_index: int, remaining: float, total: float) -> void:
	if hud and hud.has_method("update_astra_cooldown"):
		hud.update_astra_cooldown(slot_index, remaining, total)


func _on_any_astra_cast(caster_name: String, astra_id: String, astra_name: String, origin: Vector3, target_pos: Vector3) -> void:
	if player_archer and caster_name == player_archer.display_name:
		_buzz(45, 0.7)
	add_camera_shake(1.1 if astra_id == "brahmastra" else 0.55)
	var gs: Node = get_node_or_null("/root/GameState")
	var accent: Color = Color(1.0, 0.82, 0.30)
	if gs and gs.has_method("get_astra"):
		accent = gs.get_astra(astra_id).get("color_primary", accent)
	if player_archer and caster_name == player_archer.display_name:
		_crosshair_tint = accent
		_crosshair_tint_timer = 1.2
	if hud and hud.has_method("show_astra_callout"):
		hud.show_astra_callout(caster_name, astra_name, accent)

	if gs and str(gs.get("game_mode")) == "multiplayer" and player_archer and caster_name == player_archer.display_name:
		var nc: Node = get_node_or_null("/root/NetworkClient")
		if nc and nc.has_method("send_cast_astra"):
			nc.send_cast_astra(astra_id, origin, target_pos)


func _on_player_fired_arrow(origin: Vector3, dir: Vector3, power: float, astra_id: String) -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and str(gs.get("game_mode")) == "multiplayer":
		var nc: Node = get_node_or_null("/root/NetworkClient")
		if nc and nc.has_method("send_fire_arrow") and astra_id.is_empty():
			nc.send_fire_arrow(origin, dir, power, "")


func _feedback(text: String, color: Color) -> void:
	if hud and hud.has_method("show_feedback"):
		hud.show_feedback(text, color)


## Rising damage number at the point of impact.
func _spawn_damage_number(target: Node3D, amount: float, crit: bool, head: bool) -> void:
	var l := Label3D.new()
	l.text = "%d%s" % [int(round(amount)), "!" if crit or head else ""]
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.font_size = 46 if crit or head else 34
	l.outline_size = 12
	l.modulate = Color(1.0, 0.45, 0.2) if head else (Color(1.0, 0.86, 0.3) if crit else Color(1, 1, 1))
	projectile_root.add_child(l)
	l.global_position = target.global_position + Vector3(randf_range(-0.4, 0.4), 2.1, 0)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.3, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


func _on_player_took_damage(amount: float, _new_hp: float, source_astra_id: String) -> void:
	add_camera_shake(0.85 if not source_astra_id.is_empty() else 0.25)
	if amount > 20.0:
		_buzz(60, 1.0)
	if hud and hud.has_method("flash_damage"):
		hud.flash_damage(amount / 180.0)


func _on_opponent_took_damage(amount: float, _new_hp: float, source_astra_id: String) -> void:
	add_camera_shake(0.5 if not source_astra_id.is_empty() else 0.14)
	if hud and hud.has_method("notify_hit_confirm"):
		var was_crit: bool = bool(opponent_archer.get("last_hit_was_crit")) if opponent_archer else false
		hud.notify_hit_confirm(was_crit)
	_buzz(35 if opponent_archer.last_hit_was_crit else 22, 0.8 if opponent_archer.last_hit_was_crit else 0.5)
	var head: bool = opponent_archer.last_hit_was_headshot and source_astra_id.is_empty()
	_spawn_damage_number(opponent_archer, amount, opponent_archer.last_hit_was_crit, head)
	if head:
		_feedback("HEADSHOT!", Color(1.0, 0.5, 0.25))


func _on_archer_defeated(archer: Node) -> void:
	if match_ended:
		return
	var player_won: bool = (archer == opponent_archer)
	_end_match("player" if player_won else "opponent")


## A heartbeat under everything while the player is close to falling.
func _update_heartbeat() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio and player_archer:
		audio.set_heartbeat(match_active and not is_paused and player_archer.hp > 0.0 and player_archer.hp < player_archer.max_hp * 0.25)


func _resolve_timeout_winner() -> void:
	if match_ended:
		return
	if _war.get("rule", "") != "":
		_end_match("player" if _war["rule"] == "hold" else "opponent")
		return
	var p_pct: float = player_archer.hp / max(1.0, player_archer.max_hp)
	var o_pct: float = opponent_archer.hp / max(1.0, opponent_archer.max_hp)
	if abs(p_pct - o_pct) < 0.001:
		_end_match("draw")
	elif p_pct > o_pct:
		_end_match("player")
	else:
		_end_match("opponent")


func _end_match(winner: String) -> void:
	match_ended = true
	match_active = false
	_set_combat_input(false)
	if player_archer:
		player_archer.match_active = false
	if opponent_archer:
		opponent_archer.match_active = false

	var gs: Node = get_node_or_null("/root/GameState")
	if gs:
		gs.set("winner_id", winner)

	if not _war.is_empty():
		get_node("/root/Campaign").finish(winner == "player", player_archer.hp / player_archer.max_hp)

	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("conch_victory" if winner == "player" else "conch_defeat", 1.0, 0.0)
	if audio and audio.has_method("play_narrator"):
		var cue: String = {"player": "victory", "draw": "draw"}.get(winner, "defeat")
		get_tree().create_timer(0.75).timeout.connect(func():
			if is_instance_valid(self):
				var a := get_node_or_null("/root/AudioManager")
				if a and a.has_method("play_narrator"):
					a.play_narrator(cue)
		)

	if gs and str(gs.get("game_mode")) == "multiplayer":
		var nc: Node = get_node_or_null("/root/NetworkClient")
		if nc and nc.has_method("send_match_over"):
			nc.send_match_over(winner)

	if hud and hud.has_method("show_match_result"):
		var is_victory: bool = (winner == "player")
		var w_name: String = player_archer.display_name if is_victory else (opponent_archer.display_name if winner == "opponent" else "Draw")
		var subtitle: String = "%s vs %s" % [player_archer.display_name, opponent_archer.display_name]
		subtitle += "\n" + _stats_line()
		# Let the killing blow and victory pose land before the card covers them.
		get_tree().create_timer(1.6).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(hud):
				if not _war.is_empty():
					hud.set_war_result(is_victory, _war.get("win", ""))
				hud.show_match_result(is_victory, w_name, subtitle))
	elif _fallback_status_label:
		_fallback_status_label.text = "MATCH OVER — WINNER: %s" % winner.to_upper()


func _on_remote_state(state: Dictionary) -> void:
	if opponent_archer and opponent_archer.is_remote:
		opponent_archer.apply_remote_state(state)


func _on_remote_fired(data: Dictionary) -> void:
	if not opponent_archer or not opponent_archer.is_remote:
		return
	var origin: Vector3 = _to_vec3(data.get("origin", [0, 1.5, 0]))
	var dir: Vector3 = _to_vec3(data.get("dir", [0, 0, -1])).normalized()
	var power: float = float(data.get("power", 1.0))
	var astra_id: String = str(data.get("astra_id", ""))
	opponent_archer.spawn_remote_shot(origin, dir, power, astra_id)


func _on_remote_cast_astra(data: Dictionary) -> void:
	if not opponent_archer or not opponent_archer.is_remote:
		return
	var astra_id: String = str(data.get("astra_id", "agneyastra"))
	var origin: Vector3 = _to_vec3(data.get("origin", opponent_archer.global_position + Vector3(0, 1.5, 0)))
	var target: Vector3 = _to_vec3(data.get("target", player_archer.global_position))
	var dir: Vector3 = (target - origin).normalized()
	opponent_archer.spawn_remote_shot(origin, dir, 1.2, astra_id, (target - origin).length())
	var gs: Node = get_node_or_null("/root/GameState")
	var a_name: String = str(gs.get_astra(astra_id).get("name", astra_id.capitalize())) if gs else astra_id.capitalize()
	var accent: Color = gs.get_astra(astra_id).get("color_primary", Color(1.0, 0.82, 0.30)) if gs else Color(1.0, 0.82, 0.30)
	if hud and hud.has_method("show_astra_callout"):
		hud.show_astra_callout(opponent_archer.display_name, a_name, accent)


func _on_remote_hit(data: Dictionary) -> void:
	if player_archer and data.has("new_hp"):
		player_archer.hp = clamp(float(data["new_hp"]), 0.0, player_archer.max_hp)
		_on_player_stats_changed(player_archer.hp, player_archer.max_hp, player_archer.energy, player_archer.max_energy, player_archer.quiver, player_archer.max_quiver)
		if player_archer.hp <= 0.0 and not match_ended:
			_end_match("opponent")


func _on_remote_match_over(data: Dictionary) -> void:
	if match_ended:
		return
	# The sender names the winner from their own side.
	var w: String = str(data.get("winner_id", ""))
	_end_match({"player": "opponent", "opponent": "player"}.get(w, "draw"))


func _on_remote_rematch(data: Dictionary) -> void:
	if bool(data.get("both_ready", false)):
		get_tree().reload_current_scene()
	elif not _rematch_asked:
		_feedback("OPPONENT WANTS A REMATCH", Color(1.0, 0.86, 0.4))


func _on_remote_disconnected() -> void:
	if not match_ended:
		_end_match("player")


func _to_vec3(val) -> Vector3:
	if val is Vector3:
		return val
	if val is Array and val.size() >= 3:
		return Vector3(float(val[0]), float(val[1]), float(val[2]))
	return Vector3.ZERO


func _toggle_pause() -> void:
	if match_ended:
		return
	is_paused = not is_paused
	_set_combat_input(not is_paused)
	# An online duel cannot stop for one player; only the menu opens.
	var gs: Node = get_node_or_null("/root/GameState")
	get_tree().paused = is_paused and not (gs and str(gs.get("game_mode")) == "multiplayer")
	if hud and hud.has_method("set_paused"):
		hud.set_paused(is_paused)


func _on_rematch_requested() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var nc: Node = get_node_or_null("/root/NetworkClient")
	if gs and str(gs.get("game_mode")) == "multiplayer" and nc and nc.is_ws_connected():
		_rematch_asked = true
		_feedback("WAITING FOR OPPONENT...", Color(1.0, 0.86, 0.4))
		nc.send_rematch()
		return
	if not _war.is_empty() and not get_node("/root/Campaign").told.is_empty():
		get_tree().change_scene_to_file("res://scenes/cutscene.tscn")
		return
	get_tree().reload_current_scene()


func _on_menu_requested() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs and str(gs.get("game_mode")) == "multiplayer":
		var nc: Node = get_node_or_null("/root/NetworkClient")
		if nc and nc.has_method("leave_room"):
			nc.leave_room()
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % ("main_menu" if _war.is_empty() else "war"))
