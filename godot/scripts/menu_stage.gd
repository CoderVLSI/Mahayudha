class_name MenuStage
extends "res://scripts/arena.gd"
## The living picture behind the main menu: the field at sunset with the chosen archers in front
## and Bhima facing Duryodhana behind them. `show_shot` moves the camera and wakes the heroes.

const ARCHER_AT := Vector3(1.25, 0, 0.6)
const RIVAL_AT := Vector3(3.0, 0, -1.3)
const BHIMA_AT := Vector3(0.2, 0, -8.0)
const DURYO_AT := Vector3(3.0, 0, -8.5)

## Camera place and the point it looks at. Subjects stay right of the middle; the menu is on the left.
const SHOTS := {
	"wide": [Vector3(-0.35, 1.05, 6.6), Vector3(0.15, 1.42, 0.0)],
	"archery": [Vector3(-0.15, 0.72, 4.3), Vector3(0.35, 1.38, 0.0)],
	"mace": [Vector3(0.1, 0.85, -3.4), Vector3(0.35, 1.32, -8.3)],
	"warrior": [Vector3(0.42, 1.62, 2.95), Vector3(0.62, 1.58, 0.6)],
	"astra": [Vector3(-0.7, 0.45, 3.9), Vector3(0.35, 1.55, 0.4)],
	"chariot": [Vector3(4.2, 1.0, -0.5), Vector3(5.0, 1.75, -8.5)],
}
const TOUR := ["wide", "warrior", "mace", "chariot"]

var archer: HeroRig = null
var rival: HeroRig = null
var maces: Array[MaceRig] = []
var shot := "wide"

var _draw_for := 0.0
var _pos := Vector3(-1.6, 2.6, 10.5)
var _look := Vector3(0.0, 2.6, 0.0)
var _pos_v := Vector3.ZERO
var _look_v := Vector3.ZERO
var _t := 0.0
var _idle := 0.0
var _taunt := 5.0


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
	var gs := get_node("/root/GameState")
	archer = _stand(HeroRig.new(), gs.selected_player_char, ARCHER_AT, Vector3(-0.6, 0, 6.0))
	rival = _stand(HeroRig.new(), gs.selected_opponent_char, RIVAL_AT, Vector3(-0.2, 0, 6.0))
	maces.append(_stand(MaceRig.new(), "bhima", BHIMA_AT, DURYO_AT + Vector3(0, 0, 1.6)))
	maces.append(_stand(MaceRig.new(), "duryodhana", DURYO_AT, BHIMA_AT + Vector3(0, 0, 1.6)))
	_park(gs.selected_player_char, Vector3(7.6, 0, -8.5), -38.0)
	_embers()
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.near = 0.1
	camera.far = 420.0
	add_child(camera)
	camera.look_at_from_position(_pos, _look)
	camera.make_current()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)  # no lurch after the load
	_t += delta
	_idle += delta
	if _idle > 14.0:  # nobody is choosing: show the field around
		show_shot(TOUR[(TOUR.find(shot) + 1) % TOUR.size()], false)
	_move_camera(delta)
	_drive(delta)


## `chosen` is false for the slow tour that plays while nothing is touched.
func show_shot(s: String, chosen := true) -> void:
	_idle = 0.0 if chosen else 5.0
	shot = s
	if chosen and s == "mace":
		_taunt = 0.0


func loose_arrow() -> void:
	if archer and archer.pose.nocked:
		archer.release()
		shot = "wide"


func _move_camera(delta: float) -> void:
	var goal: Array = SHOTS[shot]
	var stiff := 3.4 if _idle < 5.0 else 1.6
	# Critically damped springs: no snap when the choice changes halfway.
	_pos_v += ((goal[0] - _pos) * stiff - _pos_v * 2.0 * sqrt(stiff)) * delta
	_look_v += ((goal[1] - _look) * stiff - _look_v * 2.0 * sqrt(stiff)) * delta
	_pos += _pos_v * delta
	_look += _look_v * delta
	# A hand-held breath.
	var sway := Vector3(sin(_t * 0.31) * 0.09, sin(_t * 0.43) * 0.035, 0.0)
	camera.look_at_from_position(_pos + sway, _look + sway * 0.4)


func _drive(delta: float) -> void:
	var drawing := shot == "archery" or shot == "astra"
	_draw_for = _draw_for + delta if drawing else 0.0
	var eye := camera.global_position
	if archer:
		var aim := Vector3(-0.62, 0.10, 1.0).normalized()
		archer.rotation.y = lerp_angle(archer.rotation.y, atan2(-aim.x, -aim.z) if drawing else _yaw(ARCHER_AT, Vector3(-0.6, 0, 6.0)), 1.0 - exp(-5.0 * delta))
		archer.update_state(delta, Vector3.ZERO, true, drawing, clampf((_draw_for - 0.25) / 0.9, 0.0, 1.0), aim, aim if drawing else (eye - ARCHER_AT - Vector3(0, 1.6, 0)).normalized())
	if rival:
		rival.update_state(delta, Vector3.ZERO, true, false, 0.0, -rival.global_basis.z, (eye - RIVAL_AT - Vector3(0, 1.6, 0)).normalized())
	_taunt -= delta
	for i in maces.size():
		var other := maces[1 - i].global_position
		maces[i].advance(delta, Vector3.ZERO, shot == "mace" and sin(_t * 0.9 + i * PI) > 0.55, (other - maces[i].global_position).normalized())
	if _taunt <= 0.0 and maces.size() == 2:
		_taunt = 7.0
		var swinging := int(_t) % 2
		maces[swinging].act(["light1", "heavy"][int(_t * 0.5) % 2], 0.85)
		maces[1 - swinging].act("parry", 0.7)


func _stand(rig: HeroRig, hero: String, at: Vector3, towards: Vector3) -> HeroRig:
	add_child(rig)
	if not rig.setup(hero):
		rig.queue_free()
		return null
	rig.position = at
	rig.rotation.y = _yaw(at, towards)
	return rig


func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)


func _park(hero: String, at: Vector3, turn: float) -> void:
	var c := WarChariot.new()
	add_child(c)
	c.setup(hero)
	c.position = at
	c.rotation_degrees.y = turn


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
	# Faces need light of their own; it only reaches the people standing here.
	for spec in [[Vector3(-1.6, 2.7, 4.2), 1.9, 7.5], [Vector3(-1.2, 2.6, -4.6), 1.9, 7.5]]:
		var key := OmniLight3D.new()
		key.position = spec[0]
		key.light_color = Color(1.0, 0.86, 0.70)
		key.light_energy = spec[1]
		key.omni_range = spec[2]
		key.omni_attenuation = 0.8
		add_child(key)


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
