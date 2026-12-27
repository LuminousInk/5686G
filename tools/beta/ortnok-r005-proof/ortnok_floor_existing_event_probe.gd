extends SceneTree

const Rig = preload("res://actors/humanoid.gd")
const PATH = "res://assets/characters/ufoai_ortnok_death2_floor_candidate.tscn"
const CLIP = &"shoot_melee"
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok: passed+=1
	else: failed+=1

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func run() -> void:
	var scene:= (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await ticks(15)
	var game=scene.get_node("Game")
	var p: FPSController=game.player
	game.targets.erase(game.dummy)
	game.dummy.queue_free()
	await process_frame
	var original: CharacterBody3D=game.spawn_enemy("ghoul_hardened",Vector3(4,.003,12))
	var orig_anim:=Rig.motion_player(original)
	check(is_instance_valid(orig_anim) and not original.has_meta("ortnok_motion") and Rig.motion_clip(original,orig_anim,"attack")==&"Punch","unmodified canonical enemy still uses own Punch")
	game.targets.erase(original)
	original.queue_free()
	await process_frame
	var actor: CharacterBody3D=game.spawn_enemy("ghoul_hardened",Vector3(4,.003,12),PATH)
	var brain=actor.get_node("Brain")
	var collision: CollisionShape3D=actor.get_node("CollisionShape3D") if actor.has_node("CollisionShape3D") else actor.get_child(0)
	check(collision.shape is CapsuleShape3D and collision.position == Vector3.UP and actor.scale == Vector3.ONE,"canonical physical capsule/actor scale untouched")
	var visual: Node3D=actor.get_node("VisualRoot")
	var source: Node3D=visual.get_node("LicensedOrtnokFloorCandidate/SourceModel")
	check(absf(visual.rotation.y-PI)<.001 and source.scale==Vector3.ONE and is_zero_approx(source.position.y),"source visual unchanged; existing +Z yaw")
	var anim:=Rig.motion_player(actor)
	check(is_instance_valid(anim) and actor.get_meta("ortnok_motion",false) and actor.get_meta("ortnok_floor_motion",false),"exact optional model wrapper mounted and opt-in observed")
	if not is_instance_valid(anim): quit(1);return
	check(anim.has_animation(CLIP) and anim.has_animation("death2") and anim.get_animation(CLIP).loop_mode==Animation.LOOP_NONE and Rig.motion_clip(actor,anim,"hit").is_empty(),"actual original source body action and death, no hit clip")
	check(Rig.motion_clip(actor,anim,"attack")==CLIP and anim.current_animation==&"stand0","opt-in attack selection, actual entry idle")
	p.position=Vector3(4,.003,15)
	await ticks(2)
	var before: int=game.hp
	var clear: bool=game.ray(actor.position+Vector3.UP,p.position+Vector3.UP,[actor.get_rid()]).get("collider")==p
	check(clear and actor.position.distance_to(p.position)>2.45 and not brain.act() and actor.get_meta("state")=="rush" and game.hp==before and anim.current_animation==&"walk0","actual existing virtual rush uses original walk visual, no damage")
	p.position=Vector3(4,.003,14)
	await ticks(2)
	clear=game.ray(actor.position+Vector3.UP,p.position+Vector3.UP,[actor.get_rid()]).get("collider")==p
	var at:=actor.position
	check(clear and actor.position.distance_to(p.position)<2.45 and brain.cooldown==0,"actual near-range clear line of sight")
	check(brain.act() and game.hp==before-9 and brain.cooldown==60 and actor.get_meta("state")=="attack","actual first existing virtual damage event, unchanged interval")
	check(anim.current_animation==CLIP and anim.is_playing() and absf(anim.current_animation_position)<.001,"authored optional clip starts at existing virtual damage event, not graphic impact claim")
	var rate:=anim.get_playing_speed()
	check(absf(rate-maxf(1.0,anim.get_animation(CLIP).length/(58.0/60.0)))<.001,"visual-only playback rate fits original game interval")
	anim.advance(.12)
	var event_pos:=anim.current_animation_position
	check(event_pos>.1 and brain.act() and game.hp==before-9 and brain.cooldown==59 and anim.current_animation==CLIP and absf(anim.current_animation_position-event_pos)<.001,"next actual tick does not replay clip or damage")
	anim.advance(2.0)
	check(brain.act() and brain.cooldown==58 and game.hp==before-9 and anim.current_animation==&"stand0","completed authored one-shot resumes original aim idle")
	for _i in range(57):
		brain.act()
	check(brain.cooldown==1 and game.hp==before-9 and actor.position==at,"all remaining cooldown ticks preserve HP and actor location")
	check(brain.act() and brain.cooldown==60 and game.hp==before-18 and anim.current_animation==CLIP and absf(anim.current_animation_position)<.001,"second actual authorized game event replays optional clip exactly once")
	game.hurt(actor,1)
	check(actor.get_meta("state")=="stagger" and anim.current_animation==CLIP and Rig.motion_clip(actor,anim,"hit").is_empty() and int(actor.get_meta("hp"))==54,"actual nonfatal game state; missing hit visual intentionally unchanged")
	var xp: int=game.progress.xp
	game.hurt(actor,int(actor.get_meta("hp")))
	check(actor.get_meta("state")=="dead" and anim.current_animation==&"death2" and game.progress.xp==xp+20 and not game.targets.has(actor),"actual original source death2 and exactly one XP grant; visual-only floor adaptation")
	var dead_at:=actor.position
	anim.advance(.55)
	var proof=JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/ortnok/floor-offset-proof-death2.json"))
	var now=anim.current_animation_position
	var k=clampi(floori(now*18),0,29)
	var frac=clampf((now-float(proof.source_keys[k].time_s))/(float(proof.source_keys[k+1].time_s)-float(proof.source_keys[k].time_s)),0,1)
	var expected=lerpf(float(proof.source_keys[k].offset_y_m),float(proof.source_keys[k+1].offset_y_m),frac)
	check(expected>.1 and absf(source.position.y-expected)<.000004 and actor.position==dead_at and absf(anim.get_playing_speed()-(30.0/18.0)/1.25)<.001,"actual existing compressed death2 event moves only source visual root")
	await ticks(85)
	check(not is_instance_valid(actor),"unchanged corpse cleanup")
	scene.queue_free()
	await process_frame
	await process_frame
	print("ORTNOK_R005_EXISTING_EVENT_RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)
