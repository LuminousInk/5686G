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


# Names other authors gave the same moves.
const ALSO := {"idle":["stand"],"stagger":["pain","hit"],"die":["turnoff"]}


static func animate(root: Node, action: String, again := false, pace := 1.0) -> void:
	var players := root.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return
	var animator: AnimationPlayer = players[0]
	if bool(root.get_meta("owner_original_mutant_base",false)):
		var exact := StringName("owner_original_mutant/"+action)
		if not animator.has_animation(exact):
			push_error("OWNER_ORIGINAL_MUTANT_HOLD missing exact actor action "+action)
			root.get_tree().quit(2)
			return
		if again and animator.current_animation==exact:
			animator.stop(true)
		if again or animator.current_animation!=exact:
			animator.play(exact,.16,pace)
		return
	for clip in animator.get_animation_list():
		var label := String(clip).to_lower()
		if label.contains(action) or ALSO.get(action,[]).any(func(other): return label.contains(other)):
			animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if action in ["idle","run","walk","march","aim"] else Animation.LOOP_NONE
			# Restart only a clip that is already running, so every other change keeps its blend.
			if again and animator.current_animation==clip:
				animator.stop(true)
			if again or animator.current_animation!=clip:
				animator.play(clip,.16,pace)
			return


# Optional scenes without actual mesh geometry must not create invisible enemies.
static func has_actor_mesh(model: Node3D) -> bool:
	if model is MeshInstance3D and model.mesh and model.mesh.get_surface_count()>0:
		return true
	for instance in model.find_children("*","MeshInstance3D",true,false):
		if instance.mesh and instance.mesh.get_surface_count()>0:
			return true
	return false


static func setup(body: CharacterBody3D, spec: Dictionary, path: String) -> void:
	var visual := Visuals.pivot(body,"VisualRoot")
	visual.rotation.y = PI
	visual.scale = Vector3.ONE*Creatures.form(spec.id).get("scale",1.0)
	visual.set_meta("size",visual.scale)
	visual.set_meta("profile",SkeletonProfileHumanoid.new())
	if spec.id=="gandy" and OS.get_environment("LONESTAR_OWNER_ORIGINAL_MUTANT_BASE")=="1":
		var adapter_path := "res://private_preview/owner_original_mutant_base.gd"
		var adapter = load(adapter_path) if FileAccess.get_sha256(adapter_path)=="8c3daa74f0cb418aaca3f9335e328e4ffaf9d11d37c08676843204e0460faa9f" else null
		var authentic: Node3D = null
		if path.is_empty() and adapter is GDScript and adapter.prepare():
			authentic = adapter.instance_model()
		if not authentic:
			body.set_meta("owner_original_mutant_mount_failed",true)
			push_error("OWNER_ORIGINAL_MUTANT_HOLD requested exact actor unavailable, no substitute")
			body.get_tree().quit(2)
			return
		visual.scale = Vector3.ONE*adapter.display_scale
		visual.set_meta("size",visual.scale)
		visual.set_meta("owner_original_mutant_base",true)
		body.set_meta("owner_original_mutant_base",true)
		body.set_meta("owner_original_mutant_stride_mps",adapter.stride_mps)
		visual.add_child(authentic)
		animate(visual,"idle")
		return
	var model := Visuals.mount(visual,spec if path.is_empty() else {"mesh_path":path})
	if model and not has_actor_mesh(model):
		model.free()
		model = null
	if not model and path.is_empty() and spec.has("fallback_mesh_path"):
		model = Visuals.mount(visual,{"mesh_path":spec.fallback_mesh_path})
		if model and not has_actor_mesh(model):
			model.free()
			model = null
	if not model:
		if spec.archetype=="bot":
			var mesh := MeshInstance3D.new()
			mesh.mesh = BoxMesh.new()
			mesh.position.y = 1
			visual.add_child(mesh)
		elif spec.archetype=="beast":
			var hulk := MeshInstance3D.new()
			var block := BoxMesh.new()
			var form := Creatures.form(spec.id)
			block.size = Vector3(form.radius*2,form.height,form.radius*2.7)
			hulk.mesh = block
			hulk.position.y = form.height*.5
			visual.add_child(hulk)
		else:
			mannequin(visual,Color("ab4229" if spec.archetype=="raider" else "74834e"))
	if spec.id=="conductor":
		Stance.lamp(visual,false)
	var skeletons := visual.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty() and spec.archetype!="bot":
		var sk: Skeleton3D = skeletons[0]
		if sk.find_bone("UpperChest")>=0 and sk.find_bone("Hips")>=0:
			var rag := ActiveRagdoll.create(sk,RagdollProfile.humanoid())
			rag.collision_layer = 1<<9
			rag.collision_mask = 1
			body.set_meta("rag",rag)
	if spec.archetype not in ["ghoul","beast","deathclaw"]:
		var glare := barrel_flash()
		glare.position = Creatures.form(spec.id).get("muzzle",Vector3(-.52,1.09,.82) if spec.archetype=="bot" else glare.position)
		visual.add_child(glare)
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
	# Two soft discs, a hot core and a forward tongue, always turned to the eye.
	for row in [[.34,Color("ff8a34"),2.2,0.0],[.15,Color("ffd9a0"),3.4,.03],[.2,Color("ff6a1c"),1.5,.13]]:
		var disc := ShotFx.sprite(row[0],row[1],row[2])
		disc.position.z = row[3]
		root.add_child(disc)
	return root
