extends SceneTree
# usage: --fixed-fps 60 --script tools/dev/mace_clips.gd -- hero out.png [side] clip:t,t,t ... : tiles exact clip moments.
func _init(): run()
func run():
	var a = OS.get_cmdline_user_args(); await process_frame
	var vp = SubViewport.new(); vp.size = Vector2i(330, 360); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var we = WorldEnvironment.new(); var e = Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.35, .33, .36); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.6, .62, .7); e.ambient_light_energy = .7; we.environment = e; vp.add_child(we)
	var l = DirectionalLight3D.new(); l.rotation_degrees = Vector3(-42, 200, 0); l.light_energy = 1.3; l.shadow_enabled = true; vp.add_child(l)
	var g = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(12, 12); g.mesh = pm; vp.add_child(g)
	var cam = Camera3D.new(); vp.add_child(cam); cam.fov = 40; cam.current = true
	cam.look_at_from_position(Vector3(4.2, 1.6, -.6) if "side" in a else Vector3(2.6, 1.8, -3.5), Vector3(0, 1.1, -.2))
	var rig = MaceRig.new(); vp.add_child(rig); rig.setup(a[0]); rig.tree.active = false; rig.pose.look_weight = 0.0
	var tiles = []
	RenderingServer.render_loop_enabled = false
	for spec in a.slice(2):
		if not ":" in spec: continue
		for t in spec.get_slice(":", 1).split(","):
			rig.player.play(spec.get_slice(":", 0)); rig.player.seek(float(t), true); rig.player.pause()
			for i in 5: await process_frame
			RenderingServer.render_loop_enabled = true; await process_frame; await RenderingServer.frame_post_draw
			tiles.append(vp.get_texture().get_image()); RenderingServer.render_loop_enabled = false
	var W = vp.size.x; var H = vp.size.y; var n = 6; var out = Image.create(W * n, H * int(ceil(tiles.size() / float(n))), false, tiles[0].get_format())
	for i in tiles.size(): out.blit_rect(tiles[i], Rect2i(0, 0, W, H), Vector2i((i % n) * W, (i / n) * H))
	out.save_png(a[1]); quit()
