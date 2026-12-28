extends SceneTree
# Portraits of the mace heroes from their models: -- <absolute icons dir>
func _init(): run()
func run():
	await process_frame
	for h in ["bhima","duryodhana"]:
		var vp=SubViewport.new();vp.size=Vector2i(512,512);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;vp.own_world_3d=true;vp.msaa_3d=3;root.add_child(vp)
		var warm=h=="bhima"
		var we=WorldEnvironment.new();var e=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color(.20,.10,.05) if warm else Color(.11,.06,.16);e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color(.75,.62,.5);e.ambient_light_energy=.55;e.tonemap_mode=Environment.TONE_MAPPER_FILMIC;we.environment=e;vp.add_child(we)
		for l in [[Vector3(-28,205,0),Color(1,.9,.75),1.5],[Vector3(-15,30,0),Color(1,.55,.25) if warm else Color(.65,.4,1),2.2],[Vector3(-10,120,0),Color(.7,.8,1),.4]]:
			var d=DirectionalLight3D.new();d.rotation_degrees=l[0];d.light_color=l[1];d.light_energy=l[2];vp.add_child(d)
		var rig=MaceRig.new();vp.add_child(rig);rig.setup(h)
		for i in 60: rig.advance(1.0/60,Vector3.ZERO,false,Vector3(0,0,-1)); await process_frame
		var c=rig.bone_position("head");var cam=Camera3D.new();vp.add_child(cam);cam.fov=26;cam.current=true;cam.look_at_from_position(c+Vector3(-.62,.02,-1.55),c+Vector3(.02,-.04,0))
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw; vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]+"/portrait_"+h+".png"); vp.queue_free()
	quit()
