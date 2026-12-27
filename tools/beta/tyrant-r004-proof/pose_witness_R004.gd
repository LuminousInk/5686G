extends SceneTree

const GLB_SHA="7189699b863e83599091ad7f69e0e8e9529aafc6586e3796742c01020141f55f"
const SOURCE_SHA="381ab456bdf931a40fed2cef33a4492c7006d45a2b4010d073cd92d4aa14855e"
const REST_TOL=0.0005
const WEIGHT_TOL=0.0002
const POSE_TOL=0.001
const UV_TOL=0.000001
var bad:=0

func _initialize():
	call_deferred("run")

func need(ok:bool,message:String)->void:
	if not ok:
		bad+=1
		push_error(message)

func v3(a:Array)->Vector3:
	return Vector3(a[0],a[1],a[2])

func weight_dict(arr:Array,index:int,names:Array,stride:int)->Dictionary:
	var result:={}
	for j in stride:
		var w:float=arr[Mesh.ARRAY_WEIGHTS][index*stride+j]
		if w>0.000001:
			var id:int=arr[Mesh.ARRAY_BONES][index*stride+j]
			if id<0 or id>=names.size():
				return {}
			var n:String=names[id]
			result[n]=result.get(n,0.0)+w
	return result

func matches_weights(actual:Dictionary,source:Array)->bool:
	if actual.size()!=source.size():
		return false
	for pair in source:
		if not actual.has(pair[0]) or absf(float(actual[pair[0]])-float(pair[1]))>WEIGHT_TOL:
			return false
	return true

func run():
	var ref=JSON.parse_string(FileAccess.get_file_as_string("res://source-pose-reference.json"))
	if not ref is Dictionary or ref.get("source_sha256")!=SOURCE_SHA or ref.get("glb_sha256")!=GLB_SHA or FileAccess.get_sha256("res://Tyrant-R004-Source-Material.glb")!=GLB_SHA:
		push_error("wrong exact source reference or GLB")
		quit(2)
		return
	# Distinct native runtime import; no editor post-import Animation.optimize().
	var document:=GLTFDocument.new()
	var state:=GLTFState.new()
	var error:=document.append_from_file(ProjectSettings.globalize_path("res://Tyrant-R004-Source-Material.glb"),state)
	if error!=OK:
		push_error("native runtime GLTF append failed "+str(error))
		quit(2)
		return
	var scene:=document.generate_scene(state,120.0,false,false)
	if scene==null:
		push_error("native runtime GLTF scene failed")
		quit(2)
		return
	root.add_child(scene)
	await process_frame
	var skels=scene.find_children("*","Skeleton3D",true,false)
	var players=scene.find_children("*","AnimationPlayer",true,false)
	var meshes=scene.find_children("*","MeshInstance3D",true,false)
	need(skels.size()==1 and players.size()==1 and meshes.size()==2,"native scene topology")
	if bad:quit(2);return
	var sk:Skeleton3D=skels[0]
	var player:AnimationPlayer=players[0]
	need(sk.get_bone_count()==63,"63 actual bones")
	var bone_map:={}
	for i in sk.get_bone_count():
		bone_map[String(sk.get_bone_name(i))]=i
	for i in ref.bones.size():
		var name:String=ref.bones[i]
		if not bone_map.has(name):
			need(false,"source bone missing "+name)
			continue
		var parent:int=sk.get_bone_parent(bone_map[name])
		var expected_parent:int=ref.parents[i]
		need(parent==-1 if expected_parent==-1 else (parent>=0 and String(sk.get_bone_name(parent))==ref.bones[expected_parent]),"source hierarchy "+name)
	if bad:
		print("NATIVE_BONES ",JSON.stringify(bone_map))
		quit(2)
		return
	var expected_clips:Array=ref.clips.keys()
	expected_clips.sort()
	var native_clips:Array=[]
	for n in player.get_animation_list():native_clips.append(String(n))
	native_clips.sort()
	need(native_clips==expected_clips,"exact native clip set")
	var role_meshes:Array=[]
	var max_rest:=0.0
	var max_uv:=0.0
	var all_sampled:={}
	for role in ref.roles:
		var match_mesh:MeshInstance3D
		for m in meshes:
			if m.mesh.get_surface_count()==1 and m.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()==int(role.triangles)*3:
				match_mesh=m
		need(match_mesh!=null,"native role mesh triangle count "+role.role)
		if match_mesh==null:continue
		var mesh:MeshInstance3D=match_mesh
		need(String(mesh.name)==role.role,"exact native role name "+String(mesh.name))
		var mat=mesh.mesh.surface_get_material(0)
		need(mat is StandardMaterial3D and mat.albedo_texture!=null and mat.albedo_texture.get_size()==Vector2(2048,2048) and mat.normal_texture!=null and mat.normal_texture.get_size()==Vector2(2048,2048),"native source 2K diffuse and normal texture roles")
		var skin:Skin=mesh.skin
		need(skin!=null and skin.get_bind_count()==63,"native named skin binds")
		if skin==null:continue
		var bind_names:Array=[]
		var bind_bones:Array=[]
		var bind_poses:Array=[]
		for i in skin.get_bind_count():
			var name:=String(skin.get_bind_name(i))
			var bone:=sk.find_bone(name) if not name.is_empty() else skin.get_bind_bone(i)
			if bone<0 or bone>=sk.get_bone_count():
				need(false,"unresolved skin bind "+str(i))
				break
			bind_names.append(String(sk.get_bone_name(bone)))
			bind_bones.append(bone)
			bind_poses.append(skin.get_bind_pose(i))
		if bind_bones.size()!=63:continue
		var arr:Array=mesh.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var stride:=int(arr[Mesh.ARRAY_WEIGHTS].size()/float(verts.size()))
		need((stride==4 or stride==8) and arr[Mesh.ARRAY_BONES].size()==arr[Mesh.ARRAY_WEIGHTS].size(),"actual native influence stride")
		var matches:Array=[]
		for sample in role.samples:
			var rest:=v3(sample.rest)
			var source_uv:=Vector2(sample.uv[0],sample.uv[1])
			var index:=-1
			var best:=REST_TOL
			var best_uv:=INF
			var nearest_uv:=INF
			var candidates:=0
			var exact_candidates:=0
			for j in verts.size():
				var err:=verts[j].distance_to(rest)
				if err>REST_TOL:continue
				if not matches_weights(weight_dict(arr,j,bind_names,stride),sample.weights):
					continue
				candidates+=1
				var uv:Vector2=arr[Mesh.ARRAY_TEX_UV][j]
				var uv_err:=uv.distance_to(source_uv)
				nearest_uv=minf(nearest_uv,uv_err)
				if uv_err>UV_TOL:continue
				exact_candidates+=1
				if index<0 or err<best or (err==best and uv_err<best_uv):
					best=err
					best_uv=uv_err
					index=j
			print("NATIVE_UV_MAPPING ",JSON.stringify({"role":role.role,"source_index":sample.index,
				"native_index":index,"position_weight_candidates":candidates,"uv_matching_candidates":exact_candidates,
				"nearest_uv_error":nearest_uv if candidates>0 else -1}))
			if index<0:
				need(false,"unmatched source position/weight/UV vertex "+role.role+" "+str(sample.index)+" nearest UV "+str(nearest_uv))
				continue
			max_rest=maxf(max_rest,best)
			max_uv=maxf(max_uv,best_uv)
			need(best_uv<=UV_TOL,"source UV exceeds strict tolerance")
			for pair in sample.weights:all_sampled[pair[0]]=true
			var influence:Array=[]
			for j in stride:
				var weight:float=arr[Mesh.ARRAY_WEIGHTS][index*stride+j]
				if weight<=0.000001:continue
				var bind:int=arr[Mesh.ARRAY_BONES][index*stride+j]
				influence.append([bind_bones[bind],bind_poses[bind]*verts[index],weight])
			matches.append(influence)
		need(matches.size()==role.samples.size(),"all native source samples resolved")
		role_meshes.append({"mesh":String(mesh.name),"samples":matches,"native_vertices":verts.size(),"triangles":role.triangles,"binds":skin.get_bind_count()})
	need(role_meshes.size()==2 and all_sampled.size()==int(ref.weighted_bones),"all 37 weighted source bones sampled")
	if bad:
		print("TYRANT_NATIVE_POSE_HOLD_MAPPING ",bad)
		quit(2)
		return
	var per_clip:={}
	var max_pose:=0.0
	var samples_checked:=0
	var frames_checked:=0
	var sum_sq:=0.0
	for name in expected_clips:
		var expected:Dictionary=ref.clips[name]
		var anim:Animation=player.get_animation(name)
		var fps:float=expected.fps
		need(absf(anim.length-float(expected.duration))<0.00001,"authored duration "+name)
		var key_counts:Array=[]
		var max_key_grid:=0.0
		for track in anim.get_track_count():
			var count:int=anim.track_get_key_count(track)
			key_counts.append(count)
			for k in count:
				var when:float=anim.track_get_key_time(track,k)
				max_key_grid=maxf(max_key_grid,absf(when*fps-roundf(when*fps))/fps)
		# Constant tracks may be removed by the original editor import.
		# Sampling every authored source time is the acceptance gate, not native key count.
		var clip_max:=0.0
		var clip_sum:=0.0
		var clip_count:=0
		player.play(name)
		for frame in int(expected.frames):
			player.seek(float(frame)/fps,true)
			sk.force_update_all_bone_transforms()
			var poses:Array=[]
			for bone in sk.get_bone_count():poses.append(sk.global_transform*sk.get_bone_global_pose(bone))
			for role_id in 2:
				var samples:Array=role_meshes[role_id].samples
				for j in samples.size():
					var point:=Vector3.ZERO
					for influence in samples[j]:
						point+=(poses[influence[0]]*influence[1])*float(influence[2])
					var target:=v3(expected.positions[frame][role_id][j])
					var err:=point.distance_to(target)
					clip_max=maxf(clip_max,err)
					clip_sum+=err*err
					clip_count+=1
			frames_checked+=1
		max_pose=maxf(max_pose,clip_max)
		samples_checked+=clip_count
		sum_sq+=clip_sum
		key_counts.sort()
		per_clip[name]={"frames":expected.frames,"fps":fps,"native_duration":anim.length,"native_tracks":anim.get_track_count(),"min_keys":key_counts.front(),"max_keys":key_counts.back(),"native_key_grid_max_s":max_key_grid,"max_position_error_m":clip_max,"rms_position_error_m":sqrt(clip_sum/clip_count),"samples":clip_count}
		print("NATIVE_CLIP ",name," ",JSON.stringify(per_clip[name]))
		need(clip_max<=POSE_TOL,"source sampled pose mismatch "+name+" max="+str(clip_max))
	need(frames_checked==970 and samples_checked==37830,"all actual 970 frames x39 source samples")
	var result={"status":"PASS_TYRANT_NATIVE_SOURCE_WEIGHTED_POSES" if bad==0 else "HOLD_TYRANT_NATIVE_SOURCE_WEIGHTED_POSES",
		"glb_sha256":GLB_SHA,"source_sha256":SOURCE_SHA,"native_import":"GLTFDocument runtime generate_scene(state,120,false,false)",
		"bones":sk.get_bone_count(),"weighted_bones":all_sampled.size(),"frames":frames_checked,"samples":samples_checked,
		"max_rest_position_error_m":max_rest,"max_uv_sample_error":max_uv,"uv_tolerance":UV_TOL,"max_pose_position_error_m":max_pose,"rms_pose_position_error_m":sqrt(sum_sq/maxi(samples_checked,1)),"pose_tolerance_m":POSE_TOL,
		"roles":[{"mesh":role_meshes[0].mesh,"triangles":role_meshes[0].triangles,"native_vertices":role_meshes[0].native_vertices,"binds":role_meshes[0].binds},{"mesh":role_meshes[1].mesh,"triangles":role_meshes[1].triangles,"native_vertices":role_meshes[1].native_vertices,"binds":role_meshes[1].binds}],"clips":per_clip}
	print("TYRANT_NATIVE_POSE ",JSON.stringify(result))
	player.stop()
	scene.queue_free()
	await process_frame
	quit(0 if bad==0 else 2)
