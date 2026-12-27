extends SceneTree
func _initialize():
	call_deferred("run")
func fail(message: String):
	push_error(message)
	quit(2)
func run():
	var out=OS.get_environment("ORTNOK_VIEW_OUT")
	if out.is_empty() or RenderingServer.get_current_rendering_method()!="mobile":
		fail("explicit Mobile renderer and output directory required")
		return
	var packed=load("res://Ortnok-Medium-Source-CombatSamples.glb") as PackedScene
	if packed==null:
		fail("source scene unavailable")
		return
	var studio=Node3D.new()
	root.add_child(studio)
	var model=packed.instantiate()
	studio.add_child(model)
	var meshes=model.find_children("*","MeshInstance3D",true,false)
	var players=model.find_children("*","AnimationPlayer",true,false)
	var skeletons=model.find_children("*","Skeleton3D",true,false)
	if meshes.size()!=2 or players.size()!=1 or skeletons.size()!=0:
		fail("source morph scene inventory changed")
		return
	var counts={}
	for mi in meshes:
		var m=mi.mesh as ArrayMesh
		var name=str(mi.name)
		if m==null or m.get_surface_count()!=1 or m.get_blend_shape_count()!=53:
			fail("source morph inventory changed")
			return
		var a=m.surface_get_arrays(0)
		var mat=m.surface_get_material(0) as StandardMaterial3D
		if mat==null or mat.albedo_texture==null or mat.normal_enabled:
			fail("source diffuse-only material policy changed")
			return
		counts[name]={"vertices":a[Mesh.ARRAY_VERTEX].size(),"triangles":int(a[Mesh.ARRAY_INDEX].size()/3),"morph_targets":53,"texture_width":mat.albedo_texture.get_width(),"texture_height":mat.albedo_texture.get_height()}
	if not counts.has("body") or not counts.has("head") or counts.body.vertices!=807 or counts.body.triangles!=1028 or counts.head.vertices!=172 or counts.head.triangles!=194:
		fail("source topology changed")
		return
	for k in counts:
		if counts[k].texture_width!=512 or counts[k].texture_height!=512:
			fail("source texture dimensions changed")
			return
	var player=players[0] as AnimationPlayer
	if player.get_animation_list().size()!=5 or not player.has_animation("stand0") or not player.has_animation("walk0") or not player.has_animation("shoot_melee") or not player.has_animation("death1") or not player.has_animation("dead1"):
		fail("source clips changed")
		return
	var world=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("#303337")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color(.86,.86,.86)
	world.environment.ambient_light_energy=.65
	world.environment.tonemap_mode=Environment.TONE_MAPPER_AGX
	studio.add_child(world)
	var key=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-30,-22,0)
	key.light_energy=1.25
	studio.add_child(key)
	var fill=OmniLight3D.new()
	fill.position=Vector3(-3,2.1,3)
	fill.light_energy=.45
	studio.add_child(fill)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.7
	studio.add_child(camera)
	camera.position=Vector3(2.0,1.5,3.5)
	camera.look_at(Vector3(0,1.0,0))
	camera.current=true
	var rows=[]
	var descs=[["stand0",2.0,12.0,24,true,1.0],["walk0",16.0/22.0,22.0,32,true,22.0],["shoot_melee",4.0/10.0,10.0,5,false,10.0],["death1",30.0/18.0,18.0,31,false,18.0],["dead1",1.0/18.0,18.0,1,true,18.0]]
	for desc in descs:
		var clip: String=desc[0]
		var duration: float=desc[1]
		var fps: float=desc[2]
		var samples: int=desc[3]
		var loop: bool=desc[4]
		var authored_fps: float=desc[5]
		var anim=player.get_animation(clip)
		if abs(anim.length-duration)>0.0001:
			fail("source clip time changed")
			return
		var importer_loop=anim.loop_mode
		anim.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		var folder=out.path_join(clip)
		DirAccess.make_dir_recursive_absolute(folder)
		if clip in ["death1","dead1"]:
			camera.size=3.6
			camera.look_at(Vector3(0,0.65,0))
		else:
			camera.size=2.7
			camera.look_at(Vector3(0,1.0,0))
		player.play(clip)
		player.pause()
		for i in samples:
			var t= fmod(float(i)/fps,duration) if loop else minf(float(i)/fps,duration)
			player.seek(t,true)
			player.advance(0.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image()
			if im==null or im.is_empty() or im.get_width()!=800 or im.get_height()!=720 or im.save_png(folder.path_join("%04d.png"%i))!=OK:
				fail("native frame missing or wrong size")
				return
		rows.append({"name":clip,"source_key_span_or_period":duration,"captured_seconds":float(samples)/fps,"frames":samples,"sample_fps":fps,"author_anm_fps":authored_fps,"original_runtime_integer_ms":int(1000.0/authored_fps),"folder":clip,"importer_loop":importer_loop,"source_loop_explicit":loop})
	var receipt={"status":"NATIVE_MOBILE_SOURCE_VIEW_PASS","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"mesh_counts":counts,"source_clips":rows,"native_source_only":true,"source_diffuse_only":true,"whole_gameplay_or_phone_test":false}
	var f=FileAccess.open(out.path_join("render-receipt.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	print(JSON.stringify(receipt))
	quit(0)
