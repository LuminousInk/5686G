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


static func setup(body: CharacterBody3D, spec: Dictionary, path: String) -> void:
	var visual := Visuals.pivot(body,"VisualRoot")
	visual.rotation.y = PI
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	var model := Visuals.mount(visual,spec if path.is_empty() else {"mesh_path":path})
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
			# A queued pose can arrive after a tour or sector leaves the tree.
			# The plugin samples global transforms, which require a live skeleton.
			var pose := rag._on_skeleton_updated
			sk.tree_exiting.connect(func():
				if sk.skeleton_updated.is_connected(pose):
					sk.skeleton_updated.disconnect(pose))
			sk.tree_entered.connect(func():
				if pose.is_valid() and not sk.skeleton_updated.is_connected(pose):
					sk.skeleton_updated.connect(pose))
			rag.collision_layer = 1<<9
			rag.collision_mask = 1
			body.set_meta("rag",rag)
			if not model and spec.archetype=="raider":
				preload("res://actors/ambush_suit.gd").dress(body,sk,spec.id=="raider_veteran")
	animate(visual,"idle")
