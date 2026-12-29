class_name MenuStage
extends "res://scripts/arena.gd"
## The living picture behind every menu screen: the field at sunset with the chosen archers and
## Bhima facing Duryodhana. One stage serves all screens; `mode` says who stands where, `show_shot`
## moves the camera.

const BHIMA_AT := Vector3(0.2, 0, -8.0)
const DURYO_AT := Vector3(3.0, 0, -8.5)

## Per screen: where you and your rival stand, how strong the face light is, and the first shot.
const MODES := {
	"menu": {"you": Vector3(1.25, 0, 0.6), "foe": Vector3(3.0, 0, -1.3), "key": 1.9, "shot": "wide"},
	"warriors": {"you": Vector3(1.25, 0, 0.6), "foe": Vector3(5.6, 0, 0.6), "key": 3.0, "shot": "you"},
	"astras": {"you": Vector3(0.75, 0, 0.6), "foe": Vector3(5.6, 0, 0.6), "key": 2.4, "shot": "arsenal"},
	"lobby": {"you": Vector3(-2.35, 0, 0.6), "foe": Vector3(2.35, 0, 0.6), "key": 3.4, "shot": "lobby"},
	"war": {"you": Vector3(1.0, 0, 0.6), "foe": Vector3(3.1, 0, -0.3), "key": 2.6, "shot": "war"},
	"gita": {"you": Vector3(1.25, 0, 0.6), "foe": Vector3(5.6, 0, 0.6), "key": 1.9, "shot": "gita"},
}

## Camera place and the point it looks at.
const SHOTS := {
	"wide": [Vector3(-0.35, 1.05, 6.6), Vector3(0.15, 1.42, 0.0)],
	"archery": [Vector3(-0.15, 0.72, 4.3), Vector3(0.35, 1.38, 0.0)],
	"mace": [Vector3(0.1, 0.85, -3.4), Vector3(0.35, 1.32, -8.3)],
	"warrior": [Vector3(0.42, 1.62, 2.95), Vector3(0.62, 1.58, 0.6)],
	"astra": [Vector3(-0.7, 0.45, 3.9), Vector3(0.35, 1.55, 0.4)],
	"chariot": [Vector3(4.2, 1.0, -0.5), Vector3(5.0, 1.75, -8.5)],
	"you": [Vector3(0.75, 1.25, 5.3), Vector3(0.95, 0.80, 0.6)],
	"foe": [Vector3(5.1, 1.25, 5.3), Vector3(5.3, 0.80, 0.6)],
	"arsenal": [Vector3(-0.1, 0.75, 6.4), Vector3(0.45, 1.10, 0.6)],
	"lobby": [Vector3(0.0, 1.25, 6.3), Vector3(0.0, 0.92, 0.6)],
	"war": [Vector3(0.25, 0.95, 6.0), Vector3(0.70, 0.98, 0.0)],
	"war_mace": [Vector3(0.2, 1.0, -1.0), Vector3(-0.55, 0.95, -8.3)],
	"gita": [Vector3(-1.0, 1.7, 7.5), Vector3(-1.5, 3.0, -20.0)],
}
const TOUR := ["wide", "warrior", "mace", "chariot"]

static var _kept: MenuStage = null

var fresh := true  # just built, nothing shown yet
var mode := ""
var shot := "wide"
var turn := 0.0  # the hero in view, turned by a dragging finger
var archer: HeroRig = null
var rival: HeroRig = null
var maces: Array[MaceRig] = []

var _hero := {"you": "", "foe": ""}
var _wanted := {}  # role -> hero still loading
var _held := {}  # textures and models kept until the swap
var _foe_hidden := false
var _chariot: WarChariot = null
var _key: OmniLight3D = null
var _fx: Node3D = null
var _draw_for := 0.0
var _pos := Vector3(-1.6, 2.6, 10.5)
var _look := Vector3(0.0, 2.6, 0.0)
var _pos_v := Vector3.ZERO
var _look_v := Vector3.ZERO
var _t := 0.0
var _idle := 0.0
var _taunt := 5.0


## Take over the stage of the screen before, or build it.
static func claim(screen: Control, mode_: String) -> MenuStage:
	var st := _kept if is_instance_valid(_kept) else MenuStage.new()
	_kept = null
	if st.get_parent():
		st.fresh = false
		st.reparent(screen)
	else:
		screen.add_child(st)
	screen.move_child(st, 0)
	st.camera.make_current()
	st.set_mode(mode_)
	return st


## Stay on show while the scene tree changes from one screen to the next.
func park() -> void:
	reparent(get_tree().root)
	camera.make_current()
	_kept = self


func _ready() -> void:
	match_ended = true  # nothing to pause here
	projectile_root = Node3D.new()
	add_child(projectile_root)
	_setup_environment()
	_low_sun()
	_setup_vfx_spawner()
	_setup_battlefield_ground()
	_setup_battlefield_props()
	var palace := get_node("BattlefieldProps").get_child(0) as Node3D
	palace.position = Vector3(-26.0, 0.0, -150.0)
	palace.rotation_degrees.y = 8.0
	_embers()
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.1
	camera.far = 420.0
	add_child(camera)
	camera.look_at_from_position(_pos, _look)


func set_mode(m: String) -> void:
	mode = m
	turn = 0.0
	var war := get_node("/root/Campaign")
	war.playing = false
	war.choosing = war.choosing and m == "astras"
	get_node("/root/AudioManager").play_music("story" if m in ["war", "gita"] or war.choosing else "")
	var gs := get_node("/root/GameState")
	for pair in [["you", gs.selected_player_char], ["foe", gs.selected_opponent_char]]:
		if _hero[pair[0]].is_empty():
			_put(pair[0], pair[1])
			_rig(pair[0]).position = MODES[m][pair[0]]
		else:
			set_hero(pair[0], pair[1])
	show_foe(m != "lobby")
	show_maces(m == "menu")
	show_shot(MODES[m]["shot"])


func show_maces(on: bool) -> void:
	if on and maces.is_empty():
		maces.append(_stand(MaceRig.new(), "bhima", BHIMA_AT, _yaw(BHIMA_AT, DURYO_AT + Vector3(0, 0, 1.6))))
		maces.append(_stand(MaceRig.new(), "duryodhana", DURYO_AT, _yaw(DURYO_AT, BHIMA_AT + Vector3(0, 0, 1.6))))
	for r in maces:
		r.visible = on
		r.process_mode = Node.PROCESS_MODE_INHERIT if r.visible else Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)  # no lurch after the load
	_t += delta
	_idle += delta
	if mode == "menu" and _idle > 14.0:  # nobody is choosing: show the field around
		show_shot(TOUR[(TOUR.find(shot) + 1) % TOUR.size()], false)
	_finish_loading()
	_move_camera(delta)
	_drive(delta)
	_update_sky_mood(delta)


## `chosen` is false for the slow tour that plays while nothing is touched.
func show_shot(s: String, chosen := true) -> void:
	_idle = 0.0 if chosen else 5.0
	if s != shot:
		turn = 0.0
	shot = s
	if chosen and s == "mace":
		_taunt = 0.0


func loose_arrow() -> void:
	if archer and archer.pose.nocked:
		archer.release()
		shot = "wide"


func show_foe(on: bool) -> void:
	if on and _foe_hidden and rival:
		_arrive(rival.global_position)
	_foe_hidden = not on
	if rival:
		rival.visible = on


## Show another hero in a role. The model loads in the background; the old one stays until then.
func set_hero(role: String, hero: String) -> void:
	if _hero[role] == hero:
		_wanted.erase(role)
		return
	_wanted[role] = hero
	for path in files(hero):
		if not _held.has(path):
			ResourceLoader.load_threaded_request(path)
			_held[path] = null


## The astra itself, shot by the hero on the stage.
func preview_astra(id: String) -> void:
	if is_instance_valid(_fx):
		_fx.queue_free()
	_fx = Node3D.new()
	add_child(_fx)
	if archer:
		archer.gesture(id)
		AstraFX.preview(id, _fx, archer, Vector3(4.5, 0, -11.0))


static func files(hero: String) -> Array:
	var out := []
	for p in ["models/%s.glb", "models/bow_%s.glb", "models/arrow_%s.glb", "models/chariot_%s.glb", "models/mace_%s.glb", "textures/heroes/%s_body.jpg", "textures/heroes/%s_body_n.png", "textures/heroes/%s_body_orm.png", "textures/heroes/%s_face.jpg"]:
		var path: String = "res://assets/" + p % (HeroRig.LENDS.get(hero, hero) if "bow" in p or "arrow" in p or "chariot" in p else hero)
		if ResourceLoader.exists(path):
			out.append(path)
	return out


func _finish_loading() -> void:
	for role: String in _wanted.keys():
		var ready := true
		for path in files(_wanted[role]):
			if _held.get(path) == null:
				if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					ready = false
				else:
					_held[path] = ResourceLoader.load_threaded_get(path)
		if ready:
			var hero: String = _wanted[role]
			_wanted.erase(role)
			_put(role, hero)
			if rival == null or role == "you" or not _foe_hidden:
				_arrive(_rig(role).global_position)
			break  # one swap a frame
	if _wanted.is_empty() and not _held.is_empty():
		_held.clear()


func _rig(role: String) -> HeroRig:
	return archer if role == "you" else rival


func _put(role: String, hero: String) -> void:
	var old := _rig(role)
	var at: Vector3 = old.position if old else Vector3.ZERO
	var yaw: float = old.rotation.y if old else PI
	if old:
		old.queue_free()
	var rig := _stand(HeroRig.new(), hero, at, yaw)
	_hero[role] = hero
	if role == "you":
		archer = rig
		if _chariot:
			_chariot.queue_free()
		_chariot = WarChariot.new()
		add_child(_chariot)
		_chariot.setup(hero)
		_chariot.position = Vector3(7.6, 0, -8.5)
		_chariot.rotation_degrees.y = -38.0
	else:
		rival = rig
		rival.visible = not _foe_hidden


func _arrive(at: Vector3) -> void:
	VFXSpawner.spawn_ground_sigil(self, at, 1.5, Color(1.0, 0.62, 0.22), 1.1, Color(1.0, 0.88, 0.6))
	VFXSpawner.spawn_sparks(self, at + Vector3(0, 0.9, 0), Color(1.0, 0.72, 0.35), 26, 2.6)


func _move_camera(delta: float) -> void:
	var goal: Array = SHOTS[shot]
	var stiff := 3.4 if _idle < 5.0 or mode != "menu" else 1.6
	# Critically damped springs: no snap when the choice changes halfway.
	_pos_v += ((goal[0] - _pos) * stiff - _pos_v * 2.0 * sqrt(stiff)) * delta
	_look_v += ((goal[1] - _look) * stiff - _look_v * 2.0 * sqrt(stiff)) * delta
	_pos += _pos_v * delta
	_look += _look_v * delta
	# A hand-held breath.
	var sway := Vector3(sin(_t * 0.31) * 0.09, sin(_t * 0.43) * 0.035, 0.0)
	camera.look_at_from_position(_pos + sway, _look + sway * 0.4)
	var both := mode == "lobby"  # two faces to light, from between them
	_key.position = Vector3(_look.x - (0.0 if both else 1.75), 2.65, _look.z + 4.0)
	_key.omni_range = 11.0 if both else 7.5
	_key.light_energy = lerpf(_key.light_energy, MODES[mode]["key"], 1.0 - exp(-3.0 * delta))


func _drive(delta: float) -> void:
	var drawing := shot == "archery" or shot == "astra"
	_draw_for = _draw_for + delta if drawing else 0.0
	_walk(archer, "you", delta, drawing)
	_walk(rival, "foe", delta, false)
	if maces.is_empty() or not maces[0].visible:
		return
	_taunt -= delta
	for i in maces.size():
		var other := maces[1 - i].global_position
		maces[i].advance(delta, Vector3.ZERO, shot.ends_with("mace") and sin(_t * 0.9 + i * PI) > 0.55, (other - maces[i].global_position).normalized())
	if _taunt <= 0.0 and maces.size() == 2:
		_taunt = 7.0
		var swinging := int(_t) % 2
		maces[swinging].act(["light1", "heavy"][int(_t * 0.5) % 2], 0.85)
		maces[1 - swinging].act("parry", 0.7)


## Heroes walk to their place for the current screen, then face the viewer.
func _walk(rig: HeroRig, role: String, delta: float, drawing: bool) -> void:
	if rig == null:
		return
	var goal: Vector3 = MODES[mode][role]
	var gap := goal - rig.position
	var eye := (camera.global_position - rig.position - Vector3(0, 1.6, 0)).normalized()
	var aim := Vector3(-0.62, 0.10, 1.0).normalized()
	var vel := Vector3.ZERO
	var yaw := atan2(-eye.x, -eye.z) + turn
	if gap.length() > 0.05:
		vel = gap.normalized() * minf(2.6, gap.length() * 3.0 + 0.3)
		rig.position += vel * delta
		if gap.length() > 0.6:
			yaw = atan2(-vel.x, -vel.z)
	elif mode == "lobby":
		yaw += 0.55 if role == "you" else -0.55  # half turned to each other
	if drawing:
		yaw = atan2(-aim.x, -aim.z)
	rig.rotation.y = lerp_angle(rig.rotation.y, yaw, 1.0 - exp(-7.0 * delta))
	var local := rig.global_basis.inverse() * vel
	var look := aim if drawing else (eye if absf(turn) < 0.9 else -rig.global_basis.z)
	rig.update_state(delta, local, true, drawing, clampf((_draw_for - 0.25) / 0.9, 0.0, 1.0), aim if drawing else -rig.global_basis.z, look)


func _stand(rig: HeroRig, hero: String, at: Vector3, yaw: float) -> HeroRig:
	add_child(rig)
	rig.setup(hero)
	rig.position = at
	rig.rotation.y = yaw
	return rig


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


## Sun behind the palace: long shadows towards the viewer, gold edges on every hero.
func _low_sun() -> void:
	sun_light.rotation_degrees = Vector3(-13.0, 157.0, 0.0)
	sun_light.light_color = Color(1.0, 0.66, 0.36)
	sun_light.light_energy = 1.7
	sun_light.shadow_opacity = 0.85
	sun_light.directional_shadow_max_distance = 45.0
	_aim_sky()
	if sky_material is ShaderMaterial:
		sky_material.set_shader_parameter("sunset", 1.0)
		sky_material.set_shader_parameter("sun_color", Color(1.0, 0.72, 0.36))
	var env := world_env.environment
	env.ambient_light_color = Color(0.46, 0.46, 0.60)
	env.ambient_light_energy = 0.42
	env.fog_light_color = Color(0.74, 0.38, 0.22)
	env.fog_density = 0.0052
	env.fog_sun_scatter = 0.2
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	_base_sun_color = sun_light.light_color
	_base_sun_energy = sun_light.light_energy
	_base_ambient_energy = env.ambient_light_energy
	# Faces need light of their own; it travels with the camera's subject.
	_key = OmniLight3D.new()
	_key.light_color = Color(1.0, 0.86, 0.70)
	_key.omni_range = 7.5
	_key.omni_attenuation = 0.8
	add_child(_key)


func _embers() -> void:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(7, 1.2, 7)
	p.position = Vector3(1, 0.8, -1.5)
	p.direction = Vector3(0.6, 1, 0.1)
	p.spread = 30.0
	p.gravity = Vector3(0.05, 0.04, 0)
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 0.6, 0.2, 0), Color(1, 0.62, 0.25, 0.9), Color(1, 0.4, 0.12, 0.7), Color(1, 0.3, 0.1, 0)])
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 32
	g.height = 32
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	m.albedo_texture = g
	q.material = m
	p.mesh = q
	add_child(p)
