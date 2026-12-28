extends SceneTree
# -- out.png hero hero ...  rows: hero; cols: face, 3/4 face, profile, aim close, back, side
var vp;var cam;var rig;var shots=[]
func _init(): run()
func step(n,drawing=false):
	for i in n:
		rig.update_state(1.0/60,Vector3.ZERO,true,drawing,1.0 if drawing else 0.0,Vector3(0,0,-1),Vector3(0,0,-1)); await process_frame
func shot(p,t,f):
	cam.fov=f;cam.look_at_from_position(p,t); RenderingServer.render_loop_enabled=true
	for i in 3: await step(1,shots.size()%6==3)
	await RenderingServer.frame_post_draw; shots.append(vp.get_texture().get_image()); RenderingServer.render_loop_enabled=false
func run():
	var a=OS.get_cmdline_user_args(); await process_frame
	vp=SubViewport.new();vp.size=Vector2i(380,480);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;vp.own_world_3d=true;vp.msaa_3d=2;root.add_child(vp)
	var we=WorldEnvironment.new();var e=Environment.new();e.background_mode=Environment.BG_SKY;var sk=Sky.new();var pm=ProceduralSkyMaterial.new();pm.sky_top_color=Color(.35,.42,.55);pm.sky_horizon_color=Color(.8,.68,.55);pm.ground_horizon_color=Color(.6,.5,.4);pm.ground_bottom_color=Color(.3,.24,.18);sk.sky_material=pm;e.sky=sk;e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_energy=.8;e.tonemap_mode=Environment.TONE_MAPPER_FILMIC;we.environment=e;vp.add_child(we)
	var l=DirectionalLight3D.new();l.rotation_degrees=Vector3(-38,205,0);l.light_energy=1.2;l.shadow_enabled=true;l.directional_shadow_max_distance=12;vp.add_child(l)
	cam=Camera3D.new();cam.near=.02;vp.add_child(cam);cam.current=true;RenderingServer.render_loop_enabled=false
	for h in a.slice(1):
		rig=HeroRig.new();vp.add_child(rig);rig.setup(h);await step(50)
		var c=rig.bone_position("head")+Vector3(0,.09,-.05)
		await shot(c+Vector3(0,0,-1.3),c,17);await shot(c+Vector3(.75,.05,-1.05),c,17);await shot(c+Vector3(1.3,0,-.1),c,17)
		await step(40,true);await shot(Vector3(1.5,1.6,-1.7),Vector3(0,1.4,-.3),40);await step(60)
		await shot(Vector3(-.9,1.4,3),Vector3(0,1.0,0),40);await shot(Vector3(3.1,1.2,.2),Vector3(0,1.0,0),38)
		rig.free()
	var out=Image.create(380*6,480*(a.size()-1),false,shots[0].get_format())
	for i in shots.size(): out.blit_rect(shots[i],Rect2i(0,0,380,480),Vector2i((i%6)*380,i/6*480))
	out.save_png(a[0]);quit()
