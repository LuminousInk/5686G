extends RefCounted


# The fallback shares the profile, physical joints and death path of imported rigs.
static func mannequin(root: Node3D, tint: Color, stature := 1.14) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	root.add_child(skeleton)
	var profile := SkeletonProfileHumanoid.new()
	for i in profile.bone_size:
		var index := skeleton.add_bone(profile.get_bone_name(i))
		if i:
			skeleton.set_bone_parent(index,skeleton.find_bone(profile.get_bone_parent(i)))
		var pose := profile.get_reference_pose(i)
		pose.origin *= stature
		if profile.get_bone_name(i)==&"Hips":
			pose.origin.y += .07*stature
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


static func animate(root: Node, action: String) -> void:
	var players := root.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return
	var animator: AnimationPlayer = players[0]
	for clip in animator.get_animation_list():
		if String(clip).to_lower().contains(action):
			if animator.current_animation!=clip:
				animator.play(clip,.16)
			return


# Quadruped stand-in. Imported hounds use their own rig and AnimationPlayer.
static func hound(root: Node3D) -> void:
	var hide := Color("6f7a3c")
	VehicleRig.block(root,Vector3(.42,.44,1.05),Vector3(0,.68,0),hide)
	VehicleRig.block(root,Vector3(.32,.32,.46),Vector3(0,.92,.68),hide.darkened(.2))
	for x in [-.15,.15]:
		for z in [-.4,.4]:
			VehicleRig.block(root,Vector3(.13,.48,.13),Vector3(x,.24,z),hide.darkened(.35))


static func setup(body: CharacterBody3D, spec: Dictionary, path: String, mods := {}) -> void:
	var visual := Visuals.pivot(body,"VisualRoot")
	visual.rotation.y = PI
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	var model := Visuals.mount(visual,spec if path.is_empty() else {"mesh_path":path})
	if not model:
		match spec.archetype:
			"hound":
				hound(visual)
			"technical","rammer":
				VehicleRig.hull(visual)
			"brute":
				mannequin(visual,Color("55682f"),1.4)
			_:
				mannequin(visual,Color("7c8f45"),1.22)
	if spec.has("mounts"):
		VehicleRig.fit(visual,mods,spec.mounts)
	var skeletons := visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty() and spec.archetype in ["skirmisher","brute"]:
		var sk: Skeleton3D = skeletons[0]
		if sk.find_bone("UpperChest")>=0 and sk.find_bone("Hips")>=0:
			var rag := ActiveRagdoll.create(sk,RagdollProfile.humanoid())
			rag.collision_layer = 1<<9
			rag.collision_mask = 1
			body.set_meta("rag",rag)
	animate(visual,"idle")
