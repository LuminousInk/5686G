extends SceneTree

const Rig = preload("res://actors/humanoid.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:
		passed += 1
	else:
		failed += 1


func ticks(n: int) -> void:
	for _i in n:
		await physics_frame


func normalized(clip: StringName) -> String:
	return String(clip).get_file().to_lower().replace("-","_").replace(" ","_")


func run() -> void:
	var scene := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await ticks(15)
	var game = scene.get_node("Game")
	var p: FPSController = game.player
	# The original combat fixture already uses x4/z12 and player x4/z15.
	# Remove only the disposable practice target to leave the actual collision lane clear.
	game.targets.erase(game.dummy)
	game.dummy.queue_free()
	await process_frame
	var id := OS.get_environment("LONESTAR_MELEE_MUTANT_ID")
	if id.is_empty():
		id = "ghoul_hardened"
	check(id in ["ghoul","ghoul_hardened"],"existing melee profile only")
	if id not in ["ghoul","ghoul_hardened"]:
		quit(1)
		return
	var path: String = game.enemies[id].mesh_path
	var damage: int = game.enemies[id].game_damage
	check(path=="res://assets/characters/"+id+".tscn" and ResourceLoader.exists(path,"PackedScene"),"licensed fitted Quaternius source model present")
	if not ResourceLoader.exists(path,"PackedScene"):
		quit(1)
		return
	var enemy: CharacterBody3D = game.spawn_enemy(id,Vector3(4,.003,12))
	var brain = enemy.get_node("Brain")
	var animator := Rig.motion_player(enemy)
	check(is_instance_valid(animator),"actual imported AnimationPlayer, not fallback")
	if not is_instance_valid(animator):
		quit(1)
		return
	print("QUATERNIUS_ACTUAL_CLIPS ",animator.get_animation_list())
	var clips := {}
	for clip in animator.get_animation_list():
		clips[normalized(clip)] = clip
	check(clips.has_all(["idle","walk","run","punch","hitreact","death"]),"all required original Quaternius clips present")
	if not clips.has_all(["idle","run","punch","death"]):
		quit(1)
		return
	check(normalized(animator.current_animation)=="idle" and animator.is_playing(),"actual source idle")
	p.position = Vector3(4,.003,15)
	await ticks(2)
	var gap := enemy.position.distance_to(p.position)
	var clear: bool = game.ray(enemy.position+Vector3.UP,p.position+Vector3.UP,[enemy.get_rid()]).get("collider")==p
	var before: int = game.hp
	check(clear and gap>2.45 and gap<10 and not brain.act() and enemy.get_meta("state")=="rush" and game.hp==before,"actual melee rush outside near range")
	check(normalized(animator.current_animation)=="run" and animator.is_playing(),"actual Quaternius Run")
	p.position = Vector3(4,.003,14)
	await ticks(2)
	gap = enemy.position.distance_to(p.position)
	clear = game.ray(enemy.position+Vector3.UP,p.position+Vector3.UP,[enemy.get_rid()]).get("collider")==p
	var initial_position := enemy.position
	check(clear and gap<2.45 and brain.cooldown==0,"actual near player line-of-sight")
	check(brain.act() and enemy.get_meta("state")=="attack" and game.hp==before-damage and brain.cooldown==60,"actual existing melee damage exactly once")
	check(normalized(animator.current_animation)=="punch" and animator.is_playing(),"actual source Punch begins at damage event")
	check(brain.act() and game.hp==before-damage and brain.cooldown==59 and enemy.position==initial_position,"unchanged cooldown prevents duplicate HP loss or body movement")
	check(normalized(animator.current_animation)=="punch" and animator.is_playing(),"ongoing one-shot not restarted by next tick")
	var hp: int = enemy.get_meta("hp")
	game.hurt(enemy,1)
	check(enemy.get_meta("hp")==hp-1 and enemy.get_meta("state")=="stagger","actual existing nonfatal ghoul stagger")
	check(normalized(animator.current_animation)=="hitreact" and animator.is_playing(),"actual source HitReact action")
	var xp: int = game.progress.xp
	game.hurt(enemy,int(enemy.get_meta("hp")))
	check(enemy.get_meta("state")=="dead" and game.progress.xp==xp+20 and not game.targets.has(enemy) and enemy.collision_layer==0,"actual enemy defeat and existing XP")
	if enemy.has_meta("rag"):
		check(not animator.is_playing(),"ragdoll death override without competing source clip")
	else:
		check(normalized(animator.current_animation)=="death" and animator.is_playing(),"actual source Death event")
	await ticks(85)
	check(not is_instance_valid(enemy),"original corpse cleanup timing")
	print("QUATERNIUS_MUTANT_VISUAL_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)

