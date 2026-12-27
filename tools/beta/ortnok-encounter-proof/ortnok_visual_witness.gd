extends SceneTree
const Rig = preload("res://actors/humanoid.gd")
const PATH = "res://assets/characters/ufoai_ortnok_candidate.tscn"
const BIG = "res://assets/characters/piacenti_big_guy_candidate.tscn"
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok: passed += 1
	else: failed += 1

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func finish() -> void:
	print("ORTNOK_R4_VISUAL_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)

func run() -> void:
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await ticks(15)
	var game = scene.get_node("Game")
	var base: CharacterBody3D = game.spawn_enemy("ghoul_hardened",Vector3(4,.003,12))
	var shape: CollisionShape3D = base.get_child(0)
	var cap: CapsuleShape3D = shape.shape
	var canonical := Rig.motion_player(base)
	check(is_instance_valid(canonical) and not base.has_meta("ortnok_motion") and Rig.motion_clip(base,canonical,"attack")==&"Punch","canonical optional untouched")
	var actor: CharacterBody3D = game.spawn_enemy("ghoul_hardened",Vector3(7,.003,12),PATH)
	var shape2: CollisionShape3D = actor.get_child(0)
	var cap2: CapsuleShape3D = shape2.shape
	check(shape2.position==shape.position and cap2.radius==cap.radius and cap2.height==cap.height and actor.scale==base.scale and actor.collision_layer==base.collision_layer and actor.collision_mask==base.collision_mask,"exact ordinary physical shape and actor scale")
	var animator := Rig.motion_player(actor)
	var absent := OS.get_environment("ORTNOK_EXPECT_FALLBACK")=="1"
	if absent:
		check(not actor.has_meta("ortnok_motion") and is_instance_valid(animator) and Rig.motion_clip(actor,animator,"attack")==&"Punch","missing/malformed optional wrapper falls back")
	else:
		check(actor.has_meta("ortnok_motion") and is_instance_valid(animator),"exact optional source mounted")
		if not actor.has_meta("ortnok_motion") or not is_instance_valid(animator):
			finish()
			return
		var visual: Node3D = actor.get_node("VisualRoot")
		check(absf(visual.rotation.y-PI)<.001 and visual.scale==Vector3.ONE and visual.find_children("*","Skeleton3D",true,false).is_empty() and not actor.has_meta("rag"),"source morph-only and unchanged orientation")
		check(Rig.motion_clip(actor,animator,"idle")==&"stand0" and Rig.motion_clip(actor,animator,"walk")==&"walk0" and Rig.motion_clip(actor,animator,"run")==&"walk0" and Rig.motion_clip(actor,animator,"attack")==&"shoot_melee" and Rig.motion_clip(actor,animator,"death")==&"death1" and Rig.motion_clip(actor,animator,"dead")==&"dead1" and Rig.motion_clip(actor,animator,"hit").is_empty(),"exact authored names, missing hit explicit")
		check(animator.current_animation==&"stand0" and animator.get_animation(&"stand0").loop_mode==Animation.LOOP_LINEAR,"source idle active/loop")
		check(Rig.animate(actor,"walk") and animator.current_animation==&"walk0" and animator.get_animation(&"walk0").loop_mode==Animation.LOOP_LINEAR,"source walk active/loop")
		check(not Rig.animate(actor,"hit",true) and animator.current_animation==&"walk0","no synthetic hit")
		check(Rig.animate(actor,"attack",true) and animator.current_animation==&"shoot_melee" and animator.get_animation(&"shoot_melee").loop_mode==Animation.LOOP_NONE and is_equal_approx(animator.get_playing_speed(),1.0),"isolated original body movement one-shot")
		animator.advance(.2)
		check(animator.current_animation_position>.19,"actual midpoint visual clip advancement")
		animator.advance(.3)
		Rig.resume(actor,"idle")
		check(animator.current_animation==&"stand0","visual idle resumes after one-shot")
		# No changes to damage, XP, AI, or collision. Only witness existing visual request.
		game.hurt(actor,int(actor.get_meta("hp")))
		check(actor.get_meta("state")== "dead" and animator.current_animation==&"death1" and absf(animator.get_playing_speed()-(30.0/18.0)/1.25)<.001 and not actor.has_meta("rag"),"original death display fits existing visual-only window")
		await ticks(90)
		check(not is_instance_valid(actor),"original cleanup preserved")
	var big: CharacterBody3D = game.spawn_enemy("ghoul_hardened",Vector3(10,.003,12),BIG)
	var big_anim := Rig.motion_player(big)
	check(big.get_meta("big_guy_motion",false) and not big.has_meta("ortnok_motion") and is_instance_valid(big_anim) and Rig.motion_clip(big,big_anim,"attack")==&"right arm hit","existing Big Guy mapping unchanged")
	scene.queue_free()
	await process_frame
	await process_frame
	finish()
