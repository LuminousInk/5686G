extends SceneTree
const Rig = preload("res://actors/humanoid.gd")
var passed:=0
var failed:=0
func _initialize() -> void: run.call_deferred()
func check(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok: passed+=1
	else: failed+=1
func wait_ticks(n:int) -> void:
	for i in n: await physics_frame
func run() -> void:
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await wait_ticks(15)
	var game=scene.get_node("Game")
	var p: FPSController=game.player
	game.targets.erase(game.dummy)
	game.dummy.queue_free()
	await process_frame
	check(game.enemies.has("mutant_grunt"),"new separate mutant ID present")
	var actor: CharacterBody3D=game.spawn_enemy("mutant_grunt",Vector3(4,.003,12))
	var anim:=Rig.motion_player(actor)
	check(is_instance_valid(anim),"actual source-bound mutant AnimationPlayer")
	if not is_instance_valid(anim): quit(1); return
	print("MUTANT_RANGED_CLIPS ",anim.get_animation_list())
	check(Rig.motion_clip(actor,anim,"shoot")!=StringName(),"actual authored derived Shoot clip exists")
	var skels:=actor.find_children("*","Skeleton3D",true,false)
	check(skels.size()==1 and (skels[0] as Skeleton3D).get_bone_count()==50,"actual target source skinned skeleton")
	p.position=Vector3(4,.003,15)
	await wait_ticks(3)
	var brain=actor.get_node("Brain")
	var hp:int=game.hp
	var ray:Dictionary=game.ray(actor.position+Vector3.UP,p.position+Vector3.UP,[actor.get_rid()])
	check(ray.get("collider")==p and actor.position.distance_to(p.position)>2.45,"actual ranged line of sight")
	check(brain.act() and game.hp==hp-12 and brain.cooldown==64 and actor.get_meta("state")=="attack","actual virtual damage at existing ranged cadence")
	check(String(anim.current_animation).to_lower().ends_with("shoot") and anim.is_playing(),"authored derived Shoot begins at damage event")
	var initial:=anim.current_animation_position
	check(brain.act() and game.hp==hp-12 and brain.cooldown==63,"no duplicate ranged damage")
	await wait_ticks(12)
	check(anim.current_animation_position>initial+.05 and String(anim.current_animation).to_lower().ends_with("shoot"),"actual Shoot motion advances; no weapon prop transfer")
	check(game.hp>0,"player survives witness")
	print("RANGED_MUTANT_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)
