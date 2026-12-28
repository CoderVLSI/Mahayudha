extends SceneTree
# usage: -- hero out.png : drives HeroRig through gameplay states and tiles the captures.
# The render loop is off except for the last frames before each shot; needs --fixed-fps 60, remove if GPU particles are used.
var rig; var vp; var cam; var tiles=[]
func _init(): run()
func step(n, v=Vector3.ZERO, ground=true, drawing=false, ratio=0.0, aim=Vector3(0,0.05,-1)):
	for i in n:
		if i==n-3: RenderingServer.render_loop_enabled=true
		rig.update_state(1.0/60,v,ground,drawing,ratio,aim.normalized(),Vector3(0,0,-1))
		await process_frame
	await RenderingServer.frame_post_draw
	tiles.append(vp.get_texture().get_image()); RenderingServer.render_loop_enabled=false
func run():
	var a=OS.get_cmdline_user_args()
	await process_frame
	vp=SubViewport.new(); vp.size=Vector2i(400,520); vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS; vp.own_world_3d=true; root.add_child(vp)
	var we=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.35,.33,.36); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color(.6,.62,.7); e.ambient_light_energy=.7; we.environment=e; vp.add_child(we)
	var l=DirectionalLight3D.new(); l.rotation_degrees=Vector3(-42,200,0); l.light_energy=1.3; l.shadow_enabled=true; vp.add_child(l)
	var g=MeshInstance3D.new(); var pm=PlaneMesh.new(); pm.size=Vector2(12,12); g.mesh=pm; vp.add_child(g)
	cam=Camera3D.new(); vp.add_child(cam); cam.fov=36; cam.look_at_from_position(Vector3(2.5,1.7,-3.4),Vector3(0,1.0,0)); cam.current=true
	rig=HeroRig.new(); vp.add_child(rig); print("setup ",rig.setup(a[0]))
	RenderingServer.render_loop_enabled=false
	await step(60)
	await step(50,Vector3(0,0,-8)); await step(50,Vector3(7,0,0)); await step(60,Vector3(0,0,-2))
	await step(50,Vector3.ZERO,true,true,1.0); await step(20,Vector3(-3,0,0),true,true,1.0,Vector3(0,.45,-1))
	rig.release(); await step(7); rig.reload(1.25); await step(30)
	rig.dodge(Vector3(0,0,-1)); await step(14); rig.fire("cast"); await step(38); rig.set_state("victory"); await step(70); rig._state="alive"; rig.set_state("death"); await step(110)
	var W=vp.size.x; var H=vp.size.y; var out=Image.create(W*6,H*2,false,tiles[0].get_format())
	for i in tiles.size(): out.blit_rect(tiles[i],Rect2i(0,0,W,H),Vector2i((i%6)*W,(i/6)*H))
	out.save_png(a[1]); quit()
