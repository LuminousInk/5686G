extends Node
# Private optional scene child only. Not present in canonical R8 main.tscn.
# Imported PackedScenes are staged and hash-qualified before export.
const Rig = preload("res://actors/humanoid.gd")
const K := "giant_cockroach_armature|"
const MODELS := [
	{
		"id":"ghoul","label":"Roach","path":"res://demo/creatures/RoachSourcePacked.res","at":Vector3(4,.003,12),
		"bones":38,"meshes":1,"tris":576,"scale":.36,"floor":.0370526146888733,"yaw":PI,
		"shape_size":Vector3(.905902,.918297,1.262939),"shape_center":Vector3(-.052960,.459149,-.127501),
		"clips":{"idle":&"giant_cockroach_armature|idle","walk":&"giant_cockroach_armature|walking","run":&"giant_cockroach_armature|walking","aim":&"giant_cockroach_armature|idle","attack":&"giant_cockroach_armature|Attack","death":&"giant_cockroach_armature|death_start","hit":&""},
		"cycles":["giant_cockroach_armature|idle","giant_cockroach_armature|walking"],
		"events":["giant_cockroach_armature|Attack","giant_cockroach_armature|death_start"],
		"lengths":{"giant_cockroach_armature|idle":1.3,"giant_cockroach_armature|walking":.53333333,"giant_cockroach_armature|Attack":.56666667,"giant_cockroach_armature|death_start":.6}
	},
	{
		"id":"security_bot","label":"QuadShell","path":"res://demo/creatures/QuadShellSourcePacked.res","at":Vector3(6.2,.003,12),
		"bones":28,"meshes":2,"tris":7494,"scale":.5,"floor":.00921332836151123,"yaw":0.0,
		"shape_size":Vector3(1.023154,.715494,1.286425),"shape_center":Vector3(.000467,.357747,-.037621),
		"clips":{"idle":&"Idle","walk":&"Walk","run":&"Run","aim":&"Idle","shoot":&"Attack","hit":&"Hit","death":&"TurnOff"},
		"cycles":["Idle","Walk","Run"],"events":["Hit","Attack","TurnOff"],
		"lengths":{"Idle":2.66666667,"Walk":1.0,"Run":.66666667,"Hit":.23333333,"Attack":.33333333,"TurnOff":.46666667}
	},
	{
		"id":"ghoul_hardened","label":"Big Guy","path":"res://assets/characters/piacenti_big_guy_candidate.tscn","at":Vector3(4,.003,9.5),
		"bones":81,"meshes":1,"tris":3130,"scale":.5,"floor":.0665,"yaw":0.0,
		"clips":{"idle":&"idle","walk":&"walk","run":&"runnin","aim":&"idle","attack":&"right arm hit","hit":&"take hit front","death":&"die"},
		"cycles":["idle","walk","runnin"],"events":["right arm hit","take hit front","die"],
		"lengths":{}
	}
]
var game
var active_actors:Array[CharacterBody3D]=[]
var remaining:=3
var smoke:=false
var passed:=0
var failed:=false

func _ready()->void:
	set_physics_process(false)
	smoke="--private-creature-smoke" in OS.get_cmdline_user_args()
	call_deferred("_start")

func check(ok:bool,label:String)->bool:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passed+=1
	else:failed=true
	return ok

func stop_with_hold()->void:
	set_physics_process(false)
	for actor in active_actors:
		if is_instance_valid(actor):
			game.targets.erase(actor)
			actor.queue_free()
	active_actors.clear()
	if is_instance_valid(game):
		if not is_instance_valid(game.dummy):
			game.dummy=game.spawn_enemy("raider",Vector3(4,0,12))
		game.notify("Private creatures unavailable")
	print("PRIVATE_CREATURE_MOBILE_HOLD")
	if smoke:get_tree().quit(2)

func prepare(spec:Dictionary)->Node3D:
	var path:String=spec.path
	if not check(ResourceLoader.exists(path,"PackedScene"),spec.label+" exact imported asset path"):return null
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if not check(is_instance_valid(packed),spec.label+" actual PackedScene"):return null
	var model:=packed.instantiate() as Node3D
	if not is_instance_valid(model):return null
	var rigs:=model.find_children("*","Skeleton3D",true,false)
	var aps:=model.find_children("*","AnimationPlayer",true,false)
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	if not check(rigs.size()==1 and aps.size()==1 and meshes.size()==spec.meshes,spec.label+" exact native rig/player/meshes"):model.free();return null
	var sk:=rigs[0] as Skeleton3D
	var ap:=aps[0] as AnimationPlayer
	if not check(sk.get_bone_count()==spec.bones,spec.label+" exact source bones"):model.free();return null
	var tris:=0
	var valid:=true
	var slots:=0
	for entry in meshes:
		var mi:=entry as MeshInstance3D
		if not mi.mesh or not is_instance_valid(mi.skin) or mi.get_node_or_null(mi.skeleton)!=sk or mi.skin.get_bind_count()!=spec.bones:
			valid=false;break
		for surface in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:
				valid=false;break
			var a:=mi.mesh.surface_get_arrays(surface)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var idx=a[Mesh.ARRAY_INDEX]
			tris+=int((v.size() if idx==null or idx.size()==0 else idx.size())/3)
			var mat:=mi.get_active_material(surface) as BaseMaterial3D
			if mat:
				for slot in [BaseMaterial3D.TEXTURE_ALBEDO,BaseMaterial3D.TEXTURE_NORMAL,BaseMaterial3D.TEXTURE_ROUGHNESS]:
					var tex:=mat.get_texture(slot)
					if tex:
						slots+=1
						if tex.get_width()>2048 or tex.get_height()>2048:valid=false
				if spec.id=="ghoul_hardened":
					valid=valid and mat.albedo_texture!=null and mat.normal_texture!=null and mat.albedo_texture.get_width()==1024 and mat.albedo_texture.get_height()==1024 and mat.normal_texture.get_width()==1024 and mat.normal_texture.get_height()==1024
	if not check(valid and tris==spec.tris and slots>0,spec.label+" original geometry/skins and qualified material maps"):model.free();return null
	if spec.id=="ghoul_hardened":
		var authored_source:=model.get_node_or_null("SourceModel") as Node3D
		if not check(model.get_meta("big_guy_motion_contract",0)==1 and is_instance_valid(authored_source) and authored_source.scale==Vector3(.5,.5,.5) and absf(authored_source.position.y-.0665)<.0001,spec.label+" exact prior optional wrapper transform"):model.free();return null
		var expected:=["die","idle","left arm hit","right arm hit","runnin","take hit front","take hit side left","take hit side right","two arm hit","walk"]
		var observed:=Array(ap.get_animation_list())
		observed.sort()
		if not check(observed==expected,spec.label+" original ten source clips"):model.free();return null
	for action in spec.clips:
		var clip:StringName=spec.clips[action]
		if clip.is_empty():continue
		if not check(ap.has_animation(clip),spec.label+" exact authored "+str(clip)):model.free();return null
	for clip in spec.lengths:
		if not check(absf(ap.get_animation(clip).length-float(spec.lengths[clip]))<.0001,spec.label+" source clip length "+str(clip)):model.free();return null
	for clip in spec.events:
		if not check(ap.get_animation(clip).loop_mode==Animation.LOOP_NONE,spec.label+" source one-shot "+str(clip)):model.free();return null
	# Isolated per-instance resource library; source tracks unchanged.
	for name in ap.get_animation_library_list():
		var lib:=ap.get_animation_library(name).duplicate(true) as AnimationLibrary
		ap.remove_animation_library(name)
		ap.add_animation_library(name,lib)
	for clip in spec.cycles:
		ap.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	return model

func mount(spec:Dictionary,model:Node3D)->CharacterBody3D:
	var actor:CharacterBody3D=game.spawn_enemy(spec.id,spec.at)
	if not is_instance_valid(actor):return null
	active_actors.append(actor)
	var collision:=actor.get_child(0) as CollisionShape3D
	if not check(is_instance_valid(collision) and collision.shape is CapsuleShape3D and collision.position==Vector3.UP and actor.scale==Vector3.ONE and not actor.has_meta("rag"),spec.label+" current existing actor contract"):return null
	if spec.id=="security_bot":
		if game.yard.defense.lanes.is_empty():return null
		actor.set_meta("lane",0)
	var visual:=actor.get_node("VisualRoot") as Node3D
	for child in visual.get_children():child.free()
	for key in ["motion_player","motion_clips","motion_event"]:
		if actor.has_meta(key):actor.remove_meta(key)
	var wrapper:=Node3D.new()
	wrapper.name="PrivateSourceVisual"
	visual.add_child(wrapper)
	wrapper.add_child(model)
	if spec.id=="ghoul_hardened":
		# Exact prior PackedScene already owns its original wrapper scale/offset.
		# Do not scale twice; keep existing actor capsule.
		pass
	else:
		wrapper.rotation.y=float(spec.yaw)
		wrapper.scale=Vector3.ONE*float(spec.scale)
		wrapper.position.y=float(spec.floor)
		# Only this disposable noncanonical debug actor uses the already
		# measured source envelope. No production collider change.
		var box:=BoxShape3D.new()
		box.size=spec.shape_size
		collision.shape=box
		collision.position=spec.shape_center
	actor.set_meta("motion_clips",spec.clips.duplicate())
	var brain=actor.get_node("Brain")
	var ap:=Rig.motion_player(actor)
	if not check(is_instance_valid(ap) and brain.spec==game.enemies[spec.id] and actor.get_meta("hp")==int(brain.spec.max_hp) and Rig.animate(actor,"walk" if spec.id=="security_bot" else "idle"),spec.label+" actual original mounted animation/profile"):return null
	return actor

func _start()->void:
	# Parent runtime_loader assembles Game synchronously after child _ready.
	for i in 15:await get_tree().physics_frame
	game=get_parent().get_node_or_null("Game")
	if not check(is_instance_valid(game), "existing R8 Game available"):
		stop_with_hold();return
	var prepared:Array[Node3D]=[]
	for spec in MODELS:
		var model:=prepare(spec)
		if not is_instance_valid(model):
			for prior in prepared:prior.free()
			stop_with_hold();return
		prepared.append(model)
	for i in MODELS.size():
		var actor:=mount(MODELS[i],prepared[i])
		if not is_instance_valid(actor):
			for j in range(i,prepared.size()):
				if is_instance_valid(prepared[j]) and prepared[j].get_parent()==null:prepared[j].free()
			stop_with_hold();return
	# Only after all three successfully mount, replace the disposable
	# practice target in the private scene. Original production scene remains.
	if is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.queue_free()
		await get_tree().process_frame
	game.player.position=Vector3(5.1,.003,15.5)
	for i in 2:await get_tree().physics_frame
	for actor in active_actors:
		var target:Vector3=game.player.position
		var clear:bool=game.ray(actor.position+Vector3.UP,target+Vector3.UP,[actor.get_rid()]).get("collider")==game.player
		check(clear,"private existing clear yard "+str(actor.get_meta("enemy")))
	if failed:stop_with_hold();return
	game.notify("Private encounter · 3 creatures")
	print("PRIVATE_CREATURE_MOBILE_READY actors=3 checks=",passed," corpse_art=HOLD physical_device=false")
	if smoke:
		check(is_instance_valid(game.get_node_or_null("TouchControls")),"existing Android touch controls present")
		for actor in active_actors:
			var ap:=Rig.motion_player(actor)
			ap.advance(0.0)
			var t0:=ap.current_animation_position
			ap.advance(.09)
			check(ap.current_animation_position>t0,"actual imported motion advances "+str(actor.get_meta("enemy")))
		print("PRIVATE_CREATURE_MOBILE_SMOKE passed=",passed," failed=",1 if failed else 0)
		get_tree().quit(1 if failed else 0)
		return
	set_physics_process(true)

func _physics_process(_delta:float)->void:
	if not is_instance_valid(game) or game.modal or game.hp<=0 or game.car.driving:return
	var count:=0
	for actor in active_actors:
		if not is_instance_valid(actor) or not game.targets.has(actor):continue
		count+=1
		var brain=actor.get_node("Brain")
		if not brain.act():
			var delta:Vector3=game.player.position-actor.position
			var heading:Vector3=(delta*Vector3(1,0,1)).normalized()
			if heading.length_squared()>.001:actor.look_at(actor.global_position+heading)
			var speed:=3.8 if brain.spec.archetype!="bot" else float(brain.spec.speed)
			actor.velocity=heading*speed
			actor.velocity.y=-3
			actor.move_and_slide()
	if count!=remaining:
		remaining=count
		print("PRIVATE_CREATURE_REMAINING ",count)
	if count==0:
		set_physics_process(false)
		game.notify("Private encounter clear")

