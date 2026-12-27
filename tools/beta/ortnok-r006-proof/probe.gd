extends SceneTree
func fail(message: String):
	print("FAIL ",message)
	quit(1)
func vec(a: Array) -> Vector3:
	return Vector3(float(a[0]),float(a[1]),float(a[2]))
func _initialize():
	call_deferred("run")
func run():
	var asset = load("res://Ortnok-Medium-Source-CombatSamples-Death2.glb")
	if not asset is PackedScene:
		fail("not imported scene")
		return
	var model = asset.instantiate()
	root.add_child(model)
	await process_frame
	var meshes = model.find_children("*","MeshInstance3D",true,false)
	var players = model.find_children("*","AnimationPlayer",true,false)
	if meshes.size()!=2 or players.size()!=1:
		fail("native scene inventory")
		return
	var poses = JSON.parse_string(FileAccess.get_file_as_string("res://poses.json"))
	var frames: Array = JSON.parse_string(FileAccess.get_file_as_string("res://frames.json"))
	var maps = {}
	for mi in meshes:
		var key = str(mi.name).to_lower()
		if not poses.has(key):
			fail("unknown source mesh "+key)
			return
		var m = mi.mesh as ArrayMesh
		if m == null or m.get_surface_count()!=1 or m.get_blend_shape_count()!=53:
			fail("wrong mesh native morph count")
			return
		var ar = m.surface_get_arrays(0)
		var points = ar[Mesh.ARRAY_VERTEX]
		var shapes = m.surface_get_blend_shape_arrays(0)
		if points.size()!=poses[key][0].size() or shapes.size()!=53:
			fail("wrong native vertex/morph count")
			return
		var expected0 = poses[key][0]
		var lookup = []
		var maxbase = 0.0
		for i in points.size():
			var best = INF
			var idx = -1
			for j in expected0.size():
				var dist = points[i].distance_to(vec(expected0[j]))
				if dist<best:
					best=dist
					idx=j
			if best>0.00001:
				fail("native base pose mismatches source")
				return
			lookup.append(idx)
			maxbase=max(maxbase,best)
		var shape0 = shapes[0][Mesh.ARRAY_VERTEX]
		var abs_error = 0.0
		var delta_error = 0.0
		for i in points.size():
			var p = vec(poses[key][1][lookup[i]])
			abs_error=max(abs_error,shape0[i].distance_to(p))
			delta_error=max(delta_error,(points[i]+shape0[i]).distance_to(p))
		var absolute = abs_error<delta_error
		if min(abs_error,delta_error)>0.00001:
			fail("native morph arrays don't match exact source base+delta")
			return
		maps[key]={"mi":mi,"points":points,"shapes":shapes,"lookup":lookup,"absolute":absolute}
		print("NATIVE_MESH ",key," verts=",points.size()," tris=",ar[Mesh.ARRAY_INDEX].size()/3," shapes=",shapes.size()," base_error=",maxbase," abs_error=",abs_error," delta_error=",delta_error," blend_mode=",m.get_blend_shape_mode())
	var ap = players[0] as AnimationPlayer
	var all_clips = ap.get_animation_list()
	print("NATIVE_CLIPS ",all_clips)
	if all_clips.size()!=5 or not ap.has_animation("stand0") or not ap.has_animation("walk0") or not ap.has_animation("shoot_melee") or not ap.has_animation("death2") or not ap.has_animation("dead2"):
		fail("missing source anim")
		return
	var peak = 0.0
	var witness = 0
	for desc in [["stand0",189,2,1.0,true],["walk0",191,16,22.0,true],["shoot_melee",156,5,10.0,false],["death2",31,31,18.0,false],["dead2",61,1,18.0,true]]:
		var clip: String = desc[0]
		var start: int = desc[1]
		var count: int = desc[2]
		var fps: float = desc[3]
		var loop: bool = desc[4]
		var anim=ap.get_animation(clip)
		if abs(anim.length-(count if loop else count-1)/fps)>0.0001:
			fail("native clip length mismatch")
			return
		print("NATIVE_DURATION ",clip," ",anim.length," importer_loop=",anim.loop_mode)
		# Source R_AnimRun wraps last to first. Importer may default to nonloop.
		# Diagnostic explicitly sets verified source loop policy for isolated instance.
		anim.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		ap.play(clip)
		for k in range(count+1 if loop else count):
			var f = start+(k%count)
			var frame_index = frames.find(float(f))
			if frame_index < 0:
				fail("missing original frame"); return
			ap.seek(k/fps,true)
			ap.advance(0.0)
			for key in maps:
				var r=maps[key]
				var mi=r.mi as MeshInstance3D
				var weights=[]
				for t in 53:
					var w=mi.get_blend_shape_value(t)
					weights.append(w)
					var target=0.0
					if frame_index>0 and t==frame_index-1:
						target=1.0
					if abs(w-target)>0.0001:
						fail("actual animation weights mismatch %s %s %s %s %s"%[clip,key,k,t,w])
						return
				for i in r.points.size():
					var result: Vector3=r.points[i]
					for t in 53:
						var q: Vector3=r.shapes[t][Mesh.ARRAY_VERTEX][i]
						if r.absolute:
							q-=r.points[i]
						result+=q*weights[t]
					var expected=vec(poses[key][frame_index][r.lookup[i]])
					peak=max(peak,result.distance_to(expected))
					if result.distance_to(expected)>0.00005:
						fail("native reconstructed source pose differs %s %s %s"%[clip,key,k])
						return
				witness+=1
	print("NATIVE_EXACT_POSE_PASS ",JSON.stringify({"meshes":2,"targets_each":53,"unique_source_frames":54,"actual_mesh_frame_samples_including_loop_boundary":witness,"max_source_position_error_m":peak,"clip_count":5,"source_loop_explicit":true,"whole_art_verified":false}))
	quit(0)
