extends SceneTree
# Separate native visual diagnostic; same camera/light/plane for both exact source clip alternatives.
const D1=preload("res://floor_adapt_death1.gd")
const D2=preload("res://floor_adapt_death2.gd")
const GLB1="res://Ortnok-Medium-Source-CombatSamples.glb"
const GLB2="res://Ortnok-Medium-Source-CombatSamples-Death2.glb"
const P1="res://floor-offset-proof-death1.json"
const P2="res://floor-offset-proof-death2.json"
var out:=OS.get_environment("ORTNOK_FLOOR_AB_OUT")
func _initialize():
	call_deferred("run")
func fail(reason: String):
	push_error("ORTNOK_FLOOR_AB_HOLD "+reason)
	quit(2)
func label(parent: CanvasLayer, text: String, at: Vector2, size: int):
	var l:=Label.new()
	l.text=text
	l.position=at
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_outline_color",Color.BLACK)
	l.add_theme_constant_override("outline_size",5)
	parent.add_child(l)
func run():
	if DisplayServer.get_name()=="headless" or out.is_empty() or FileAccess.get_sha256(GLB1)!=D1.SOURCE_SHA or FileAccess.get_sha256(GLB2)!=D2.SOURCE_SHA or FileAccess.get_sha256(P1)!=D1.PROOF_SHA or FileAccess.get_sha256(P2)!=D2.PROOF_SHA:
		fail("actual graphics and exact paired source/offset files required");return
	DirAccess.make_dir_recursive_absolute(out)
	var studio:=Node3D.new()
	root.add_child(studio)
	var holders: Array[Node3D]=[]
	var models: Array[Node3D]=[]
	var aps: Array[AnimationPlayer]=[]
	for i in 2:
		var holder:=Node3D.new()
		holder.position.x=-1.7 if i==0 else 1.7
		studio.add_child(holder)
		holders.append(holder)
		var pack=load(GLB1 if i==0 else GLB2) as PackedScene
		if pack==null:
			fail("source scene import");return
		var model=pack.instantiate() as Node3D
		holder.add_child(model)
		models.append(model)
		var players=model.find_children("*","AnimationPlayer",true,false)
		if players.size()!=1:
			fail("source animation player");return
		aps.append(players[0])
	await process_frame
	if not D1.install(models[0],aps[0],P1) or not D2.install(models[1],aps[1],P2):
		fail("exact source root-only visual adaptation");return
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("#34383b")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color(.9,.9,.9)
	world.environment.ambient_light_energy=.7
	world.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	studio.add_child(world)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-36,-16,0)
	key.light_energy=1.3
	studio.add_child(key)
	# Only a diagnostic rendered plane; no collision body, no ground simulation.
	var floor:=MeshInstance3D.new()
	var pm:=PlaneMesh.new()
	pm.size=Vector2(10,10)
	floor.mesh=pm
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#858585")
	mat.roughness=1.0
	floor.material_override=mat
	studio.add_child(floor)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=3.8
	studio.add_child(cam)
	cam.position=Vector3(0,2.7,7.8)
	cam.look_at(Vector3(0,.65,0))
	cam.current=true
	var overlay:=CanvasLayer.new()
	root.add_child(overlay)
	label(overlay,"DEATH1 / ADAPTED",Vector2(112,17),24)
	label(overlay,"DEATH2 / ADAPTED",Vector2(622,17),24)
	label(overlay,"Original source poses | derived root-Y floor clearance only | no physics/contact claim",Vector2(10,690),17)
	var p1=JSON.parse_string(FileAccess.get_file_as_string(P1))
	var p2=JSON.parse_string(FileAccess.get_file_as_string(P2))
	aps[0].play("death1")
	aps[1].play("death2")
	aps[0].pause()
	aps[1].pause()
	var captures=[]
	for i in 39:
		var k=mini(i,30)
		var t=float(p1.source_keys[k].time_s)
		if absf(t-float(p2.source_keys[k].time_s))>.000001:
			fail("source key time mismatch");return
		for ap in aps:
			ap.seek(t,true)
			ap.advance(0.0)
		if absf(models[0].position.y-float(p1.source_keys[k].offset_y_m))>.000003 or absf(models[1].position.y-float(p2.source_keys[k].offset_y_m))>.000003:
			fail("actual source root offset mismatch");return
		await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		if im==null or im.is_empty() or im.get_size()!=Vector2i(1100,720) or im.save_png(out.path_join("%04d.png"%i))!=OK:
			fail("actual frame capture");return
		captures.append({"frame":i,"source_key":k,"nominal_time_s":t,"death1_y":models[0].position.y,"death2_y":models[1].position.y,"terminal_editorial_hold":i>30})
	var receipt={"status":"ACTUAL_NATIVE_GRAPHICAL_AB_CAPTURE","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"resolution":[1100,720],"frames":39,"nominal_source_fps":18,"source_key_frames":31,"terminal_hold_frames":8,"same_comparison_camera":true,"same_diagnostic_plane":true,"no_physical_collision":true,"no_art_approval":true,"original_clip_hashes":[D1.SOURCE_SHA,D2.SOURCE_SHA],"offset_proof_hashes":[D1.PROOF_SHA,D2.PROOF_SHA],"captures":captures}
	var f=FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	print(JSON.stringify(receipt))
	quit(0)
