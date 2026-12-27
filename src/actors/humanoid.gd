extends RefCounted


# The fallback shares the profile, physical joints and death path of imported rigs.
static func mannequin(root: Node3D, tint: Color) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	root.add_child(skeleton)
	var profile := SkeletonProfileHumanoid.new()
	for i in profile.bone_size:
		var index := skeleton.add_bone(profile.get_bone_name(i))
		if i:
			skeleton.set_bone_parent(index,skeleton.find_bone(profile.get_bone_parent(i)))
		var pose := profile.get_reference_pose(i)
		pose.origin *= 1.14
		if profile.get_bone_name(i)==&"Hips":
			pose.origin.y += .08
		skeleton.set_bone_rest(index,pose)
	skeleton.reset_bone_poses()
	var parts := RagdollProfile.humanoid().bones
	for id in parts:
		var attachment := BoneAttachment3D.new()
		skeleton.add_child(attachment)
		attachment.bone_name = id
		var shape := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		var segment = parts[id].to
		var end := Vector3.UP*.2
		if segment is String:
			var a := skeleton.get_bone_global_rest(skeleton.find_bone(id))
			end = a.affine_inverse()*skeleton.get_bone_global_rest(skeleton.find_bone(segment)).origin
		mesh.radius = parts[id].radius
		mesh.height = maxf(mesh.radius*2,end.length()+mesh.radius)
		var material := StandardMaterial3D.new()
		material.albedo_color = tint.darkened(.25) if "Leg" in id else tint
		mesh.material = material
		shape.mesh = mesh
		shape.position = end*.5
		if end.length()>.001:
			shape.basis = Basis(Quaternion(Vector3.UP,end.normalized()))
		attachment.add_child(shape)
	return skeleton


const BIG_GUY_PATH := "res://assets/characters/piacenti_big_guy_candidate.tscn"
const BIG_GUY_MOTIONS := {
	"idle": &"idle", "walk": &"walk", "run": &"runnin", "aim": &"idle",
	"attack": &"right arm hit", "hit": &"take hit front", "death": &"die",
}


const MOTIONS := {
	"idle": ["idle", "standing_idle"],
	"walk": ["walk", "walking", "giant_run", "idle"],
	"run": ["giant_run", "run", "running", "walk", "idle"],
	"aim": ["aim", "aim_idle", "idle"],
	"shoot": ["shoot", "fire", "ranged_attack"],
	"attack": ["right_punch", "punch", "left_punch", "attack", "melee", "melee_attack"],
	"hit": ["hit", "hurt", "stagger", "hitreact", "hit_reaction"],
	"death": ["death", "die", "dying"],
}


static func motion_player(root: Node) -> AnimationPlayer:
	if root.has_meta("motion_player"):
		var cached = root.get_meta("motion_player")
		return cached if cached is AnimationPlayer else null
	var players := root.find_children("*","AnimationPlayer",true,false)
	# Ambiguous multi-rig assets must be audited, not guessed.
	var animator: AnimationPlayer = players[0] if players.size()==1 else null
	root.set_meta("motion_player",animator if animator else false)
	return animator


static func motion_clip(root: Node, animator: AnimationPlayer, action: String) -> StringName:
	var mapped: Dictionary = root.get_meta("motion_clips",{})
	if mapped.has(action):
		return mapped[action]
	var selected := StringName()
	if root.has_meta("big_guy_motion"):
		var exact: StringName = BIG_GUY_MOTIONS.get(action,StringName())
		if animator.has_animation(exact):
			selected = exact
		mapped[action] = selected
		root.set_meta("motion_clips",mapped)
		return selected
	for alias in MOTIONS.get(action,[]):
		var matches: Array[StringName] = []
		for clip in animator.get_animation_list():
			var label := String(clip).get_file().to_lower().replace("-","_").replace(" ","_")
			if label==alias:
				matches.append(StringName(clip))
		if matches.size()>1:
			break
		if matches.size()==1:
			selected = matches[0]
			break
	mapped[action] = selected
	root.set_meta("motion_clips",mapped)
	return selected


static func animate(root: Node, action: String, replay := false, event_window := 0.0) -> bool:
	var animator := motion_player(root)
	if not is_instance_valid(animator):
		return false
	var clip := motion_clip(root,animator,action)
	if clip.is_empty():
		return false
	# A damage/hit/death event must be an authored one-shot, never an automatic loop.
	if replay and animator.get_animation(clip).loop_mode!=Animation.LOOP_NONE:
		return false
	var event: StringName = root.get_meta("motion_event",StringName())
	if not replay and not event.is_empty() and animator.current_animation==event and animator.is_playing():
		return false
	if replay:
		animator.stop(true)
		root.set_meta("motion_event",clip)
		var rate := maxf(1.0,animator.get_animation(clip).length/event_window) if event_window>0.0 else 1.0
		animator.play(clip,.06,rate)
	else:
		# Only exact source-authored verified in-place cycle names; no loop of hit/punch/death.
		var label := String(clip).get_file().to_lower().replace("-","_").replace(" ","_")
		var known_loop: bool = label in ["idle","giant_run","walk","run"] or (root.has_meta("big_guy_motion") and label=="runnin")
		if known_loop and action in ["idle","walk","run","aim"]:
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if animator.current_animation!=clip or not animator.is_playing():
			animator.play(clip,.16,1.0)
	return true


static func resume(root: Node, action: String) -> void:
	if not root.has_meta("motion_event"):
		return
	var animator := motion_player(root)
	if not is_instance_valid(animator) or animator.is_playing():
		return
	root.remove_meta("motion_event")
	animate(root,action)


static func stop(root: Node) -> void:
	var animator := motion_player(root)
	if is_instance_valid(animator):
		animator.stop(true)
	if root.has_meta("motion_event"):
		root.remove_meta("motion_event")


static func setup(body: CharacterBody3D, spec: Dictionary, path: String) -> void:
	var visual := Visuals.pivot(body,"VisualRoot")
	visual.rotation.y = PI
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	var model := Visuals.mount(visual,spec if path.is_empty() else {"mesh_path":path})
	if path == BIG_GUY_PATH:
		var valid := false
		if model and spec.archetype == "ghoul" and model.get_meta("big_guy_motion_contract",0)==1:
			var candidates := model.find_children("*","AnimationPlayer",true,false)
			if candidates.size()==1:
				var candidate: AnimationPlayer = candidates[0]
				valid = true
				for action in BIG_GUY_MOTIONS:
					var clip: StringName = BIG_GUY_MOTIONS[action]
					if not candidate.has_animation(clip) or (action in ["attack","hit","death"] and candidate.get_animation(clip).loop_mode != Animation.LOOP_NONE):
						valid = false
		if valid:
			body.set_meta("big_guy_motion",true)
		else:
			if model:
				model.free()
			model = Visuals.mount(visual,spec)
	if not model:
		if spec.archetype=="bot":
			var mesh := MeshInstance3D.new()
			mesh.mesh = BoxMesh.new()
			mesh.position.y = 1
			visual.add_child(mesh)
		else:
			mannequin(visual,Color("ab4229" if spec.archetype=="raider" else "74834e"))
	var skeletons := visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty() and spec.archetype!="bot":
		var sk: Skeleton3D = skeletons[0]
		if sk.find_bone("UpperChest")>=0 and sk.find_bone("Hips")>=0:
			var rag := ActiveRagdoll.create(sk,RagdollProfile.humanoid())
			rag.collision_layer = 1<<9
			rag.collision_mask = 1
			body.set_meta("rag",rag)
	animate(body,"idle")
