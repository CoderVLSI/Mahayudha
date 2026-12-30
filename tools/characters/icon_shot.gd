extends SceneTree
## Photographs Krishna blowing the Panchajanya; app_icon.py makes the game's icon of it.
## xvfb-run godot4 --path godot --rendering-driver opengl3 --fixed-fps 60 --script <this file> -- <out.png> [yaw] [fov] [camera height] [aim right] [gaze up] [lean back]

func _init() -> void:
	run()

func lamp(w: Node, turn: Vector3, energy: float, color: Color) -> void:
	var d := DirectionalLight3D.new()
	d.rotation_degrees = turn
	d.light_energy = energy
	d.light_color = color
	w.add_child(d)

func run() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	var yaw := float(a[1]) if a.size() > 1 else -1.25
	var v := SubViewport.new()
	v.size = Vector2i(2048, 2048)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(v)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.7, 0.72, 0.9)
	e.environment.ambient_light_energy = 0.5
	v.add_child(e)
	lamp(v, Vector3(-28, -38, 0), 1.35, Color(1.0, 0.92, 0.80))
	lamp(v, Vector3(-12, 148, 0), 1.7, Color(1.0, 0.72, 0.32))
	lamp(v, Vector3(-20, 215, 0), 1.2, Color(1.0, 0.78, 0.45))
	var r := HeroRig.new()
	v.add_child(r)
	r.setup("krishna")
	r.rotation = Vector3(float(a[6]) if a.size() > 6 else 0.25, PI + yaw, 0.0)
	var gaze := float(a[5]) if a.size() > 5 else 1.2
	WarGear.conch(r)
	r.pose.blow = 1.0
	for i in 90:
		var ahead := (-r.global_basis.z + r.global_basis.y * gaze).normalized()
		r.pose.look_weight = 1.1
		r.update_state(1.0 / 60.0, Vector3.ZERO, true, false, 0.0, ahead, ahead)
		await process_frame
	var head: Vector3 = (r.skeleton.global_transform * r.skeleton.get_bone_global_pose(r.skeleton.find_bone("head"))).origin
	var c := Camera3D.new()
	c.fov = float(a[2]) if a.size() > 2 else 44.0
	v.add_child(c)
	var up := float(a[3]) if a.size() > 3 else 0.0
	var side := float(a[4]) if a.size() > 4 else -0.12
	c.look_at_from_position(head + Vector3(side, up - 0.05, 1.6), head + Vector3(side, up, 0.0))
	c.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png(a[0])
	quit()
