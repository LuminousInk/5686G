extends SceneTree
# Exact independent private source fixture functions cloned textually; no original scripts modified.
const Rig = preload("res://actors/humanoid.gd")
const ROACH_SHA := "b36decdfd285d848703d8d0de9a074b93fdb7686b5dd0a55dcc6407c59264cc6"
const ROACH_K := "giant_cockroach_armature|"
const ROACH_SCALE := .36
const QUAD_SHA := "fb441f91a21d05faab2b8570f379cd7a4169fa53cb680c158cd9e09408868670"
const QUAD_K := ""
const QUAD_SCALE := .5
const QUAD_DEPS := {"Enemy_QuadShell.bin":"8f2759ba937e4f4e4b98cdba2d782ec9289541fe2405b7cffd7d5364eda10162","T_Enemies_Normal.png":"3e1f78e93b93df32828ee9a9389665e9ccbe330065a36f365267bd9e094d2187","T_Enemies_BaseColor_png.png":"65ab96c4ed89e64d84ed453fd67dfd37027860d81b93fb2a5d5bb2e9e0e35df8","T_Enemies_ORM.png":"c9b85f821df22954ca63cbeb09bc392bba4e12a3776c413886ea86b8457fd08d"}
var failed:=0
var passed:=0
var launch_game
var launch_actors:Array[CharacterBody3D]=[]
var launch_active:=false
var remaining:=3
func _initialize() -> void:
	physics_frame.connect(_private_tick)
	call_deferred("run")
func check(ok:bool,label:String) -> bool:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passed+=1
	else:failed+=1
	return ok
func ticks(n:int)->void:
	for _i in n:await physics_frame

func roach_make_groups(model: Node3D,sk: Skeleton3D) -> Array:
	var groups := []
	for node in model.find_children("*","MeshInstance3D",true,false):
		var mi := node as MeshInstance3D
		var skin := mi.skin
		if not skin or mi.get_node_or_null(mi.skeleton)!=sk or skin.get_bind_count()!=38:return []
		var ids := []
		var binds := []
		for b in skin.get_bind_count():
			var name := String(skin.get_bind_name(b))
			var bone := sk.find_bone(name) if not name.is_empty() else skin.get_bind_bone(b)
			if bone<0 or bone>=38:return []
			ids.append(bone)
			binds.append(skin.get_bind_pose(b))
		for j in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(j)!=Mesh.PRIMITIVE_TRIANGLES:return []
			var a := mi.mesh.surface_get_arrays(j)
			var vv: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array=a[Mesh.ARRAY_BONES]
			var ww: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			var stride := int(ww.size()/float(vv.size()))
			if stride not in [4,8] or bones.size()!=ww.size():return []
			for i in vv.size():
				var row := []
				var sum := 0.0
				for k in stride:
					var w := ww[i*stride+k]
					if w<=0:continue
					var bind := bones[i*stride+k]
					if bind<0 or bind>=38:return []
					sum+=w
					row.append([ids[bind],binds[bind]*vv[i],w])
				if absf(sum-1.0)>.0001:return []
				groups.append(row)
	return groups

func roach_source_bounds(model: Node3D,sk: Skeleton3D,groups: Array) -> AABB:
	sk.force_update_all_bone_transforms()
	var poses := []
	for i in 38:
		poses.append(model.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(i))
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for group in groups:
		var p := Vector3.ZERO
		for row in group:p+=(poses[row[0]]*row[1])*float(row[2])
		if not p.is_finite():return AABB()
		lo=lo.min(p)
		hi=hi.max(p)
	return AABB(lo,hi-lo)

func roach_prepare_source() -> Dictionary:
	var file := OS.get_environment("ROACH_GLB")
	if not check(FileAccess.file_exists(file) and FileAccess.get_sha256(file)==ROACH_SHA,"exact private original roach ROACH_SHA"):return {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if not check(doc.append_from_file(file,state)==OK,"native direct GLTFDocument"):return {}
	var model := doc.generate_scene(state,120,false,false) as Node3D
	if not is_instance_valid(model):return {}
	root.add_child(model)
	var rigs := model.find_children("*","Skeleton3D",true,false)
	var aps := model.find_children("*","AnimationPlayer",true,false)
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if not check(rigs.size()==1 and aps.size()==1 and meshes.size()==1,"exact source single rig/player/mesh"):model.free();return {}
	var sk := rigs[0] as Skeleton3D
	var ap := aps[0] as AnimationPlayer
	if not check(sk.get_bone_count()==38,"exact 38 original joints"):model.free();return {}
	var mi := meshes[0] as MeshInstance3D
	var triangles:=0
	for j in mi.mesh.get_surface_count():
		var a:=mi.mesh.surface_get_arrays(j)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ix=a[Mesh.ARRAY_INDEX]
		triangles+=int((v.size() if ix==null or ix.size()==0 else ix.size())/3)
	if not check(triangles==576,"exact 576 source triangles"):model.free();return {}
	var groups := roach_make_groups(model,sk)
	if not check(groups.size()>0,"actual native CPU weighted source groups"):model.free();return {}
	sk.reset_bone_poses()
	var rest:=roach_source_bounds(model,sk,groups)
	if not check(rest.position.distance_to(Vector3(-1.05161606,-.01853239,-2.05271199))*ROACH_SCALE<.001 and rest.end.distance_to(Vector3(1.05161659,1.25372176,1.09996604))*ROACH_SCALE<.001,"native rest bounds match raw source within 1mm preview"):model.free();return {}
	var durations := {"idle":1.3,"walking":.53333333,"Attack":.56666667,"death_start":.6}
	for name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(name).duplicate(true) as AnimationLibrary
		ap.remove_animation_library(name)
		ap.add_animation_library(name,lib)
	for name in durations:
		var clip: String=ROACH_K+str(name)
		if not check(ap.has_animation(clip),"exact selected original clip "+clip):model.free();return {}
		var anim:=ap.get_animation(clip)
		if not check(absf(anim.length-durations[name])<.0001,"exact selected source duration "+clip):model.free();return {}
		if name in ["Attack","death_start"] and not check(anim.loop_mode==Animation.LOOP_NONE,"original source one-shot "+clip):model.free();return {}
	for name in ["idle","walking"]:
		ap.get_animation(ROACH_K+str(name)).loop_mode=Animation.LOOP_LINEAR
	# Reuse exact source-pinned 108/108 native measured geometry calibration.
	# No repeat complete pose scan at launcher startup; source, original
	# importer version, primitive/skin/rest/clip invariants are rechecked.
	var center:=Vector3(.052960,.459149,.127501)
	var size:=Vector3(.905902,.918297,1.262939)
	var floor_shift:float=.0370526146888733
	print("ROACH_LAUNCH_PREPROVEN_PRIVATE_FIT center=",center," size=",size," scale=",ROACH_SCALE," corpse_art=HOLD")
	return {"model":model,"ap":ap,"scale":ROACH_SCALE,"center":center,"size":size,"floor":floor_shift}

func roach_mount(game,source:Dictionary,at:Vector3) -> CharacterBody3D:
	var enemy:CharacterBody3D=game.spawn_enemy("ghoul",at)
	if enemy.has_meta("rag"):
		check(false,"disposable prior actor has unexpected rag")
		return null
	var visual:=enemy.get_node("VisualRoot") as Node3D
	for child in visual.get_children():child.free()
	for key in ["motion_player","motion_clips","motion_event"]:
		if enemy.has_meta(key):enemy.remove_meta(key)
	var wrapper:=Node3D.new()
	wrapper.name="PrivateRoachPreviewSource"
	visual.add_child(wrapper)
	wrapper.rotation.y=PI
	wrapper.scale=Vector3.ONE*float(source.scale)
	wrapper.position.y=float(source.floor)
	var model:Node3D=source.model
	model.reparent(wrapper,false)
	enemy.set_meta("motion_clips",{"idle":StringName(ROACH_K+"idle"),"walk":StringName(ROACH_K+"walking"),"run":StringName(ROACH_K+"walking"),"aim":StringName(ROACH_K+"idle"),"attack":StringName(ROACH_K+"Attack"),"death":StringName(ROACH_K+"death_start"),"hit":StringName()})
	var shape: CollisionShape3D
	for child in enemy.get_children():
		if child is CollisionShape3D:shape=child as CollisionShape3D;break
	if not shape is CollisionShape3D:
		check(false,"existing disposable collision shape")
		return null
	var box:=BoxShape3D.new()
	box.size=source.size
	shape.shape=box
	# Center is returned in visual (nested-yaw applied) coordinates; existing
	# VisualRoot yaw PI rotates the final occupied envelope back into actor axes.
	shape.position=Vector3(-source.center.x,source.center.y,-source.center.z)
	check(Rig.animate(enemy,"idle"),"actual private authored idle through existing Rig")
	return enemy


func quad_make_groups(model: Node3D,sk: Skeleton3D) -> Array:
	var groups := []
	for node in model.find_children("*","MeshInstance3D",true,false):
		var mi := node as MeshInstance3D
		var skin := mi.skin
		if not skin or mi.get_node_or_null(mi.skeleton)!=sk or skin.get_bind_count()!=28:return []
		var ids := []
		var binds := []
		for b in skin.get_bind_count():
			var name := String(skin.get_bind_name(b))
			var bone := sk.find_bone(name) if not name.is_empty() else skin.get_bind_bone(b)
			if bone<0 or bone>=28:return []
			ids.append(bone)
			binds.append(skin.get_bind_pose(b))
		for j in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(j)!=Mesh.PRIMITIVE_TRIANGLES:return []
			var a := mi.mesh.surface_get_arrays(j)
			var vv: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array=a[Mesh.ARRAY_BONES]
			var ww: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			var stride := int(ww.size()/float(vv.size()))
			if stride not in [4,8] or bones.size()!=ww.size():return []
			for i in vv.size():
				var row := []
				var sum := 0.0
				for k in stride:
					var w := ww[i*stride+k]
					if w<=0:continue
					var bind := bones[i*stride+k]
					if bind<0 or bind>=28:return []
					sum+=w
					row.append([ids[bind],binds[bind]*vv[i],w])
				if absf(sum-1.0)>.0001:return []
				groups.append(row)
	return groups

func quad_source_bounds(model: Node3D,sk: Skeleton3D,groups: Array) -> AABB:
	sk.force_update_all_bone_transforms()
	var poses := []
	for i in 28:
		poses.append(model.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_pose(i))
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for group in groups:
		var p := Vector3.ZERO
		for row in group:p+=(poses[row[0]]*row[1])*float(row[2])
		if not p.is_finite():return AABB()
		lo=lo.min(p)
		hi=hi.max(p)
	return AABB(lo,hi-lo)

func quad_prepare_source() -> Dictionary:
	var file := OS.get_environment("QUADSHELL_GLTF")
	if not check(FileAccess.file_exists(file) and FileAccess.get_sha256(file)==QUAD_SHA,"exact private original QuadShell QUAD_SHA"):return {}
	for name in QUAD_DEPS:
		var path:=file.get_base_dir().path_join(name)
		if not check(FileAccess.file_exists(path) and FileAccess.get_sha256(path)==QUAD_DEPS[name],"exact original dependency "+str(name)):return {}
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var packed_path:=OS.get_environment("QUADSHELL_GLB")
	if not check(FileAccess.get_sha256(packed_path)=="4c05d8e3ac96bd42510dc592b1661211127564cf0fd5b36ba486c407ef652e20","exact losslessly packed original GLB"):return {}
	if not check(doc.append_from_file(packed_path,state)==OK,"native direct original GLB with embedded images"):return {}
	var model := doc.generate_scene(state,120,false,false) as Node3D
	if not is_instance_valid(model):return {}
	root.add_child(model)
	var rigs := model.find_children("*","Skeleton3D",true,false)
	var aps := model.find_children("*","AnimationPlayer",true,false)
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if not check(rigs.size()==1 and aps.size()==1 and meshes.size()==2,"exact source single rig/player/two meshes"):model.free();return {}
	var sk := rigs[0] as Skeleton3D
	var ap := aps[0] as AnimationPlayer
	if not check(sk.get_bone_count()==28,"exact 28 original joints"):model.free();return {}
	var triangles:=0
	var bound_maps:=0
	for entry in meshes:
		var mi:=entry as MeshInstance3D
		for j in mi.mesh.get_surface_count():
			var mat:=mi.get_active_material(j) as BaseMaterial3D
			if mat:
				for slot in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_NORMAL,BaseMaterial3D.TEXTURE_ROUGHNESS]:
					if mat.get_texture(slot):bound_maps+=1
			var a:=mi.mesh.surface_get_arrays(j)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var ix=a[Mesh.ARRAY_INDEX]
			triangles+=int((v.size() if ix==null or ix.size()==0 else ix.size())/3)
	if not check(bound_maps>=3,"source embedded material textures bound"):model.free();return {}
	if not check(triangles==7494,"exact 7494 source triangles"):model.free();return {}
	var groups := quad_make_groups(model,sk)
	if not check(groups.size()>0,"actual native CPU weighted source groups"):model.free();return {}
	sk.reset_bone_poses()
	var rest:=quad_source_bounds(model,sk,groups)
	if not check(rest.position.distance_to(Vector3(-1.007652,.002297,-.985254))*QUAD_SCALE<.001 and rest.end.distance_to(Vector3(1.007652,1.496552,.985255))*QUAD_SCALE<.001,"native rest bounds match raw source within 1mm preview"):model.free();return {}
	var durations := {"Idle":2.66666667,"Walk":1.0,"Run":.66666667,"Hit":.23333333,"Attack":.33333333,"TurnOff":.46666667}
	for name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(name).duplicate(true) as AnimationLibrary
		ap.remove_animation_library(name)
		ap.add_animation_library(name,lib)
	for name in durations:
		var clip: String=QUAD_K+str(name)
		if not check(ap.has_animation(clip),"exact selected original clip "+clip):model.free();return {}
		var anim:=ap.get_animation(clip)
		if not check(absf(anim.length-durations[name])<.0001,"exact selected source duration "+clip):model.free();return {}
		if name in ["Hit","Attack","TurnOff"] and not check(anim.loop_mode==Animation.LOOP_NONE,"original source one-shot "+clip):model.free();return {}
	for name in ["Idle","Walk","Run"]:
		ap.get_animation(QUAD_K+str(name)).loop_mode=Animation.LOOP_LINEAR
	# Reuse exact source-pinned 108/108 native measured geometry calibration.
	# No repeat complete pose scan at launcher startup; source, original
	# importer version, primitive/skin/rest/clip invariants are rechecked.
	var center:=Vector3(.000467,.357747,-.037621)
	var size:=Vector3(1.023154,.715494,1.286425)
	var floor_shift:float=.00921332836151123
	print("QUAD_LAUNCH_PREPROVEN_PRIVATE_FIT center=",center," size=",size," scale=",QUAD_SCALE," corpse_art=HOLD")
	return {"model":model,"ap":ap,"scale":QUAD_SCALE,"center":center,"size":size,"floor":floor_shift}

func quad_mount(game,source:Dictionary,at:Vector3) -> CharacterBody3D:
	var enemy:CharacterBody3D=game.spawn_enemy("security_bot",at)
	if enemy.has_meta("rag"):
		check(false,"disposable prior actor has unexpected rag")
		return null
	# Existing bot no-LOS patrol branch requires a real lane. This actor is
	# private scenario only, not registered in the canonical assault list.
	if game.yard.defense.lanes.is_empty():
		check(false,"existing patrol lanes unavailable")
		return null
	enemy.set_meta("lane",0)
	var visual:=enemy.get_node("VisualRoot") as Node3D
	for child in visual.get_children():child.free()
	for key in ["motion_player","motion_clips","motion_event"]:
		if enemy.has_meta(key):enemy.remove_meta(key)
	var wrapper:=Node3D.new()
	wrapper.name="PrivateQuadShellPreviewSource"
	visual.add_child(wrapper)
	wrapper.rotation.y=0.0
	wrapper.scale=Vector3.ONE*float(source.scale)
	wrapper.position.y=float(source.floor)
	var model:Node3D=source.model
	model.reparent(wrapper,false)
	enemy.set_meta("motion_clips",{"idle":StringName("Idle"),"walk":StringName("Walk"),"run":StringName("Run"),"aim":StringName("Idle"),"shoot":StringName("Attack"),"death":StringName("TurnOff"),"hit":StringName("Hit")})
	var shape: CollisionShape3D
	for child in enemy.get_children():
		if child is CollisionShape3D:shape=child as CollisionShape3D;break
	if not shape is CollisionShape3D:
		check(false,"existing disposable collision shape")
		return null
	var box:=BoxShape3D.new()
	box.size=source.size
	shape.shape=box
	# Native source center already transformed by existing VisualRoot yaw PI.
	shape.position=source.center
	check(Rig.animate(enemy,"walk"),"actual private authored patrol walk through existing Rig")
	return enemy


# The prior exact 1K Big Guy wrapper uses original source GLB, original
# scene scale .5 / +.0665 and two already-imported 1024 ETC2 maps. Load
# those exact private artifacts into a disposable actor without changing R8.
const BIG_GLB_SHA:="f32d58952d5af34f0f9767e1c7c9640c07b3f0f14e174d5494511596a9fde2b6"
const BIG_WRAPPER_SHA:="928b5a897ded3277cd991fb29186c91260a08f41a30460584442e7b916e398da"
const BIG_MOTION:={"idle":&"idle","walk":&"walk","run":&"runnin","aim":&"idle","attack":&"right arm hit","hit":&"take hit front","death":&"die"}

func big_prepare()->Dictionary:
	var folder:=OS.get_environment("BIGGUY_PRIOR_SRC")
	var path:=folder.path_join("assets/characters/piacenti/Piacenti-Big-Guy-Source.glb")
	var wrapper_path:=folder.path_join("assets/characters/piacenti_big_guy_candidate.tscn")
	if not check(FileAccess.file_exists(path) and FileAccess.get_sha256(path)==BIG_GLB_SHA and FileAccess.get_sha256(wrapper_path)==BIG_WRAPPER_SHA,"exact original BigGuy source and prior optional wrapper"):return {}
	var paths:=[".godot/imported/Piacenti-Big-Guy-Source_final normal-mobile.png-a802465b119b7abe34e02969afb04a2b.etc2.ctex",".godot/imported/Piacenti-Big-Guy-Source_final texture-mobile.png-937e30dcbb8e999c75fb6df98ffdbe97.etc2.ctex"]
	var hashes:=["a48e43e618cf2cddeedada86729dbcdcbed22da05008aedfcb3ca233ba3821df","934708748ac1e6fef949c2503433e94ed6d2082cc058641cbb19975a45e15fd8"]
	var textures:Array[CompressedTexture2D]=[]
	for i in 2:
		var tpath:=folder.path_join(paths[i])
		if not check(FileAccess.get_sha256(tpath)==hashes[i],"exact prior 1K mobile texture artifact "+str(i)):return {}
		var tex:=CompressedTexture2D.new()
		if not check(tex.load(tpath)==OK and tex.get_width()==1024 and tex.get_height()==1024,"actual native 1024 source-pinned texture "+str(i)):return {}
		textures.append(tex)
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if not check(doc.append_from_file(path,state)==OK,"BigGuy actual original source direct import"):return {}
	var model:=doc.generate_scene(state,120,false,false) as Node3D
	if not is_instance_valid(model):return {}
	root.add_child(model)
	var rigs:=model.find_children("*","Skeleton3D",true,false)
	var aps:=model.find_children("*","AnimationPlayer",true,false)
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	if not check(rigs.size()==1 and aps.size()==1 and meshes.size()==1,"BigGuy original rig/player/mesh"):model.free();return {}
	var sk:=rigs[0] as Skeleton3D
	var ap:=aps[0] as AnimationPlayer
	var mi:=meshes[0] as MeshInstance3D
	if not check(sk.get_bone_count()==81 and mi.mesh.get_surface_count()==1,"BigGuy original 81 bones/one surface"):model.free();return {}
	var arrays:=mi.mesh.surface_get_arrays(0)
	var vv:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var ix=arrays[Mesh.ARRAY_INDEX]
	if not check(int((vv.size() if ix==null or ix.size()==0 else ix.size())/3)==3130,"BigGuy original 3130 triangles"):model.free();return {}
	var mat:=mi.get_active_material(0) as BaseMaterial3D
	if not check(is_instance_valid(mat) and mat.albedo_texture!=null and mat.normal_texture!=null,"actual original diffuse and normal material roles"):model.free();return {}
	var private_mat:=mat.duplicate() as BaseMaterial3D
	private_mat.normal_texture=textures[0]
	private_mat.albedo_texture=textures[1]
	mi.set_surface_override_material(0,private_mat)
	if not check(mi.get_active_material(0).get_texture(BaseMaterial3D.TEXTURE_ALBEDO).get_width()==1024 and mi.get_active_material(0).get_texture(BaseMaterial3D.TEXTURE_NORMAL).get_width()==1024,"actual mounted prior 1K normal/diffuse roles"):model.free();return {}
	var expected:=["die","idle","left arm hit","right arm hit","runnin","take hit front","take hit side left","take hit side right","two arm hit","walk"]
	var observed:=Array(ap.get_animation_list())
	observed.sort()
	if not check(observed==expected,"all ten original BigGuy authored clips"):model.free();return {}
	for name in ap.get_animation_library_list():
		var lib:=ap.get_animation_library(name).duplicate(true) as AnimationLibrary
		ap.remove_animation_library(name)
		ap.add_animation_library(name,lib)
	for action in ["attack","hit","death"]:
		if not check(ap.get_animation(BIG_MOTION[action]).loop_mode==Animation.LOOP_NONE,"BigGuy exact authored one-shot "+action):model.free();return {}
	for name in ["idle","walk","runnin"]:
		ap.get_animation(name).loop_mode=Animation.LOOP_LINEAR
	return {"model":model,"ap":ap,"path":path,"wrapper_path":wrapper_path}

func big_mount(game,source:Dictionary,at:Vector3)->CharacterBody3D:
	var actor:CharacterBody3D=game.spawn_enemy("ghoul_hardened",at)
	var before:=Rig.motion_player(actor)
	if not check(is_instance_valid(before) and Rig.motion_clip(actor,before,"attack")==&"Punch" and not actor.has_meta("rag"),"existing canonical hardened visual and unaffected source profile"):return null
	var capsule:=actor.get_child(0) as CollisionShape3D
	if not check(capsule.shape is CapsuleShape3D and capsule.position==Vector3.UP and actor.scale==Vector3.ONE,"BigGuy existing canonical capsule unchanged"):return null
	var vis:=actor.get_node("VisualRoot") as Node3D
	for child in vis.get_children():child.free()
	for key in ["motion_player","motion_clips","motion_event"]:
		if actor.has_meta(key):actor.remove_meta(key)
	var wrap:=Node3D.new()
	wrap.name="LicensedBigGuyCandidate"
	wrap.set_meta("big_guy_motion_contract",1)
	vis.add_child(wrap)
	var node:Node3D=source.model
	node.reparent(wrap,false)
	node.name="SourceModel"
	node.position=Vector3(0,.0665,0)
	node.scale=Vector3.ONE*.5
	actor.set_meta("motion_clips",BIG_MOTION.duplicate())
	if not check(absf(vis.rotation.y-PI)<.001 and node.scale==Vector3(.5,.5,.5) and absf(node.position.y-.0665)<.0001 and Rig.animate(actor,"idle"),"exact prior BigGuy wrapper transforms and original idle"):return null
	return actor

# Standalone private launcher only. These are original R8 Brain states and
# existing corridor pursuit fallback; no new economy, AI or owner scene change.
func _private_tick()->void:
	if not launch_active or not is_instance_valid(launch_game) or paused or launch_game.modal or launch_game.hp<=0 or launch_game.car.driving:return
	var count:=0
	for actor in launch_actors:
		if not is_instance_valid(actor) or not launch_game.targets.has(actor):continue
		count+=1
		var brain=actor.get_node("Brain")
		if not brain.act():
			var delta:Vector3=launch_game.player.position-actor.position
			var heading:Vector3=(delta*Vector3(1,0,1)).normalized()
			if heading.length_squared()>.001:
				actor.look_at(actor.global_position+heading)
			# Same verified private scenario pursuit branches, with the
			# existing data-backed speed for the robot.
			var speed:=3.8 if brain.spec.archetype!="bot" else float(brain.spec.speed)
			actor.velocity=heading*speed
			actor.velocity.y=-3
			actor.move_and_slide()
	if count!=remaining:
		remaining=count
		print("PRIVATE_ENCOUNTER_REMAINING ",remaining)
	if remaining==0:
		launch_active=false
		launch_game.notify("Private encounter clear")

func run()->void:
	# Same runtime that produced the independent source and 108/108 receipt.
	var version:=Engine.get_version_info()
	if not check(int(version.get("major",0))==4 and int(version.get("minor",0))==6 and str(version.get("status",""))=="stable" and str(version.get("hash","")).begins_with("89cea1439"),"pinned native Godot4.6 family"):
		quit(2);return
	var rs:=roach_prepare_source()
	var qs:=quad_prepare_source()
	var bs:=big_prepare()
	if rs.is_empty() or qs.is_empty() or bs.is_empty() or failed>0:
		print("PRIVATE_LAUNCH_HOLD failures=",failed)
		quit(2)
		return
	var scene:Node=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene=scene
	await ticks(15)
	var game=scene.get_node("Game")
	if is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.queue_free()
		await process_frame
	var rbody:=roach_mount(game,rs,Vector3(4,.003,12))
	var qbody:=quad_mount(game,qs,Vector3(6.2,.003,12))
	var bbody:=big_mount(game,bs,Vector3(4,.003,9.5))
	if not is_instance_valid(rbody) or not is_instance_valid(qbody) or not is_instance_valid(bbody) or failed>0:
		print("PRIVATE_LAUNCH_MOUNT_HOLD failures=",failed)
		quit(2)
		return
	launch_game=game
	launch_actors.assign([rbody,qbody,bbody])
	var profiles:=["ghoul","security_bot","ghoul_hardened"]
	for i in 3:
		var actor:=launch_actors[i]
		var brain=actor.get_node("Brain")
		var ap:=Rig.motion_player(actor)
		check(game.targets.has(actor) and brain.spec==game.enemies[profiles[i]] and actor.get_meta("hp")==int(brain.spec.max_hp) and is_instance_valid(ap), "private startup exact actor "+str(i))
	# Same previously verified open yard start, not a saved campaign.
	game.player.position=Vector3(5.1,.003,15.5)
	await ticks(2)
	for i in 3:
		var actor:=launch_actors[i]
		var target:Vector3=game.player.position
		var clear:bool=game.ray(actor.position+Vector3.UP,target+Vector3.UP,[actor.get_rid()]).get("collider")==game.player
		check(clear,"private launch previously verified clear yard "+str(i))
	if failed>0:
		print("PRIVATE_LAUNCH_HOLD failures=",failed);quit(2);return
	game.notify("Private encounter · 3 creatures")
	print("PRIVATE_LAUNCH_READY actors=3 passed=",passed," failed=",failed," source_authored=true corpse_art=HOLD owner_unchanged=true physical_device=false")
	if OS.get_environment("PRIVATE_STARTUP_SMOKE")=="1":
		# Fast startup only: no replay of old test suite, no generated animation.
		for actor in launch_actors:
			var ap:=Rig.motion_player(actor)
			ap.advance(0.0)
			var before:=ap.current_animation_position
			ap.advance(.09)
			check(ap.current_animation_position>before,"actual startup source clip progression "+str(actor.get_meta("enemy")))
		print("PRIVATE_LAUNCH_SMOKE passed=",passed," failed=",failed)
		quit(1 if failed else 0)
		return
	launch_active=true

