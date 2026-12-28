class_name MahayudhaProjectile
extends Area3D
## 3D arrow / Astra projectile with optional homing, glowing ribbon trail,
## AoE splash resolution, and procedural mesh fallback if arrow.glb is absent.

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
	gravity_amount = float(params.get("gravity", 1.8))

	if not astra_id.is_empty():
		var gs: Node = get_node_or_null("/root/GameState")
		if gs and gs.has_method("get_astra"):
			astra_data = gs.get_astra(astra_id)
		if not astra_data.is_empty():
			visual_color = astra_data.get("color_primary", visual_color)
			secondary_color = astra_data.get("color_secondary", secondary_color)
			is_homing = bool(astra_data.get("homing", false))
			aoe_radius = float(astra_data.get("aoe_radius", 0.0))
			gravity_amount = 0.35 if is_homing else 0.75
			if astra_id == "brahmastra" or astra_id == "indrastra":
				gravity_amount = 0.25
	else:
		visual_color = params.get("color", Color(0.95, 0.82, 0.38))
		secondary_color = Color(1.0, 0.94, 0.68)


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1 | 2

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.65 if not astra_id.is_empty() else 0.38
	col.shape = sphere
	add_child(col)

	_build_visuals()
	body_entered.connect(_on_body_entered)
	_orient_along_direction()


func _build_visuals() -> void:
	var model_path := "res://assets/models/arrow.glb"
	var added_model := false
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed:
			var inst := packed.instantiate()
			inst.name = "ArrowModel"
			# blender-assets exports arrow.glb with tip pointing -Z in Godot
			if not astra_id.is_empty():
				inst.scale = Vector3(1.35, 1.35, 1.35)
			add_child(inst)
			added_model = true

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

	if is_homing and is_instance_valid(target_node):
		var target_pos: Vector3 = target_node.global_position + Vector3(0, 1.35, 0)
		var desired_dir: Vector3 = (target_pos - global_position).normalized()
		direction = direction.slerp(desired_dir, clamp(homing_turn_rate * delta, 0.0, 1.0)).normalized()

	var vel: Vector3 = direction * speed
	vel.y -= gravity_amount * _elapsed * 2.2
	global_position += vel * delta
	if vel.length_squared() > 0.001:
		direction = vel.normalized()
		_orient_along_direction()

	# Ground impact check
	if global_position.y <= 0.12:
		global_position.y = 0.12
		_detonate(global_position, null)


func _orient_along_direction() -> void:
	if direction.length_squared() < 0.0001:
		return
	var target_look: Vector3 = global_position + direction
	if abs(direction.dot(Vector3.UP)) > 0.98:
		look_at(target_look, Vector3.RIGHT)
	else:
		look_at(target_look, Vector3.UP)


func _on_body_entered(body: Node) -> void:
	if _resolved:
		return
	if body == owner_archer:
		return
	if body.is_in_group("archers") or body.has_method("apply_hit"):
		_detonate(global_position, body)
	elif body is StaticBody3D:
		_detonate(global_position, null)


func _detonate(pos: Vector3, direct_target: Node) -> void:
	if _resolved:
		return
	_resolved = true

	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		if not astra_id.is_empty():
			audio.play_sfx(str(astra_data.get("sfx_id", "hit_impact")), randf_range(0.96, 1.04), -1.0)
		elif direct_target != null:
			audio.play_sfx("hit_impact", randf_range(0.94, 1.08), -2.0)

	if vfx_spawner and vfx_spawner.has_method("spawn_impact"):
		vfx_spawner.spawn_impact(get_parent(), astra_id if not astra_id.is_empty() else "arrow", pos)

	var hit_any := false
	if direct_target != null and direct_target.has_method("apply_hit"):
		direct_target.apply_hit(damage, astra_id, astra_data, global_position, direction, is_crit, owner_archer)
		hit_target.emit(direct_target, damage, astra_id, pos)
		hit_any = true

	# AoE splash check for Astras
	if aoe_radius > 0.0:
		var tree := get_tree()
		if tree:
			for candidate in tree.get_nodes_in_group("archers"):
				if candidate == owner_archer or candidate == direct_target:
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
