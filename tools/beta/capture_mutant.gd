extends SceneTree
# Disposable actual Mobile renderer QA: live actor/brain/health + touch routes.
# Never set HP, hit, XP, weapon damage, or force animation clips.
const FPS := 12
const FRAMES := 80
var out := OS.get_environment("BETA_MUTANT_CAPTURE")
var path := OS.get_environment("BETA_MUTANT_ASSET")
var enemy_id := OS.get_environment("BETA_MUTANT_ENEMY_ID")
var zone: Node
var game
var player: FPSController
var touch
var enemy: CharacterBody3D
var anim: AnimationPlayer
var frames := 0
var hp_before := 0
var enemy_hp_before := 0
var first_hurt := -1
var first_hit := -1
var dead_frame := -1
var shots := 0
var shot_damage := 0
var observed := {}
var ticks := 0
var fixture_driven := false
var enemy_travel := 0.0
var previous_enemy_pos := Vector3.INF
var clip_durations := {}
var last_shot_frame := -1
var hit_frames: Array[int] = []
var shot_frames: Array[int] = []
var prior_hit_tick := 0
var aim_down := false

func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	push_error("MUTANT_CAPTURE_HOLD "+reason)
	quit(1)

func wait_frames(n: int) -> void:
	for i in range(n):
		await process_frame
		await RenderingServer.frame_post_draw

func point_action(id: String, down: bool, index: int) -> bool:
	for b in touch.buttons:
		if b.id==id:
			var event := InputEventScreenTouch.new()
			event.index=index
			event.position=b.rect.get_center()
			event.pressed=down
			touch._input(event)
			return true
	return false

func tap(id: String) -> bool:
	return point_action(id,true,31) and point_action(id,false,31)

func aim_at_live_actor() -> void:
	if not is_instance_valid(enemy) or not game.targets.has(enemy): return
	var delta: Vector3 = enemy.global_position+Vector3.UP*1.05-player.camera.global_position
	if delta.length()<0.2: return
	var yaw := atan2(-delta.x,-delta.z)
	var pitch := atan2(delta.y,Vector2(delta.x,delta.z).length())
	# Same look API as touch drag. Deliberately scripted camera centering;
	# this QA recording is not evidence of real player aim skill or autoaim.
	player.look(Vector2(wrapf(player.rotation.y-yaw,-PI,PI),player.camera.rotation.x-pitch))

func fixture_tick() -> void:
	if not fixture_driven or not is_instance_valid(enemy) or not game.targets.has(enemy): return
	if game.corridor.active or paused: return
	ticks += 1
	# The real corridor director only ticks enemies when corridor.active.
	# Roundhouse fixture uses its existing Brain.act() and exact encounter
	# movement pattern, once per physics tick; no custom damage or state forcing.
	var brain = enemy.get_node("Brain")
	if not brain.act():
		var delta: Vector3 = player.position-enemy.position
		var speed: float = 3.8 # Exact corridor ghoul/hardened pursuit branch, not record speed.
		var heading := (delta*Vector3(1,0,1)).normalized()
		if heading.length_squared()>.001: enemy.look_at(enemy.global_position+heading)
		enemy.velocity = heading*speed
		enemy.velocity.y = -3.0
		enemy.move_and_slide()
		if previous_enemy_pos.is_finite(): enemy_travel += enemy.global_position.distance_to(previous_enemy_pos)
		previous_enemy_pos = enemy.global_position

func sample() -> void:
	if game.hp<hp_before and first_hurt<0:
		first_hurt=frames
	if game.hit>prior_hit_tick:
		hit_frames.append(frames)
		if first_hit<0: first_hit=frames
	prior_hit_tick=game.hit
	if not is_instance_valid(enemy): return
	var state: String = str(enemy.get_meta("state",""))
	var clip: String = String(anim.current_animation) if is_instance_valid(anim) else ""
	if not state.is_empty() and not clip.is_empty():
		var key := state+"|"+clip
		var p := anim.current_animation_position
		var row: Dictionary = observed.get(key,{"first_frame":frames,"last_frame":frames,"samples":0,"ever_playing":false,"moving":false,"position":p})
		row.moving = bool(row.moving) or absf(float(row.position)-p)>.001
		row.ever_playing = bool(row.ever_playing) or anim.is_playing()
		row.samples = int(row.samples)+1
		row.last_frame = frames
		row.position = p
		observed[key] = row
	if not game.targets.has(enemy) and dead_frame<0:
		dead_frame=frames

func capture_frame() -> bool:
	await process_frame
	await RenderingServer.frame_post_draw
	sample()
	var image := root.get_texture().get_image()
	if image.is_empty() or image.get_size()!=Vector2i(1280,720): return false
	if image.save_png(out.path_join("%04d.png" % frames))!=OK: return false
	frames += 1
	return true

func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile":
		fail("actual Mobile graphical renderer required")
		return
	if out.is_empty() or path.is_empty() or not ResourceLoader.exists(path) or enemy_id!="ghoul_hardened":
		fail("explicit authorized staged asset and enemy id required")
		return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		fail("output directory")
		return
	AudioServer.set_bus_mute(0,true)
	zone=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene=zone
	zone.garden.apply_quality(false) # Actual player-selectable native render mode.
	game=zone.get_node("Game")
	player=zone.get_node("Player")
	touch=game.get_node("TouchControls")
	await wait_frames(8)
	if not touch.enabled or not game.enemies.has(enemy_id):
		fail("touch controls or enemy record absent")
		return
	# Exact yard QA pose; disposable setup only, not an uninterrupted spawn route.
	player.position=Vector3(4,.003,15)
	player.rotation.y=0.0
	player.camera.rotation.x=0.0
	player.move(Vector2.ZERO)
	if is_instance_valid(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.collision_layer=0
		game.dummy.queue_free()
	await wait_frames(4)
	if game.corridor.active or not player.is_on_floor():
		fail("yard fixture not settled / live corridor active")
		return
	# Choose only a tested unobstructed actual floor and 7m line of sight.
	var start := player.global_position
	var spot := Vector3.INF
	for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK]:
		var candidate: Vector3 = start+direction*7.0
		var floor_hit: Dictionary = game.ray(candidate+Vector3.UP*3,candidate-Vector3.UP*3,[player.get_rid()])
		if floor_hit.is_empty() or floor_hit.normal.y<.92: continue
		candidate.y=floor_hit.position.y+.02
		var sight: Dictionary=game.ray(start+Vector3.UP,candidate+Vector3.UP,[player.get_rid()])
		if not sight.is_empty(): continue
		spot=candidate
		break
	if not spot.is_finite():
		fail("no clear actual floor/line-of-sight fixture")
		return
	enemy=game.spawn_enemy(enemy_id,spot,path)
	await wait_frames(3)
	if not is_instance_valid(enemy) or not game.targets.has(enemy):
		fail("actual spawn missing")
		return
	var visual: Node = enemy.get_node_or_null("VisualRoot")
	if visual==null:
		fail("VisualRoot missing")
		return
	var players := visual.find_children("*","AnimationPlayer",true,false)
	var skeletons := visual.find_children("*","Skeleton3D",true,false)
	var meshes := visual.find_children("*","MeshInstance3D",true,false)
	if players.is_empty() or skeletons.is_empty() or meshes.is_empty():
		fail("actual imported animated mesh absent, fallback prohibited")
		return
	anim=players[0] as AnimationPlayer
	var sk := skeletons[0] as Skeleton3D
	if anim==null or sk.get_bone_count()!=45 or anim.get_animation_list().size()<14:
		fail("actual animation/skeleton evidence absent")
		return
	for clip in anim.get_animation_list():
		var a := anim.get_animation(clip)
		if a==null or a.length<=0.0:
			fail("invalid imported clip duration: "+String(clip))
			return
		clip_durations[String(clip)]={"seconds":a.length,"tracks":a.get_track_count(),"loop":a.loop_mode}
	# Use existing equipment cycling (touch) instead of changing stats.
	# Default Ember is sufficient for lower-HP enemies; existing Zenith is
	# available via four cycles and retains normal magazine/damage/cooldown.
	for i in range(4):
		if not tap("weapon"):
			fail("actual weapon cycle unavailable")
			return
		await wait_frames(1)
	hp_before=game.hp
	enemy_hp_before=int(enemy.get_meta("hp"))
	if enemy_hp_before!=55:
		fail("unexpected hardened ghoul HP")
		return
	previous_enemy_pos=enemy.global_position
	aim_at_live_actor()
	print("MUTANT_CAPTURE_START ",JSON.stringify({"enemy_id":enemy_id,"mesh_path":path,"bones":sk.get_bone_count(),"clips":anim.get_animation_list(),"start_hp":hp_before,"enemy_hp":enemy_hp_before,"start":str(start),"spawn":str(spot),"renderer":RenderingServer.get_current_rendering_method()}))
	physics_frame.connect(fixture_tick)
	# One second of genuine idle then live pursuit/attack, without forced clips.
	for i in range(FRAMES):
		if i==12: fixture_driven=true
		if is_instance_valid(enemy) and game.targets.has(enemy):
			aim_at_live_actor()
			# Allow first real enemy attack to show HP loss before returning fire.
			if i>=36 and first_hurt>=0 and not aim_down:
				aim_down=point_action("aim",true,32)
			if i>=42 and first_hurt>=0 and game.delay==0 and game.rounds>0:
				var before: int = game.rounds
				var e_before: int = int(enemy.get_meta("hp"))
				if tap("fire") and game.rounds==before-1:
					shots += 1
					shot_frames.append(frames)
					last_shot_frame=frames
					shot_damage += maxi(0,e_before-int(enemy.get_meta("hp",0)))
			elif i>=42 and first_hurt>=0 and game.rounds==0:
				tap("reload")
		else:
			if aim_down:
				point_action("aim",false,32)
				aim_down=false
		if not await capture_frame():
			fail("actual image output failed")
			return
		if game.hp<=0:
			fail("player died before complete capture")
			return
	fixture_driven=false
	if aim_down: point_action("aim",false,32)
	var saw_run := false
	var saw_attack := false
	var saw_death := false
	for key in observed:
		var lower: String = key.to_lower()
		var row: Dictionary = observed[key]
		if not bool(row.moving) or not bool(row.ever_playing) or int(row.samples)<2: continue
		if lower.begins_with("rush|") and ("run" in lower or "walk" in lower): saw_run=true
		if lower.begins_with("attack|") and ("punch" in lower or "attack" in lower or "melee" in lower): saw_attack=true
		if lower.begins_with("dead|") and ("death" in lower or "die" in lower): saw_death=true
	# Key capture gates independent of visual/art judgement; never claim
	# source death animation if the owner's current runtime only tips mesh.
	var passed := first_hurt>=0 and first_hit>first_hurt and shots>=1 and shots<=2 and shot_damage>=55 and dead_frame>=first_hit and enemy_travel>1.0 and saw_run and saw_attack and saw_death
	var receipt := {"status":"PASS" if passed else "HOLD","frames":frames,"fps":FPS,"resolution":[1280,720],"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"enemy_id":enemy_id,"mesh_path":path,"start_hp":hp_before,"end_hp":game.hp,"enemy_start_hp":enemy_hp_before,"first_p_damage_frame":first_hurt,"first_hit_frame":first_hit,"shots":shots,"actual_enemy_hp_removed":shot_damage,"death_frame":dead_frame,"brain_ticks":ticks,"pursuit_travel_m":enemy_travel,"shot_frames":shot_frames,"actual_hit_pulse_frames":hit_frames,"native_clip_durations_tracks_loop":clip_durations,"observed_brain_state_clip_pairs":observed,"run_clip_observed":saw_run,"attack_clip_observed":saw_attack,"death_clip_observed":saw_death,"setup":"Disposable yard fixture: actual native spawn, exact brain and corridor pursuit pattern called once per physics tick while corridor inactive; existing touch input for aim/fire/reload; no HP/XP/damage or animation force; scripted centering only. Not Android device capture."}
	var f := FileAccess.open(out.path_join("mutant_capture_receipt.json"),FileAccess.WRITE)
	if f==null:
		fail("receipt write")
		return
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	print("MUTANT_CAPTURE_RECEIPT ",JSON.stringify(receipt))
	quit(0 if passed else 2)

