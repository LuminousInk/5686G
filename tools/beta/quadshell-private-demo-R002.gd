extends SceneTree
# Disposable private game scenario. No production source modifications or saved project changes.
const SHA := "fb441f91a21d05faab2b8570f379cd7a4169fa53cb680c158cd9e09408868670"
const DEPS := {"Enemy_QuadShell.bin":"8f2759ba937e4f4e4b98cdba2d782ec9289541fe2405b7cffd7d5364eda10162","T_Enemies_Normal.png":"3e1f78e93b93df32828ee9a9389665e9ccbe330065a36f365267bd9e094d2187","T_Enemies_BaseColor_png.png":"65ab96c4ed89e64d84ed453fd67dfd37027860d81b93fb2a5d5bb2e9e0e35df8","T_Enemies_ORM.png":"c9b85f821df22954ca63cbeb09bc392bba4e12a3776c413886ea86b8457fd08d"}
const Rig = preload("res://actors/humanoid.gd")
const K := ""
const SCALE := .5 # Explicit half-source-scale private preview only
var failed := 0
var passed := 0
var demo_game
var demo_enemy: CharacterBody3D
var proof := false
var drive := false

func _initialize() -> void:
	proof=OS.get_environment("QUADSHELL_PROOF")=="1"
	physics_frame.connect(_demo_tick)
	call_deferred("run")

func check(ok: bool,label: String) -> bool:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passed+=1
	else:failed+=1
	return ok

func ticks(n: int) -> void:
	for _i in n:await physics_frame

# Actual existing corridor pursuit fallback after Brain.act(); scoped to this
# single private scenario actor, no new AI or actor/game-state contracts.
func _demo_tick() -> void:
	if drive and is_instance_valid(demo_enemy) and demo_game.targets.has(demo_enemy):
		var brain=demo_enemy.get_node("Brain")
		if not brain.act():
			var delta: Vector3=demo_game.player.position-demo_enemy.position
			var heading: Vector3=(delta*Vector3(1,0,1)).normalized()
			if heading.length_squared()>.001:
				demo_enemy.look_at(demo_enemy.global_position+heading)
			demo_enemy.velocity=heading*float(brain.spec.speed)
			demo_enemy.velocity.y=-3
			demo_enemy.move_and_slide()

func make_groups(model: Node3D,sk: Skeleton3D) -> Array:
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

func source_bounds(model: Node3D,sk: Skeleton3D,groups: Array) -> AABB:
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

func prepare_source() -> Dictionary:
	var file := OS.get_environment("QUADSHELL_GLTF")
	if not check(FileAccess.file_exists(file) and FileAccess.get_sha256(file)==SHA,"exact private original QuadShell SHA"):return {}
	for name in DEPS:
		var path:=file.get_base_dir().path_join(name)
		if not check(FileAccess.file_exists(path) and FileAccess.get_sha256(path)==DEPS[name],"exact original dependency "+str(name)):return {}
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
	var groups := make_groups(model,sk)
	if not check(groups.size()>0,"actual native CPU weighted source groups"):model.free();return {}
	sk.reset_bone_poses()
	var rest:=source_bounds(model,sk,groups)
	if not check(rest.position.distance_to(Vector3(-1.007652,.002297,-.985254))*SCALE<.001 and rest.end.distance_to(Vector3(1.007652,1.496552,.985255))*SCALE<.001,"native rest bounds match raw source within 1mm preview"):model.free();return {}
	var durations := {"Idle":2.66666667,"Walk":1.0,"Run":.66666667,"Hit":.23333333,"Attack":.33333333,"TurnOff":.46666667}
	# Direct GLTFDocument scene owns its source animation library; clone to make
	# demo-only loop flags explicitly private, preserving exact authored keys.
	for name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(name).duplicate(true) as AnimationLibrary
		ap.remove_animation_library(name)
		ap.add_animation_library(name,lib)
	var live:=AABB()
	var first:=true
	var death:=AABB()
	var min_lows:=Vector2(INF,-INF)
	for name in durations:
		var clip: String = K+str(name)
		if not check(ap.has_animation(clip),"source authored "+clip):model.free();return {}
		var anim:=ap.get_animation(clip)
		if not check(absf(anim.length-durations[name])<.0001,"exact source duration "+name):model.free();return {}
		if name in ["Hit","Attack","TurnOff"] and not check(anim.loop_mode==Animation.LOOP_NONE,"source one-shot "+name):model.free();return {}
		anim.loop_mode=Animation.LOOP_NONE
		ap.play(clip)
		var bb:=AABB()
		var sample_first:=true
		# Native samples every half-frame at authored 30fps plus exact end.
		var steps:=ceili(anim.length*60.0)
		for i in range(steps+1):
			ap.seek(minf(float(i)/60.0,anim.length),true)
			var pose:=source_bounds(model,sk,groups)
			if pose.size==Vector3.ZERO:model.free();return {}
			bb=pose if sample_first else bb.merge(pose)
			sample_first=false
			if name in ["Idle","Walk","Run"]:
				min_lows.x=minf(min_lows.x,pose.position.y)
				min_lows.y=maxf(min_lows.y,pose.position.y)
		ap.stop()
		if name=="TurnOff":death=bb
		else:
			live=bb if first else live.merge(bb)
			first=false
		print("QUADSHELL_NATIVE_CLIP_BOUNDS ",name," ",bb)
	for name in ["Idle","Walk","Run"]:
		ap.get_animation(K+str(name)).loop_mode=Animation.LOOP_LINEAR
	var floor_shift:float=-live.position.y*SCALE
	# Private fitted box envelope. Use original whole live pose source, not
	# original humanoid collision. No canonical collider is modified.
	var size:=live.size*SCALE
	var center:=live.get_center()*SCALE+Vector3(0,floor_shift,0)
	# Original source +Z front; existing VisualRoot yaw PI is sufficient.
	center=Vector3(-center.x,center.y,-center.z)
	var death_floor:=death.position.y*SCALE+floor_shift
	if not check(size.x<=1.5 and size.z<=2.0 and size.y<=1.0 and size.y>.15,"private QuadShell collider calibration envelope"):model.free();return {}
	if not check((min_lows.y-min_lows.x)*SCALE<=.08,"source live idle/walk/run floor contact plausibility"):model.free();return {}
	# Corpse collider is disabled by existing game state. Record authored death visual as HOLD rather than pretending floor fit passes.
	if death_floor<-.05:print("QUADSHELL_POST_DEATH_VISUAL_HOLD source floor displacement=",death_floor)
	print("QUADSHELL_PRIVATE_CALIBRATION ",JSON.stringify({"scale":SCALE,"source_live_min":str(live.position),"source_live_max":str(live.end),"box_size":str(size),"box_center":str(center),"preview_floor_shift":floor_shift,"death_floor":death_floor,"idle_walk_floor_range":(min_lows.y-min_lows.x)*SCALE,"not_canonical":true}))
	return {"model":model,"ap":ap,"scale":SCALE,"center":center,"size":size,"floor":floor_shift}

func mount(game,source:Dictionary) -> CharacterBody3D:
	var enemy:CharacterBody3D=game.spawn_enemy("security_bot",Vector3(4,.003,12))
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

func run() -> void:
	var source:=prepare_source()
	if source.is_empty():
		print("QUADSHELL_PRIVATE_HOLD failed=",failed)
		quit(2)
		return
	var scene:Node=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene=scene
	await ticks(15)
	var game=scene.get_node("Game")
	if proof and is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.queue_free()
		await process_frame
	var enemy:=mount(game,source)
	if not is_instance_valid(enemy) or failed>0:
		quit(2)
		return
	var brain=enemy.get_node("Brain")
	var ap:=Rig.motion_player(enemy)
	check(enemy.get_meta("hp")==int(game.enemies["security_bot"].max_hp) and brain.spec==game.enemies["security_bot"],"existing fictional security_bot HP/profile unchanged")
	demo_game=game
	demo_enemy=enemy
	if not proof:
		check(true,"private single existing-behavior QuadShell demo ready")
		drive=true
		return
	var p:CharacterBody3D=game.player
	p.position=Vector3(4,.003,15)
	await ticks(2)
	var hp:int=game.hp
	check(ap.current_animation=="Walk" and game.hp==hp,"existing patrol visual source Walk")
	brain.enter("rush")
	check(ap.current_animation=="Run","existing source run transition")
	var before:=enemy.position
	check(brain.act() and enemy.get_meta("state")=="attack" and ap.current_animation=="Attack" and game.hp==hp-int(brain.spec.game_damage),"existing virtual bot event drives original Attack")
	check(brain.act() and game.hp==hp-int(brain.spec.game_damage) and enemy.position==before and ap.current_animation=="Attack","unchanged existing event interval")
	var old_hp:int=enemy.get_meta("hp")
	game.hurt(enemy,1)
	check(enemy.get_meta("hp")==old_hp-1 and ap.current_animation=="Hit","existing nonfatal event drives original Hit")
	var xp:int=game.progress.xp
	game.hurt(enemy,int(enemy.get_meta("hp")))
	check(not game.targets.has(enemy) and game.progress.xp==xp+20 and ap.current_animation=="TurnOff" and enemy.collision_layer==0,"actual existing defeat drives original TurnOff")
	await ticks(85)
	check(not is_instance_valid(enemy),"existing cleanup after authored death")
	print("QUADSHELL_PRIVATE_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)


