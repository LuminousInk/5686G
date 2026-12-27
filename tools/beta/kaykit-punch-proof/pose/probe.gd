extends SceneTree

var failed := 0
var passed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok: passed+=1
	else: failed+=1

func load_model(path: String) -> Node:
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path),state)!=OK:
		return null
	var model:=doc.generate_scene(state)
	if model: root.add_child(model)
	return model

func pose(actor: Node, clip: String, time: float, bone_names: Array) -> Dictionary:
	var players:=actor.find_children("*","AnimationPlayer",true,false)
	var skels:=actor.find_children("*","Skeleton3D",true,false)
	if players.size()!=1 or skels.size()!=1: return {}
	var anim: AnimationPlayer=players[0]
	var sk: Skeleton3D=skels[0]
	anim.play(clip)
	anim.seek(time,true)
	sk.force_update_all_bone_transforms()
	var result: Dictionary={}
	for name in bone_names:
		var i:=sk.find_bone(name)
		if i<0: return {}
		var t:=sk.get_bone_global_pose(i)
		result[name]=t
	return result

func qangle(a: Quaternion,b: Quaternion) -> float:
	return rad_to_deg(2.0*acos(clampf(absf(a.normalized().dot(b.normalized())),0.0,1.0)))

func ref_xform(row: Dictionary) -> Transform3D:
	var q: Array=row.q
	var p: Array=row.pos
	return Transform3D(Basis(Quaternion(q[0],q[1],q[2],q[3])),Vector3(p[0],p[1],p[2]))

func run() -> void:
	var expected=JSON.parse_string(FileAccess.get_file_as_string("res://expected.json"))
	var original:=load_model("res://assets/original.gltf")
	var candidate:=load_model("res://assets/candidate.gltf")
	check(is_instance_valid(original) and is_instance_valid(candidate),"actual native GLTF import of both exact models")
	if not is_instance_valid(original) or not is_instance_valid(candidate): quit(1);return
	await process_frame
	var oplayers=original.find_children("*","AnimationPlayer",true,false)
	var cplayers=candidate.find_children("*","AnimationPlayer",true,false)
	var osk=original.find_children("*","Skeleton3D",true,false)
	var csk=candidate.find_children("*","Skeleton3D",true,false)
	check(oplayers.size()==1 and cplayers.size()==1 and osk.size()==1 and csk.size()==1,"one native animator and skeleton each")
	if oplayers.size()!=1 or cplayers.size()!=1 or osk.size()!=1 or csk.size()!=1: quit(1);return
	var oa: AnimationPlayer=oplayers[0]
	var ca: AnimationPlayer=cplayers[0]
	var os: Skeleton3D=osk[0]
	var cs: Skeleton3D=csk[0]
	check(os.get_bone_count()==50 and cs.get_bone_count()==50,"original and candidate 50-bone native target rig")
	var old_clips:=oa.get_animation_list()
	var new_clips:=ca.get_animation_list()
	print("SOURCE_CLIPS ",old_clips)
	print("CANDIDATE_CLIPS ",new_clips)
	var same:=new_clips.size()==old_clips.size()+1 and ca.has_animation("KayKit_Punch_UpperBody")
	for clip in old_clips:
		same = same and ca.has_animation(clip) and is_equal_approx(oa.get_animation(clip).length,ca.get_animation(clip).length)
	check(same,"all original clips preserved plus one genuine authored retarget")
	check(absf(ca.get_animation("KayKit_Punch_UpperBody").length-37.0/30.0)<.001,"native imported authored clip duration")
	var names: Array=expected.mapped+expected.lower
	var base:=pose(original,"Idle",0,names)
	check(base.size()==names.size(),"actual original native bone pose readable")
	if base.size()!=names.size(): quit(1);return
	var max_lower_pos:=0.0
	var max_lower_rot:=0.0
	var max_ref_pos:=0.0
	var max_ref_rot:=0.0
	var max_arm_motion:=0.0
	var first: Dictionary={}
	for f in [0,12,24,37]:
		var actual:=pose(candidate,"KayKit_Punch_UpperBody",float(f)/30.0,names)
		if actual.size()!=names.size():
			check(false,"actual candidate frame pose readable")
			quit(1);return
		if f==0:first=actual
		for name in expected.lower:
			var a: Transform3D=actual[name]
			var b: Transform3D=base[name]
			max_lower_pos=maxf(max_lower_pos,a.origin.distance_to(b.origin))
			max_lower_rot=maxf(max_lower_rot,qangle(a.basis.get_rotation_quaternion(),b.basis.get_rotation_quaternion()))
		for name in names:
			var a: Transform3D=actual[name]
			var e: Transform3D=ref_xform(expected.candidate[str(f)][name])
			max_ref_pos=maxf(max_ref_pos,a.origin.distance_to(e.origin))
			max_ref_rot=maxf(max_ref_rot,qangle(a.basis.get_rotation_quaternion(),e.basis.get_rotation_quaternion()))
			if name in expected.mapped:
				var b: Transform3D=first[name]
				max_arm_motion=maxf(max_arm_motion,qangle(a.basis.get_rotation_quaternion(),b.basis.get_rotation_quaternion()))
		print("POSE_FRAME ",f," upperarm_r ",actual["UpperArm.R"].origin," lowerarm_r ",actual["LowerArm.R"].origin," foot_l ",actual["Foot.L"].origin)
	print("NATIVE_POSE_METRICS lower_position_m=",max_lower_pos," lower_rotation_deg=",max_lower_rot," source_reference_position_m=",max_ref_pos," source_reference_rotation_deg=",max_ref_rot," mapped_motion_deg=",max_arm_motion)
	check(max_lower_pos<.0005 and max_lower_rot<.12,"actual unchanged lower body and independent feet through clip")
	check(max_ref_pos<.003 and max_ref_rot<.2,"native bone transforms equal source-derived quaternion/pose reference")
	check(max_arm_motion>30,"actual substantial mapped body motion, not static")
	print("POSE_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)
