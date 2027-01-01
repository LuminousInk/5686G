extends SceneTree

# Exact current public Quaternius male/female original rigs and embedded
# walk clips only. Native retarget math witness; no role activation,
# external donor inclusion, resource export or new motion.
const Mapper = preload("res://first_watch/actors/stance_retarget.gd")
var passed := 0
var failed := 0
var scene: Node3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("STANCE_RETARGET ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed+=1
	else:
		failed+=1

func same_rotation(a: Quaternion,b: Quaternion,tolerance: float=.999999) -> bool:
	return a.is_finite() and b.is_finite() and absf(a.normalized().dot(b.normalized()))>tolerance

func rest_rotation(s: Skeleton3D,b: int) -> Quaternion:
	return s.get_bone_rest(b).basis.orthonormalized().get_rotation_quaternion()

func signature(clip: Animation) -> Array:
	var rows := []
	for i in clip.get_track_count():
		var keys := []
		for j in clip.track_get_key_count(i):
			keys.append([clip.track_get_key_time(i,j),clip.track_get_key_value(i,j)])
		rows.append([clip.track_get_path(i),clip.track_get_type(i),keys])
	return rows

func pair(from: String,to: String) -> void:
	var ds := load("res://first_watch/actors/"+from+".glb") as PackedScene
	var ts := load("res://first_watch/actors/"+to+".glb") as PackedScene
	if not ds or not ts:
		check(false,"missing actual original rigs "+from)
		return
	var donor := ds.instantiate()
	var target := ts.instantiate()
	scene.add_child(donor)
	scene.add_child(target)
	var sk := donor.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	var tk := target.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	var ap := donor.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var bp := target.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not sk or not tk or not ap or not bp or not ap.has_animation("walk"):
		check(false,"missing actual source walk "+from)
		return
	var label := from+" to "+to
	var old_rest: Array[Transform3D] = []
	var matched := sk.get_bone_count()==65 and tk.get_bone_count()==65
	var different := 0
	var rest_identity := true
	for i in tk.get_bone_count():
		var j := sk.find_bone(tk.get_bone_name(i))
		if j<0:
			matched = false
			continue
		var d := sk.get_bone_rest(j)
		var t := tk.get_bone_rest(i)
		old_rest.append(t)
		if not same_rotation(rest_rotation(sk,j),rest_rotation(tk,i),.99995):
			different+=1
		rest_identity = rest_identity and same_rotation(Mapper.rest_relative(rest_rotation(sk,j),d.basis,t.basis),rest_rotation(tk,i))
	check(matched and different>0 and rest_identity,label+" existing joint identity and differing rest rotations map to target rest")
	var clip := ap.get_animation("walk")
	var original := signature(clip)
	var loop := clip.loop_mode
	var baked := Mapper.retarget(clip,sk,tk)
	if not baked:
		check(false,label+" actual native retarget accepted")
		return
	check(baked!=clip and baked.loop_mode==Animation.LOOP_LINEAR and baked.length==clip.length,label+" authored duration preserved on independent loop resource")
	var exact_keys := true
	var changed := 0
	var rotations := 0
	var pelvis := tk.find_bone("pelvis")
	var allowed_types := true
	for i in baked.get_track_count():
		var kind := baked.track_get_type(i)
		var path := baked.track_get_path(i)
		var bone := path.get_subname(0)
		var n := clip.find_track(path,kind)
		if n<0 or baked.track_get_key_count(i)!=clip.track_get_key_count(n):
			exact_keys = false
			continue
		if kind==Animation.TYPE_ROTATION_3D:
			rotations+=1
			var d := rest_rotation(sk,sk.find_bone(bone))
			var t := rest_rotation(tk,tk.find_bone(bone))
			for j in baked.track_get_key_count(i):
				var q: Quaternion = clip.track_get_key_value(n,j)
				var m: Quaternion = baked.track_get_key_value(i,j)
				exact_keys = exact_keys and baked.track_get_key_time(i,j)==clip.track_get_key_time(n,j)
				exact_keys = exact_keys and same_rotation(d.inverse()*q,t.inverse()*m)
				changed += int(not same_rotation(q,m,.99995))
		elif kind==Animation.TYPE_POSITION_3D and bone=="pelvis":
			for j in baked.track_get_key_count(i):
				exact_keys = exact_keys and baked.track_get_key_time(i,j)==clip.track_get_key_time(n,j)
		else:
			allowed_types = false
	check(rotations>45 and changed>0 and exact_keys and allowed_types,label+" actual rotation key timing and source-rest deltas preserved, no scale tracks")

	var library := AnimationLibrary.new()
	library.add_animation("Walk",baked)
	bp.add_animation_library("retarget_witness",library)
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	bp.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	sk.reset_bone_poses()
	tk.reset_bone_poses()
	ap.play("walk",0.)
	bp.play("retarget_witness/Walk",0.)
	var actual := true
	var shape := true
	var distinct := {}
	for fraction in [.07,.29,.52,.83]:
		var time: float = clip.length*float(fraction)
		ap.seek(time,true)
		ap.advance(0.)
		bp.seek(time,true)
		bp.advance(0.)
		sk.force_update_all_bone_transforms()
		tk.force_update_all_bone_transforms()
		distinct[str(tk.get_bone_global_pose(pelvis))] = true
		for i in baked.get_track_count():
			if baked.track_get_type(i)!=Animation.TYPE_ROTATION_3D:
				continue
			var bone := baked.track_get_path(i).get_subname(0)
			var j := sk.find_bone(bone)
			var k := tk.find_bone(bone)
			actual = actual and same_rotation(rest_rotation(sk,j).inverse()*sk.get_bone_pose_rotation(j),rest_rotation(tk,k).inverse()*tk.get_bone_pose_rotation(k),.99995)
		for i in tk.get_bone_count():
			shape = shape and tk.get_bone_rest(i)==old_rest[i]
			shape = shape and tk.get_bone_pose_scale(i).is_equal_approx(old_rest[i].basis.get_scale())
			if i!=pelvis:
				shape = shape and tk.get_bone_pose_position(i).is_equal_approx(old_rest[i].origin)
	check(actual and distinct.size()>=3,label+" actual native posed bones follow original motion relative to their own rest")
	check(shape and signature(clip)==original and clip.loop_mode==loop,label+" target rest, nonpelvis lengths/scales and original source keys unchanged")
	donor.free()
	target.free()

func run() -> void:
	scene = Node3D.new()
	root.add_child(scene)
	pair("male","female")
	pair("female","male")
	print("STANCE_RETARGET_RESULT passed=%d failed=%d" % [passed,failed])
	scene.queue_free()
	await process_frame
	quit(0 if failed==0 else 1)
