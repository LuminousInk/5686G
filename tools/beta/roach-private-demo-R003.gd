extends SceneTree
# Disposable private game scenario. No production source modifications or saved project changes.
const SHA := "b36decdfd285d848703d8d0de9a074b93fdb7686b5dd0a55dcc6407c59264cc6"
const Rig = preload("res://actors/humanoid.gd")
const K := "giant_cockroach_armature|"
const SCALE := .36  # measured live source envelope requires <= .3919 for 1m height
var failed := 0
var passed := 0
var demo_game
var demo_enemy: CharacterBody3D
var proof := false
var drive := false

func _initialize() -> void:
	proof=OS.get_environment("ROACH_PROOF")=="1"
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
			demo_enemy.velocity=heading*3.8
			demo_enemy.velocity.y=-3
			demo_enemy.move_and_slide()

func make_groups(model: Node3D,sk: Skeleton3D) -> Array:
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

func source_bounds(model: Node3D,sk: Skeleton3D,groups: Array) -> AABB:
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

func prepare_source() -> Dictionary:
	var file := OS.get_environment("ROACH_GLB")
	if not check(FileAccess.file_exists(file) and FileAccess.get_sha256(file)==SHA,"exact private original roach SHA"):return {}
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
	var groups := make_groups(model,sk)
	if not check(groups.size()>0,"actual native CPU weighted source groups"):model.free();return {}
	sk.reset_bone_poses()
	var rest:=source_bounds(model,sk,groups)
	if not check(rest.position.distance_to(Vector3(-1.05161606,-.01853239,-2.05271199))*SCALE<.001 and rest.end.distance_to(Vector3(1.05161659,1.25372176,1.09996604))*SCALE<.001,"native rest bounds match raw source within 1mm preview"):model.free();return {}
	var durations := {"idle":1.3,"walking":.53333333,"Attack":.56666667,"death_start":.6}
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
		if name in ["Attack","death_start"] and not check(anim.loop_mode==Animation.LOOP_NONE,"source one-shot "+name):model.free();return {}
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
			if name in ["idle","walking"]:
				min_lows.x=minf(min_lows.x,pose.position.y)
				min_lows.y=maxf(min_lows.y,pose.position.y)
		ap.stop()
		if name=="death_start":death=bb
		else:
			live=bb if first else live.merge(bb)
			first=false
		print("ROACH_NATIVE_CLIP_BOUNDS ",name," ",bb)
	for name in ["idle","walking"]:
		ap.get_animation(K+str(name)).loop_mode=Animation.LOOP_LINEAR
	var floor_shift:float=-live.position.y*SCALE
	# Private fitted box envelope. Use original whole live pose source, not
	# original humanoid collision. No canonical collider is modified.
	var size:=live.size*SCALE
	var center:=live.get_center()*SCALE+Vector3(0,floor_shift,0)
	# Existing VisualRoot yaw PI expects source +Z. This source faces -Z;
	# nested yaw PI makes +Z at mount, then existing actor-facing applies.
	center=Vector3(-center.x,center.y,-center.z)
	var death_floor:=death.position.y*SCALE+floor_shift
	if not check(size.x<=1.5 and size.z<=2.0 and size.y<=1.0 and size.y>.15,"private roach collider calibration envelope"):model.free();return {}
	if not check((min_lows.y-min_lows.x)*SCALE<=.08,"source live idle/walking floor contact plausibility"):model.free();return {}
	# Corpse collider is disabled by existing game state. Record authored death visual as HOLD rather than pretending floor fit passes.
	if death_floor<-.05:print("ROACH_POST_DEATH_VISUAL_HOLD source floor displacement=",death_floor)
	print("ROACH_PRIVATE_CALIBRATION ",JSON.stringify({"scale":SCALE,"source_live_min":str(live.position),"source_live_max":str(live.end),"box_size":str(size),"box_center":str(center),"preview_floor_shift":floor_shift,"death_floor":death_floor,"idle_walk_floor_range":(min_lows.y-min_lows.x)*SCALE,"not_canonical":true}))
	return {"model":model,"ap":ap,"scale":SCALE,"center":center,"size":size,"floor":floor_shift}

func mount(game,source:Dictionary) -> CharacterBody3D:
	var enemy:CharacterBody3D=game.spawn_enemy("ghoul",Vector3(4,.003,12))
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
	enemy.set_meta("motion_clips",{"idle":StringName(K+"idle"),"walk":StringName(K+"walking"),"run":StringName(K+"walking"),"aim":StringName(K+"idle"),"attack":StringName(K+"Attack"),"death":StringName(K+"death_start"),"hit":StringName()})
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

func run() -> void:
	var source:=prepare_source()
	if source.is_empty():
		print("ROACH_PRIVATE_HOLD failed=",failed)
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
	check(enemy.get_meta("hp")==int(game.enemies["ghoul"].max_hp) and brain.spec==game.enemies["ghoul"],"existing fictional ghoul HP/profile unchanged")
	demo_game=game
	demo_enemy=enemy
	if not proof:
		check(true,"private single existing-behavior roach demo ready")
		drive=true
		return
	var p:CharacterBody3D=game.player
	p.position=Vector3(4,.003,15)
	await ticks(2)
	var hp:int=game.hp
	check(not brain.act() and enemy.get_meta("state")=="rush" and ap.current_animation==K+"walking" and game.hp==hp,"real existing pursuit uses authored walking")
	p.position=Vector3(4,.003,14)
	await ticks(2)
	var before:=enemy.position
	check(brain.act() and enemy.get_meta("state")=="attack" and ap.current_animation==K+"Attack" and game.hp==hp-int(brain.spec.game_damage),"existing virtual encounter event drives authored Attack")
	check(brain.act() and game.hp==hp-int(brain.spec.game_damage) and enemy.position==before and ap.current_animation==K+"Attack","unchanged existing event interval")
	var xp:int=game.progress.xp
	game.hurt(enemy,int(enemy.get_meta("hp")))
	check(not game.targets.has(enemy) and game.progress.xp==xp+20 and ap.current_animation==K+"death_start" and enemy.collision_layer==0,"actual existing defeat drives original death_start")
	await ticks(85)
	check(not is_instance_valid(enemy),"existing cleanup after authored death")
	print("ROACH_PRIVATE_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)

