class_name MahayudhaProjectile
extends Area3D
## 3D arrow / Astra projectile with optional homing, glowing ribbon trail,
## AoE splash resolution, and procedural mesh fallback if the hero's arrow model is absent.

signal hit_target(target: Node, damage: float, astra_id: String, hit_pos: Vector3)
signal expired(pos: Vector3, astra_id: String)

var owner_archer: Node = null
var target_node: Node = null
var astra_id: String = ""
var astra_data: Dictionary = {}
var direction: Vector3 = Vector3.FORWARD
var speed: float = 42.0
var damage: float = 75.0
var gravity_amount: float = 1.6
var lifetime: float = 5.0
var is_crit: bool = false
var is_homing: bool = false
var homing_turn_rate: float = 3.2
var aoe_radius: float = 0.0
var visual_color: Color = Color(1.0, 0.85, 0.35)
var secondary_color: Color = Color(1.0, 0.55, 0.15)
var vfx_spawner: Node = null
var _elapsed: float = 0.0
var _resolved: bool = false
var velocity: Vector3 = Vector3.ZERO
var hit_radius: float = 0.72
var visual: String = "arrow"
var hero: String = "arjuna"  # whose arrow model to fly
var _hit_point: Vector3 = Vector3.ZERO
var _evaded: Array[Node] = []
var _trail_mesh: MeshInstance3D = null


func setup(params: Dictionary) -> void:
	owner_archer = params.get("owner", null)
	target_node = params.get("target", null)
	astra_id = str(params.get("astra_id", ""))
	direction = params.get("direction", Vector3.FORWARD).normalized()
	speed = float(params.get("speed", 42.0))
	damage = float(params.get("damage", 75.0))
	is_crit = bool(params.get("is_crit", false))
	vfx_spawner = params.get("vfx_spawner", null)
	gravity_amount = float(params.get("gravity", 0.0))
	velocity = direction * speed
	hit_radius = 0.72 if astra_id.is_empty() else 1.0
	visual = str(params.get("visual", "arrow"))
	hero = str(params.get("hero", hero))

	if not astra_id.is_empty():
		# setup() runs before the node enters the tree, so go through the main loop.
		var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState")
		if gs and gs.has_method("get_astra"):
			astra_data = gs.get_astra(astra_id)
		if not astra_data.is_empty():
			visual_color = astra_data.get("color_primary", visual_color)
			secondary_color = astra_data.get("color_secondary", secondary_color)
			is_homing = bool(astra_data.get("homing", false))
			aoe_radius = float(astra_data.get("aoe_radius", 0.0))
			homing_turn_rate = float(astra_data.get("turn_rate", 3.2))
	else:
		visual_color = params.get("color", Color(0.95, 0.82, 0.38))
		secondary_color = Color(1.0, 0.94, 0.68)


func _ready() -> void:
	monitoring = false
	monitorable = false
	_build_visuals()
	_orient_along_direction()


func _build_visuals() -> void:
	if visual == "boulder":
		var rock := (load("res://assets/models/battle_rock.glb") as PackedScene).instantiate()
		rock.name = "Boulder"
		rock.scale = Vector3.ONE * 0.62
		add_child(rock)
		return
	var inst := HeroRig.arrow_model(hero)  # tip points -Z
	var added_model := inst != null
	if inst:
		inst.name = "ArrowModel"
		if not astra_id.is_empty():
			inst.scale = Vector3.ONE * 1.35
		add_child(inst)

	if not added_model:
		var root_vis := Node3D.new()
		root_vis.name = "ProceduralArrow"
		# Shaft
		var shaft := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.032 if astra_id.is_empty() else 0.055
		cyl.bottom_radius = 0.032 if astra_id.is_empty() else 0.055
		cyl.height = 1.65
		shaft.mesh = cyl
		shaft.rotation_degrees = Vector3(90, 0, 0)
		var shaft_mat := StandardMaterial3D.new()
		shaft_mat.albedo_color = Color(0.76, 0.56, 0.24) if astra_id.is_empty() else visual_color
		shaft_mat.metallic = 0.55
		shaft_mat.roughness = 0.3
		shaft_mat.emission_enabled = not astra_id.is_empty()
		shaft_mat.emission = visual_color
		shaft_mat.emission_energy_multiplier = 2.6 if not astra_id.is_empty() else 0.0
		shaft.material_override = shaft_mat
		root_vis.add_child(shaft)

		# Arrowhead
		var head := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.11 if astra_id.is_empty() else 0.18
		cone.height = 0.40
		head.mesh = cone
		head.rotation_degrees = Vector3(-90, 0, 0)
		head.position = Vector3(0, 0, -0.95)
		var head_mat := StandardMaterial3D.new()
		head_mat.albedo_color = Color(0.95, 0.80, 0.35) if astra_id.is_empty() else secondary_color
		head_mat.metallic = 0.9
		head_mat.roughness = 0.18
		head_mat.emission_enabled = true
		head_mat.emission = secondary_color
		head_mat.emission_energy_multiplier = 3.0 if not astra_id.is_empty() else 0.5
		head.material_override = head_mat
		root_vis.add_child(head)

		# Fletching glow fins
		var fin := MeshInstance3D.new()
		var fin_box := BoxMesh.new()
		fin_box.size = Vector3(0.28, 0.02, 0.32)
		fin.mesh = fin_box
		fin.position = Vector3(0, 0, 0.68)
		var fin_mat := StandardMaterial3D.new()
		fin_mat.albedo_color = visual_color
		fin_mat.emission_enabled = true
		fin_mat.emission = visual_color
		fin_mat.emission_energy_multiplier = 1.8
		fin.material_override = fin_mat
		root_vis.add_child(fin)
		add_child(root_vis)

	# Glowing ribbon trail
	_trail_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.26 if astra_id.is_empty() else 0.72, 2.2 if astra_id.is_empty() else 4.8)
	_trail_mesh.mesh = quad
	_trail_mesh.rotation_degrees = Vector3(90, 0, 0)
	_trail_mesh.position = Vector3(0, 0, 1.3 if astra_id.is_empty() else 2.5)

	var trail_shader_path := "res://shaders/arrow_trail.gdshader"
	if ResourceLoader.exists(trail_shader_path):
		var sh := load(trail_shader_path) as Shader
		if sh:
			var smat := ShaderMaterial.new()
			smat.shader = sh
			if smat.get_shader_parameter("trail_color") != null:
				smat.set_shader_parameter("trail_color", visual_color)
			if smat.get_shader_parameter("color_primary") != null:
				smat.set_shader_parameter("color_primary", visual_color)
			if smat.get_shader_parameter("color_secondary") != null:
				smat.set_shader_parameter("color_secondary", secondary_color)
			_trail_mesh.material_override = smat
	else:
		var tmat := StandardMaterial3D.new()
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		tmat.albedo_color = Color(visual_color.r, visual_color.g, visual_color.b, 0.55)
		tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_trail_mesh.material_override = tmat
	add_child(_trail_mesh)

	# Dynamic light for Astras (capped for mobile gl_compatibility)
	if not astra_id.is_empty():
		var light := OmniLight3D.new()
		light.light_color = visual_color
		light.light_energy = 1.15 if astra_id != "brahmastra" else 1.8
		light.omni_range = 6.0 if astra_id != "brahmastra" else 9.0
		light.shadow_enabled = false
		add_child(light)


func _physics_process(delta: float) -> void:
	if _resolved:
		return

	_elapsed += delta
	if _elapsed >= lifetime:
		_detonate(global_position, null)
		return

	if is_homing and is_instance_valid(target_node) and not bool(target_node.get("is_dead")):
		var target_pos: Vector3 = target_node.global_position + Vector3(0, 1.25, 0)
		var desired_dir: Vector3 = (target_pos - global_position).normalized()
		velocity = velocity.normalized().slerp(desired_dir, clampf(homing_turn_rate * delta, 0.0, 1.0)).normalized() * speed
	velocity.y -= gravity_amount * delta
	var from: Vector3 = global_position
	var to: Vector3 = from + velocity * delta
	direction = velocity.normalized()

	# Swept test against every archer's body so fast arrows can never skip through.
	var victim := _sweep_archers(from, to)
	if victim != null:
		global_position = _hit_point
		_detonate(_hit_point, victim)
		return
	if to.y <= 0.06:
		var t: float = clampf((from.y - 0.06) / maxf(from.y - to.y, 0.0001), 0.0, 1.0)
		global_position = from.lerp(to, t)
		_orient_along_direction()
		_leave_stuck_arrow()
		_detonate(global_position, null)
		return
	global_position = to
	_orient_along_direction()


func _sweep_archers(from: Vector3, to: Vector3) -> Node:
	for a in get_tree().get_nodes_in_group("archers"):
		if a == owner_archer or bool(a.get("is_dead")):
			continue
		var foot: Vector3 = a.global_position
		var pts := Geometry3D.get_closest_points_between_segments(from, to, foot + Vector3(0, 0.45, 0), foot + Vector3(0, 1.72, 0))
		if pts[0].distance_to(pts[1]) > hit_radius:
			continue
		if bool(a.get("is_dodging")):
			# A roll slips past the shot; the archer is rewarded once per projectile.
			if not _evaded.has(a):
				_evaded.append(a)
				if a.has_method("on_evaded"):
					a.on_evaded()
			continue
		_hit_point = pts[0]
		return a
	return null


## Plain arrows that miss stay planted in the dirt for a while.
func _leave_stuck_arrow() -> void:
	if not astra_id.is_empty() or not has_node("ArrowModel"):
		return
	var old := get_tree().get_nodes_in_group("stuck_arrows")
	if old.size() >= 24:
		old[0].queue_free()
	var model := get_node("ArrowModel") as Node3D
	var xf := model.global_transform
	remove_child(model)
	get_parent().add_child(model)
	model.global_transform = xf.translated(direction * -0.25)
	model.add_to_group("stuck_arrows")
	var tw := model.create_tween()
	tw.tween_interval(14.0)
	tw.tween_property(model, "position:y", model.position.y - 1.2, 1.5)
	tw.tween_callback(model.queue_free)


func _orient_along_direction() -> void:
	if direction.length_squared() < 0.0001:
		return
	var target_look: Vector3 = global_position + direction
	if abs(direction.dot(Vector3.UP)) > 0.98:
		look_at(target_look, Vector3.RIGHT)
	else:
		look_at(target_look, Vector3.UP)


func _detonate(pos: Vector3, direct_target: Node) -> void:
	if _resolved:
		return
	_resolved = true

	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		if not astra_id.is_empty():
			audio.play_sfx(str(astra_data.get("sfx_id", "hit_impact")), randf_range(0.96, 1.04), -1.0)
			audio.play_sfx("astra_impact_large" if aoe_radius >= 4.0 else "astra_impact_small", randf_range(0.95, 1.05), -5.0)
		elif direct_target == null:
			audio.play_sfx("arrow_ground", randf_range(0.92, 1.08), -4.0)
		else:
			audio.play_sfx("hit_impact", randf_range(0.94, 1.08), -2.0)

	if vfx_spawner and vfx_spawner.has_method("spawn_impact"):
		vfx_spawner.spawn_impact(get_parent(), astra_id if not astra_id.is_empty() else "arrow", pos)

	var hit_any := false
	if direct_target != null and direct_target.has_method("apply_hit"):
		direct_target.apply_hit(damage, astra_id, astra_data, pos, direction, is_crit, owner_archer)
		hit_target.emit(direct_target, damage, astra_id, pos)
		hit_any = true

	# AoE splash check for Astras
	if aoe_radius > 0.0:
		var tree := get_tree()
		if tree:
			for candidate in tree.get_nodes_in_group("archers"):
				if candidate == owner_archer or candidate == direct_target or bool(candidate.get("is_dodging")):
					continue
				if candidate.has_method("apply_hit"):
					var dist: float = candidate.global_position.distance_to(pos)
					if dist <= aoe_radius:
						var falloff: float = clamp(1.0 - (dist / (aoe_radius * 1.25)), 0.45, 1.0)
						var splash_dmg: float = damage * (falloff if not hit_any else falloff * 0.6)
						var push_dir: Vector3 = (candidate.global_position - pos).normalized()
						if push_dir.length_squared() < 0.01:
							push_dir = direction
						candidate.apply_hit(splash_dmg, astra_id, astra_data, pos, push_dir, is_crit, owner_archer)
						hit_target.emit(candidate, splash_dmg, astra_id, pos)

	expired.emit(pos, astra_id)
	queue_free()
