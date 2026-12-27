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


static func animate(root: Node, action: String, again := false, pace := 1.0) -> void:
	var players := root.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return
	var animator: AnimationPlayer = players[0]
	for clip in animator.get_animation_list():
		if String(clip).to_lower().contains(action):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if action in ["idle","run"] else Animation.LOOP_NONE
			if again:
				animator.stop(true)
			if again or animator.current_animation!=clip:
				animator.play(clip,.16,pace)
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
			rag.collision_layer = 1<<9
			rag.collision_mask = 1
			body.set_meta("rag",rag)
	if spec.archetype=="raider":
		visual.add_child(barrel_flash())
	animate(visual,"idle")


# Lit for a moment by the brain when a shot leaves the pipe rifle.
static func barrel_flash() -> Node3D:
	var root := Node3D.new()
	root.name = "Flash"
	root.position = Vector3(-.106,1.485,.88)
	root.hide()
	var light := OmniLight3D.new()
	light.light_color = Color("ffb364")
	light.light_energy = 1.2
	light.light_specular = .1
	light.omni_range = 4
	root.add_child(light)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.albedo_color = Color("ff7a1c")*2.6
	for size in [Vector3(.05,.05,.21),Vector3(.022,.12,.05),Vector3(.12,.022,.05)]:
		var petal := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = .5
		ball.height = 1
		ball.radial_segments = 12
		ball.rings = 6
		ball.material = paint
		petal.mesh = ball
		petal.scale = size
		petal.position.z = size.z*.5
		petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(petal)
	return root
