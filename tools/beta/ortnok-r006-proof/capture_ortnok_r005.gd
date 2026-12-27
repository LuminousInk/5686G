extends SceneTree
# Disposable actual Mobile renderer QA: live actor/brain/health + touch routes.
# Never set HP, hit, XP, weapon damage, or force animation clips.
const FPS := 12
const FRAMES := 144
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
var headless_proof := DisplayServer.get_name()=="headless" and OS.get_environment("ORTNOK_HEADLESS_INPUT_PROOF")=="1"
var adapted_source: Node3D
var proof: Dictionary
var sampled_death_root_peak := 0.0
var sampled_death_root_error := 0.0
var sampled_death_root_count := 0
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
var clearance := {}
var shot_hp_after: Array[int] = []
var first_stagger := -1
var stagger_frames := 0
var nonfatal_state: String = ""
var hit_clip_missing := false
var death_actor_pos := Vector3.INF
const EXACT_PATH := "res://assets/characters/ufoai_ortnok_death2_floor_candidate.tscn"
const REQUIRED_CLIPS := ["stand0","walk0","shoot_melee","death2","dead2"]
const Rig = preload("res://actors/humanoid.gd")

func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	push_error("MUTANT_CAPTURE_HOLD "+reason)
	quit(1)

func wait_frames(n: int) -> void:
	for i in range(n):
		await process_frame
		if not headless_proof: await RenderingServer.frame_post_draw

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

# Measured clear aisle; Ortnok source collapse extents within this broad lateral envelope.
# Original source lower vertices may intersect ground. No ground contact claim.
# This is a conservative support/ray lattice, NOT exact swept mesh no-contact proof.
func clear_lane(start: Vector3, direction: Vector3) -> Dictionary:
	var excluded := [player.get_rid()]
	var foot: Dictionary = game.ray(start+Vector3.UP*3,start-Vector3.UP*3,excluded)
	if foot.is_empty() or foot.normal.y<.92: return {}
	var floor_y: float = foot.position.y
	var side := direction.cross(Vector3.UP).normalized()
	var rows := [2.0,3.5,5.0,6.5,8.0]
	var cols := [-2.3,0.0,2.3]
	var ground_samples := 0
	var clear_rays := 0
	for along in rows:
		for cross in cols:
			var at: Vector3 = start+direction*float(along)+side*float(cross)
			var support: Dictionary = game.ray(at+Vector3.UP*3,at-Vector3.UP*3,excluded)
			if support.is_empty() or support.normal.y<.92 or absf(float(support.position.y)-floor_y)>.09: return {}
			ground_samples += 1
	for along in rows:
		for elevation in [.35,1.05,2.1]:
			var left: Vector3 = start+direction*float(along)-side*2.3
			var right: Vector3 = start+direction*float(along)+side*2.3
			left.y=floor_y+float(elevation)
			right.y=left.y
			if not game.ray(left,right,excluded).is_empty(): return {}
			clear_rays += 1
	for cross in cols:
		for elevation in [.35,1.05,2.1]:
			var near: Vector3 = start+direction*2.0+side*float(cross)
			var far: Vector3 = start+direction*8.0+side*float(cross)
			near.y=floor_y+float(elevation)
			far.y=near.y
			if not game.ray(near,far,excluded).is_empty(): return {}
			clear_rays += 1
	return {"direction":str(direction),"floor_y":floor_y,"ground_samples":ground_samples,"clear_rays":clear_rays,"depth_m":[2,8],"half_width_m":2.3}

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
		if state=="dead" and clip=="death2" and p>.15 and is_instance_valid(adapted_source):
			var k=clampi(floori(p*18),0,29)
			var frac=clampf((p-float(proof.source_keys[k].time_s))/(float(proof.source_keys[k+1].time_s)-float(proof.source_keys[k].time_s)),0,1)
			var expected=lerpf(float(proof.source_keys[k].offset_y_m),float(proof.source_keys[k+1].offset_y_m),frac)
			sampled_death_root_peak=maxf(sampled_death_root_peak,adapted_source.position.y)
			sampled_death_root_error=maxf(sampled_death_root_error,absf(adapted_source.position.y-expected))
			sampled_death_root_count+=1
	if state=="stagger":
		if first_stagger<0: first_stagger=frames
		stagger_frames+=1
	if not game.targets.has(enemy) and dead_frame<0:
		dead_frame=frames
		death_actor_pos=enemy.global_position

func capture_frame() -> bool:
	await process_frame
	if not headless_proof: await RenderingServer.frame_post_draw
	sample()
	if headless_proof:
		frames+=1
		return true
	var image := root.get_texture().get_image()
	if image.is_empty() or image.get_size()!=Vector2i(960,540): return false
	if image.save_png(out.path_join("%04d.png" % frames))!=OK: return false
	frames += 1
	return true

func run() -> void:
	if not headless_proof and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="mobile"):
		fail("actual Mobile graphical renderer required")
		return
	if out.is_empty() or path!=EXACT_PATH or not ResourceLoader.exists(path) or enemy_id!="ghoul_hardened":
		fail("explicit authorized staged asset and enemy id required")
		return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		fail("output directory")
		return
	AudioServer.set_bus_mute(0,true)
	zone=(load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene=zone
	game=zone.get_node("Game")
	player=zone.get_node("Player")
	touch=game.get_node("TouchControls")
	await wait_frames(8)
	if not touch.enabled or not game.enemies.has(enemy_id):
		fail("touch controls or enemy record absent")
		return
	# Exact yard QA pose; disposable setup only, not an uninterrupted spawn route.
	player.position=Vector3(10,.003,0)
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
	for direction in [Vector3.FORWARD]:
		var candidate: Vector3 = start+direction*7.0
		var floor_hit: Dictionary = game.ray(candidate+Vector3.UP*3,candidate-Vector3.UP*3,[player.get_rid()])
		if floor_hit.is_empty() or floor_hit.normal.y<.92: continue
		candidate.y=floor_hit.position.y+.02
		var sight: Dictionary=game.ray(start+Vector3.UP,candidate+Vector3.UP,[player.get_rid()])
		if not sight.is_empty(): continue
		var lane := clear_lane(start,direction)
		if lane.is_empty(): continue
		clearance=lane
		spot=candidate
		break
	if not spot.is_finite():
		fail("no clear actual aisle for source death visual travel; do not fake capture")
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
	if players.size()!=1 or skeletons.size()!=0 or meshes.size()!=2 or not enemy.get_meta("ortnok_motion",false) or not enemy.get_meta("ortnok_floor_motion",false):
		fail("actual imported source morph mesh absent, fallback prohibited")
		return
	anim=players[0] as AnimationPlayer
	if anim==null or anim.get_animation_list().size()!=5:
		fail("actual source clip evidence absent")
		return
	var triangle_count := 0
	var morph_counts := {}
	for mi in meshes:
		var m = mi.mesh as ArrayMesh
		if m==null or m.get_surface_count()!=1 or m.get_blend_shape_count()!=53:
			fail("source morph mesh inventory changed"); return
		var ar=m.surface_get_arrays(0)
		triangle_count+=int(ar[Mesh.ARRAY_INDEX].size()/3)
		morph_counts[String(mi.name)]=m.get_blend_shape_count()
	if triangle_count!=1222 or morph_counts.get("body",0)!=53 or morph_counts.get("head",0)!=53:
		fail("exact source mesh topology changed"); return
	var source: Node3D = visual.get_node_or_null("LicensedOrtnokFloorCandidate/SourceModel")
	if source==null or source.scale!=Vector3.ONE or source.position!=Vector3.ZERO or absf((visual as Node3D).rotation.y-PI)>.001:
		fail("exact visual-only transform not present")
		return
	var actual_glb_hash:=FileAccess.get_sha256("res://assets/characters/ortnok/Ortnok-Medium-Source-CombatSamples-Death2.glb")
	# Source exporter requires all 27 array pins; hosted actual output SHA from that derivative receipt.
	var expected_glb_hash := OS.get_environment("BETA_ORTNOK_EXPECTED_GLBSHA")
	if expected_glb_hash.is_empty(): expected_glb_hash = "c0f52965a2de5918aff2acccea8edabf3a099864c63a899f72d073d396e772bc"
	if expected_glb_hash.length()!=64 or not expected_glb_hash.is_valid_hex_number(false) or actual_glb_hash!=expected_glb_hash:
		fail("actual original converted GLB pin mismatch")
		return
	adapted_source=source
	proof=JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/ortnok/floor-offset-proof-death2.json"))
	if anim.get_animation("death2").get_track_count()!=107 or anim.get_animation("shoot_melee").get_track_count()!=106:
		fail("exact visual floor-only track missing or action altered")
		return
	hit_clip_missing=Rig.motion_clip(enemy,anim,"hit").is_empty()
	if not hit_clip_missing:
		fail("source has no authored hit clip; invented substitute prohibited")
		return
	for required in REQUIRED_CLIPS:
		if not anim.has_animation(required):
			fail("missing exact authored clip "+required)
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
	print("MUTANT_CAPTURE_START ",JSON.stringify({"enemy_id":enemy_id,"mesh_path":path,"morph_targets":morph_counts,"triangles":triangle_count,"clips":anim.get_animation_list(),"start_hp":hp_before,"enemy_hp":enemy_hp_before,"start":str(start),"spawn":str(spot),"renderer":RenderingServer.get_current_rendering_method()}))
	physics_frame.connect(fixture_tick)
	# One second of genuine idle then live pursuit/attack, without forced clips.
	for i in range(FRAMES):
		if i==12: fixture_driven=true
		if is_instance_valid(enemy) and game.targets.has(enemy):
			aim_at_live_actor()
			# Allow first real enemy attack to show HP loss before returning fire.
			if i>=36 and first_hurt>=0 and not aim_down:
				aim_down=point_action("aim",true,32)
			# Existing nonfatal stagger state has no authored source hit clip.
			var reacted: bool = shots==0 or (first_stagger>=0 and stagger_frames>=1 and frames>=first_stagger+14)
			if i>=42 and first_hurt>=0 and reacted and game.delay==0 and game.rounds>0:
				var before: int = game.rounds
				var e_before: int = int(enemy.get_meta("hp"))
				if tap("fire") and game.rounds==before-1:
					shots += 1
					shot_frames.append(frames)
					last_shot_frame=frames
					var after_hp:=int(enemy.get_meta("hp",0))
					shot_hp_after.append(after_hp)
					if shots==1:
						nonfatal_state=String(enemy.get_meta("state",""))
					shot_damage += maxi(0,e_before-after_hp)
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
	var saw_idle := false
	var saw_run := false
	var saw_attack := false
	var saw_death := false
	for key in observed:
		var lower: String = key.to_lower()
		var row: Dictionary = observed[key]
		if not bool(row.moving) or not bool(row.ever_playing) or int(row.samples)<2: continue
		if lower=="patrol|stand0": saw_idle=true
		if lower=="rush|walk0": saw_run=true
		if lower=="attack|shoot_melee": saw_attack=true
		if lower=="dead|death2": saw_death=true
	# Key capture gates independent of visual/art judgement; never claim
	# source death animation if the owner's current runtime only tips mesh.
	var nonfatal_first: bool = shot_hp_after.size()==2 and shot_hp_after[0]>0 and shot_hp_after[0]<55 and shot_hp_after[1]==0
	var saw_stagger: bool = first_stagger>=first_hit and stagger_frames>=1 and nonfatal_state=="stagger"
	var receipt_order: bool = shot_frames.size()==2 and first_hurt>=0 and first_hit>first_hurt and first_stagger>=first_hit and first_stagger<shot_frames[1] and dead_frame>=shot_frames[1]
	var attack_before_player: bool = observed.has("attack|shoot_melee") and int(observed["attack|shoot_melee"].first_frame)<first_hit
	var actual_death_cleanup: bool = not is_instance_valid(enemy)
	var passed := frames==FRAMES and not clearance.is_empty() and receipt_order and nonfatal_first and shot_damage==55 and enemy_travel>1.0 and saw_idle and saw_run and saw_attack and attack_before_player and saw_stagger and hit_clip_missing and saw_death and actual_death_cleanup and sampled_death_root_count>=3 and sampled_death_root_peak>.1 and sampled_death_root_error<.00001
	var receipt := {"status":("PASS_HEADLESS_INPUT_EVENT_PROOF" if headless_proof else "PASS") if passed else "HOLD","frames":frames,"fps":FPS,"resolution":[960,540],"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"enemy_id":enemy_id,"mesh_path":path,"start_hp":hp_before,"end_hp":game.hp,"enemy_start_hp":enemy_hp_before,"first_p_damage_frame":first_hurt,"first_hit_frame":first_hit,"shots":shots,"actual_enemy_hp_removed":shot_damage,"death_frame":dead_frame,"brain_ticks":ticks,"pursuit_travel_m":enemy_travel,"shot_frames":shot_frames,"actual_hit_pulse_frames":hit_frames,"native_clip_durations_tracks_loop":clip_durations,"observed_brain_state_clip_pairs":observed,"morph_targets_per_mesh":morph_counts,"triangles":triangle_count,"run_alias_walk0_observed":saw_run,"attack_body_clip_observed":saw_attack,"death_clip_observed":saw_death,"idle_clip_observed":saw_idle,"nonfatal_stagger_state_observed":saw_stagger,"source_hit_clip_missing":hit_clip_missing,"nonfatal_state":nonfatal_state,"first_stagger_frame":first_stagger,"stagger_frames":stagger_frames,"actual_hp_after_each_player_touch":shot_hp_after,"death_actor_position":str(death_actor_pos),"corpse_cleanup_observed":actual_death_cleanup,"setup_player_origin":str(start),"setup_enemy_origin":str(spot),"open_aisle_lattice":clearance,"source_glb_sha256":actual_glb_hash,"expected_converted_glb_sha256":expected_glb_hash,"source_commit":"763173ed036ebbee32c2a7bf6aefa19748df89ff","source_death_visual_art":"Adapted original death2 source root visual only; native fixed-plane proof separate; actual world contact still unverified; no graphic impact claim","headless_input_proof":headless_proof,"actual_rendered_frames":0 if headless_proof else frames,"actual_death_root_peak_m":sampled_death_root_peak,"actual_death_root_error_m":sampled_death_root_error,"actual_death_root_samples":sampled_death_root_count,"setup":"Disposable yard fixture: actual native spawn, existing virtual Brain and corridor pursuit pattern called once per physics tick while corridor inactive; existing touch gameplay input; no HP/XP/damage or animation force; scripted centering only. No authored hit animation; actual nonfatal stagger game state only. Not Android device capture. No contact/quality or whole-level acceptance claimed."}
	var f := FileAccess.open(out.path_join("mutant_capture_receipt.json"),FileAccess.WRITE)
	if f==null:
		fail("receipt write")
		return
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	print("MUTANT_CAPTURE_RECEIPT ",JSON.stringify(receipt))
	quit(0 if passed else 2)

