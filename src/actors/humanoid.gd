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


# A deliberately selected, independently checked alternate; never replace the
# original path or silently install a model in the public/default campaign.
const GHOUL_PRIMARY := "res://archive/characters/ghoul.gltf"
const GHOUL_FALLBACK := "res://assets/characters/ghoul.glb"
const GHOUL_CITY := "res://assets/characters/ghoul_city_cc0_r001/zombie_city.glb"
static var ghoul_art_checks: Dictionary = {}


static func ghoul_city_requested() -> bool:
	return OS.has_feature("owner_ghoul_city_cc0_r001") or (OS.has_feature("editor") and OS.get_environment("LONESTAR_GHOUL_CITY_CC0_R001")=="1")


# Check real bone motion in each clip, not just a resource/name or a dummy mesh.
# This scene-only gate does not establish visual contact, source rights, or route.
static func ghoul_clip_moves(player: AnimationPlayer, skeleton: Skeleton3D, clip: StringName) -> bool:
	if not player.has_animation(clip):
		return false
	var take := player.get_animation(clip)
	var animation_root := player.get_node_or_null(player.root_node)
	if animation_root==null or take==null or take.length<=0:
		return false
	for i in take.get_track_count():
		if take.track_get_type(i) not in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D,Animation.TYPE_SCALE_3D] or take.track_get_key_count(i)<2:
			continue
		var track_path := take.track_get_path(i)
		if track_path.get_subname_count()!=1 or animation_root.get_node_or_null(NodePath(track_path.get_concatenated_names()))!=skeleton or skeleton.find_bone(track_path.get_subname(0))<0:
			continue
		var first: Variant = take.track_get_key_value(i,0)
		for j in range(1,take.track_get_key_count(i)):
			if take.track_get_key_value(i,j)!=first:
				return true
	return false


static func ghoul_model_valid(model: Node3D, exact: bool) -> bool:
	var players := model.find_children("*","AnimationPlayer",true,false)
	var skeletons := model.find_children("*","Skeleton3D",true,false)
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if players.is_empty() or skeletons.is_empty() or meshes.is_empty():
		return false
	if exact and (players.size()!=1 or skeletons.size()!=1 or meshes.size()!=1):
		return false
	var player := players[0] as AnimationPlayer
	var skeleton := skeletons[0] as Skeleton3D
	if skeleton.get_bone_count()<=0 or (exact and skeleton.get_bone_count()!=52):
		return false
	var bound := false
	for candidate in meshes:
		var mesh := candidate as MeshInstance3D
		if mesh.mesh==null or mesh.mesh.get_surface_count()==0 or mesh.skin==null or mesh.skin.get_bind_count()<=0 or mesh.get_node_or_null(mesh.skeleton)!=skeleton:
			continue
		var visible_path := true
		var part: Node = mesh
		while is_instance_valid(part):
			if part is Node3D and not part.visible:
				visible_path=false
			if part==model:
				break
			part=part.get_parent()
		if not visible_path or part!=model:
			continue
		if exact:
			var material := mesh.get_active_material(0) as BaseMaterial3D
			if mesh.skin.get_bind_count()!=52 or material==null or material.albedo_texture==null or material.normal_texture==null or not material.normal_enabled:
				continue
		bound=true
	if not bound:
		return false
	for action in ["idle","run","attack"]:
		var clip: StringName = &""
		if exact:
			clip=StringName(action)
		else:
			# Reproduce original selection on the actual earlier authored source.
			for name in player.get_animation_list():
				var label := String(name).to_lower()
				if label.contains(action) or ALSO.get(action,[]).any(func(other): return label.contains(other)):
					clip=StringName(name)
					break
		if clip==&"" or not ghoul_clip_moves(player,skeleton,clip):
			return false
	return true


static func ghoul_scene_valid(path: String, exact: bool) -> bool:
	if not ResourceLoader.exists(path,"PackedScene"):
		return false
	var packed := ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:
		return false
	# Resources are immutable in the admitted release. Do not instantiate on
	# every ready poll; an absent resource is never cached as if it existed.
	if ghoul_art_checks.has(path) and ghoul_art_checks[path].scene==packed:
		return bool(ghoul_art_checks[path].valid)
	var node := packed.instantiate()
	var valid := false
	if node is Node3D and node.scene_file_path==path:
		valid=ghoul_model_valid(node,exact)
	if is_instance_valid(node):
		node.free()
	ghoul_art_checks[path]={"scene":packed,"valid":valid}
	return valid


static func opening_ghoul_scene(spec: Dictionary) -> String:
	if spec.get("id","")!="ghoul" or spec.get("archetype","")!="ghoul" or spec.get("mesh_path","")!=GHOUL_PRIMARY or spec.get("fallback_mesh_path","")!=GHOUL_FALLBACK:
		return ""
	if ResourceLoader.exists(GHOUL_PRIMARY,"PackedScene"):
		return GHOUL_PRIMARY if ghoul_scene_valid(GHOUL_PRIMARY,false) else ""
	if ResourceLoader.exists(GHOUL_FALLBACK,"PackedScene"):
		return GHOUL_FALLBACK if ghoul_scene_valid(GHOUL_FALLBACK,false) else ""
	return GHOUL_CITY if ghoul_city_requested() and ghoul_scene_valid(GHOUL_CITY,true) else ""


static func opening_ghoul_art_ready(spec: Dictionary) -> bool:
	return not opening_ghoul_scene(spec).is_empty()


static func city_ghoul_model(root: Node, player: AnimationPlayer) -> Node3D:
	var actor: Node = root if root is CharacterBody3D else root.get_parent()
	if actor==null or not actor is CharacterBody3D or actor.get_meta("enemy","")!="ghoul":
		return null
	var visual := actor.get_node_or_null("VisualRoot")
	if visual==null or (root!=actor and root!=visual):
		return null
	for child in visual.get_children():
		if child is Node3D and child.scene_file_path==GHOUL_CITY and (child==player or child.is_ancestor_of(player)):
			return child as Node3D
	return null


static func is_city_ghoul_player(root: Node, player: AnimationPlayer) -> bool:
	return city_ghoul_model(root,player)!=null


# Exact source weighted sample envelope: neutral .213, coil .284, sprawl .160.
# Only the original three source posture targets and their existing lerps are
# used. This is a smooth posture-based visual fit, not a per-frame floor solve.
# Native applied blends, floor contact and poses still require separate proof.
const CITY_GROUND_NEUTRAL := .213
const CITY_GROUND_COIL := .284
const CITY_GROUND_SPRAWL := .160
const CITY_SOURCE_ORIGIN := &"owner_city_ghoul_source_origin"


static func city_ghoul_ground_height(lean: Vector2) -> float:
	var coil := (.30*lean.y-.14*lean.x)/.0992
	var sprawl := (.20*lean.x+.28*lean.y)/.0992
	return CITY_GROUND_NEUTRAL+(CITY_GROUND_COIL-CITY_GROUND_NEUTRAL)*coil+(CITY_GROUND_SPRAWL-CITY_GROUND_NEUTRAL)*sprawl


# Visual-only bounded rise over a conservative 10cm contact footprint. The
# support sample comes from existing Arrival/Legs rays; flat floor adds zero.
# It is not a floor solver, a collision change, or a change to source posture.
static func city_ghoul_slope_lift(normal: Vector3) -> float:
	if not normal.is_finite() or normal.y<=.6:
		return 0.0
	return minf(.025,.10*Vector2(normal.x,normal.z).length()/normal.y)


static func update_city_ghoul_ground(root: Node, player: AnimationPlayer, lean: Vector2, support_lift := 0.0) -> void:
	var model := city_ghoul_model(root,player)
	if model==null or not model.has_meta(CITY_SOURCE_ORIGIN):
		return
	var source_origin: Vector3 = model.get_meta(CITY_SOURCE_ORIGIN)
	model.position=source_origin+Vector3.UP*city_ghoul_ground_height(lean)
	# Apply exact world-up displacement through the visual parent's basis, so
	# crouch/lean cannot turn a small lift into horizontal shoe motion.
	if support_lift>0.0:
		var parent := model.get_parent_node_3d()
		if parent!=null and absf(parent.global_basis.determinant())>.001:
			model.position+=parent.global_basis.inverse()*Vector3.UP*support_lift


static func animate(root: Node, action: String, again := false, pace := 1.0) -> void:
	var players := root.find_children("*","AnimationPlayer",true,false)
	if players.is_empty():
		return
	var animator: AnimationPlayer = players[0]
	var clips := animator.get_animation_list()
	# Exact names are mandatory for this intended model; otherwise the source
	# ordered "attack_idle"/"attack_run" steal its genuine idle/run.
	if action in ["idle","run","attack"] and is_city_ghoul_player(root,animator) and animator.has_animation(StringName(action)):
		clips=PackedStringArray([action])
	for clip in clips:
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
	var selected_path := path
	if path.is_empty() and spec.get("id","")=="ghoul" and ghoul_city_requested() and opening_ghoul_scene(spec)==GHOUL_CITY:
		selected_path=GHOUL_CITY
	var model := Visuals.mount(visual,spec if selected_path.is_empty() else {"mesh_path":selected_path})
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
	# The selected exact alternate alone has a verified source local floor
	# deficit. Preserve its source origin; move the visual child, not the body.
	if model and selected_path==GHOUL_CITY and model.scene_file_path==GHOUL_CITY and spec.id=="ghoul" and ghoul_city_requested():
		model.set_meta(CITY_SOURCE_ORIGIN,model.position)
		model.position+=Vector3.UP*CITY_GROUND_NEUTRAL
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
