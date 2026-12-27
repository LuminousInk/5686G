extends SceneTree
const F=preload("res://source_visual_tag_follower.gd")
const GLB="res://Ortnok-Ranged-OriginalHeldVisual.glb"
const TAG="res://visual-tag-data.json"
const FIXTURE="res://native-visual-fixture.json"
const FIXTURE_SHA="698efefe5164bd584b65e077772e8a14735f1246189a8cf0b6c9309c624b6b5d"
func _initialize():
	call_deferred("run")
func fail(message:String):
	push_error("ORIGINAL_HELD_VISUAL_HOLD "+message)
	quit(2)
func run():
	if FileAccess.get_sha256(GLB)!=F.GLB_SHA or FileAccess.get_sha256(FIXTURE)!=FIXTURE_SHA:
		fail("source asset/fixture pin");return
	var d=F.load_data(TAG)
	if d.is_empty():
		fail("source tag pin");return
	var fixture=JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var packed=load(GLB) as PackedScene
	if packed==null:
		fail("source asset import");return
	var model=packed.instantiate() as Node3D
	root.add_child(model)
	await process_frame
	var meshes=model.find_children("*","MeshInstance3D",true,false)
	var players=model.find_children("*","AnimationPlayer",true,false)
	if meshes.size()!=3 or players.size()!=1 or not model.find_children("*","CollisionObject3D",true,false).is_empty() or not model.find_children("*","CollisionShape3D",true,false).is_empty():
		fail("visual-only native scene inventory");return
	var prop=model.find_child("OriginalHeldVisualTag",true,false) as MeshInstance3D
	var ap=players[0] as AnimationPlayer
	if prop==null or prop.get_parent()!=model or ap.get_animation_list().size()!=5:
		fail("source visual attachment parent/clip inventory");return
	var source_mesh=prop.mesh as ArrayMesh
	if source_mesh==null or source_mesh.get_surface_count()!=1 or prop.skin!=null:
		fail("unexpected source visual mesh");return
	var ar=source_mesh.surface_get_arrays(0)
	var points=ar[Mesh.ARRAY_VERTEX]
	var uv=ar[Mesh.ARRAY_TEX_UV]
	var indices=ar[Mesh.ARRAY_INDEX]
	var mat=source_mesh.surface_get_material(0) as StandardMaterial3D
	if points.size()!=248 or indices.size()!=744 or uv.size()!=248 or mat==null or mat.albedo_texture==null or mat.albedo_texture.get_size()!=Vector2(256,256) or not mat.emission_enabled or mat.emission_texture==null or mat.emission_texture.get_size()!=Vector2(256,256):
		fail("source visual native topology/material");return
	var mapping:Array[int]=[]
	var peak_rest:=0.0
	var peak_uv:=0.0
	for i in points.size():
		var best=INF
		var found=-1
		for k in fixture.local_positions.size():
			var error=points[i].distance_to(F.vec(fixture.local_positions[k]))
			var tuv=Vector2(float(fixture.uv[k][0]),float(fixture.uv[k][1]))
			if error<best and uv[i].distance_to(tuv)<.000001:
				best=error
				found=k
		if found<0 or best>.000001:
			fail("native source visual vertex+UV exact mapping");return
		var expected_uv=Vector2(float(fixture.uv[found][0]),float(fixture.uv[found][1]))
		peak_rest=maxf(peak_rest,best)
		peak_uv=maxf(peak_uv,uv[i].distance_to(expected_uv))
		mapping.append(found)
	var peak_world:=0.0
	var sample_count:=0
	var checked:=0
	var previous:=""
	var hidden_count:=0
	for sample in fixture.samples:
		var clip=String(sample.clip)
		if clip!=previous:
			var a=ap.get_animation(clip)
			if a==null or a.get_track_count()!=106:
				fail("original body/head tracks changed");return
			a.loop_mode=Animation.LOOP_LINEAR if clip in ["stand1","walk1"] else Animation.LOOP_NONE
			ap.play(clip)
			ap.pause()
			previous=clip
		ap.seek(float(sample.time),true)
		ap.advance(0)
		if not F.sync(prop,ap,d,true) or not prop.visible:
			fail("missing visible source interpolation "+clip);return
		prop.force_update_transform()
		for i in points.size():
			var got=prop.global_transform*points[i]
			var expected=F.vec(sample.positions[mapping[i]])
			var error=got.distance_to(expected)
			peak_world=maxf(peak_world,error)
			if error>.000005:
				fail("source visual tag position differs "+clip+" t="+str(sample.time)+" error="+str(error));return
			checked+=1
		sample_count+=1
	for clip in F.HIDDEN:
		var a=ap.get_animation(clip)
		if a==null or a.get_track_count()!=106:
			fail("source death track inventory changed");return
		ap.play(clip)
		ap.pause()
		for time in [0.0,a.length*.5,a.length]:
			ap.seek(time,true)
			ap.advance(0)
			if not F.sync(prop,ap,d,true) or prop.visible:
				fail("author hides held visual when dead");return
			hidden_count+=1
	if sample_count!=91 or checked!=22568 or hidden_count!=6:
		fail("incomplete source visual key/subframe coverage");return
	print("ORIGINAL_HELD_VISUAL_NATIVE_PASS ",JSON.stringify({"source_glb_sha":F.GLB_SHA,"visual_tag_data_sha":F.TAG_SHA,"native_visual_vertices":points.size(),"native_visual_triangles":248,"source_visible_key_and_subframe_samples":sample_count,"full_native_visual_vertex_comparisons":checked,"hidden_death_samples":hidden_count,"peak_native_visual_local_error_m":peak_rest,"peak_native_visual_uv_error":peak_uv,"peak_native_visual_tag_position_error_m":peak_world,"body_tracks_unchanged":true,"visual_only":true,"graphics_or_gameplay_contact_verified":false}))
	quit(0)
