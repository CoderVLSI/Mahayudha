extends SceneTree
## Photographs the heroes for their menu portraits; portraits.py paints them.
## Render loop is off while waiting: needs --fixed-fps.
## xvfb-run godot4 --path godot --rendering-driver opengl3 --fixed-fps 60 --script <this file> -- <out dir>

const RIM := {"arjuna": Color(0.45, 0.65, 1.0), "karna": Color(1.0, 0.5, 0.2), "bhishmacharya": Color(0.65, 0.85, 1.0), "dronacharya": Color(1.0, 0.65, 0.3), "kripacharya": Color(0.35, 1.0, 0.65)}

func _init() -> void:
	run()

func lamp(w: Node, turn: Vector3, energy: float, color: Color) -> void:
	var d := DirectionalLight3D.new()
	d.rotation_degrees = turn
	d.light_energy = energy
	d.light_color = color
	d.shadow_enabled = energy > 1.0 and turn.y < 90
	d.directional_shadow_max_distance = 6.0
	w.add_child(d)

func run() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false
	for h: String in RIM:
		var v := SubViewport.new()
		v.size = Vector2i(1536, 1536)
		v.own_world_3d = true
		v.transparent_bg = true
		v.msaa_3d = Viewport.MSAA_4X
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(v)
		var e := WorldEnvironment.new()
		e.environment = Environment.new()
		e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.environment.ambient_light_color = Color(0.6, 0.65, 0.85)
		e.environment.ambient_light_energy = 0.42
		v.add_child(e)
		lamp(v, Vector3(-32, -42, 0), 1.25, Color(1.0, 0.90, 0.78))
		lamp(v, Vector3(-12, 148, 0), 1.6, RIM[h])
		lamp(v, Vector3(-20, 215, 0), 1.0, Color(1.0, 0.75, 0.45))
		var r := HeroRig.new()
		v.add_child(r)
		r.setup(h)
		r.rotation.y = PI + 0.30
		r.bow.visible = false
		for i in 20:
			r.update_state(1.0 / 60.0, Vector3.ZERO, true, false, 0.0, Vector3(0, 0, 1), Vector3(-0.05, 0.0, 1))
			await process_frame
		var head: Vector3 = (r.skeleton.global_transform * r.skeleton.get_bone_global_pose(r.skeleton.find_bone("head"))).origin
		var c := Camera3D.new()
		c.fov = 26.0
		v.add_child(c)
		c.look_at_from_position(head + Vector3(0.0, -0.02, 1.33), head + Vector3(0.0, -0.03, 0.0))
		c.make_current()
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		v.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + h + ".png")
		RenderingServer.render_loop_enabled = false
		v.free()
	quit()
