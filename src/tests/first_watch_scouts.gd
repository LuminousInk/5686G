extends "res://tests/opening_playthrough.gd"

# Leave the barricade unbuilt to reach the day-four raid from New Game.
# Only the mouse and keyboard steer the player. Read state to choose inputs.
# Run in an empty XDG_DATA_HOME with LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1
# godot --headless --fixed-fps 60 --path src -s res://tests/first_watch_scouts.gd
var first_watch
var checks := 0
var hits := 0


func expect(ok: bool, what: String) -> bool:
	print("FIRST_WATCH_SCOUTS_", "PASS " if ok else "FAIL ", what)
	if ok:
		checks += 1
	else:
		if is_instance_valid(first_watch):
			print("First Watch stopped at ",first_watch.opening.phase," on day ",game.convoy.day,
				" near ",game.player.global_position," facing ",first_watch.field.target())
		quit(2)
	return ok


func face(point: Vector3) -> void:
	var player: FPSController = game.player
	var offset := point-player.camera.global_position
	var yaw := atan2(-offset.x,-offset.z)
	var pitch := atan2(offset.y,Vector2(offset.x,offset.z).length())
	var ev := InputEventMouseMotion.new()
	var sensitivity: float = 0.002*game.front.feel
	ev.relative = Vector2(angle_difference(yaw,player.rotation.y),player.camera.rotation.x-pitch)/sensitivity
	ev.screen_relative = ev.relative
	root.push_input(ev)


func approach(id: String) -> bool:
	var path: PackedVector2Array = first_watch.trail.route(id)
	var goal: Vector3 = first_watch.camp.aim_at(id)
	if path.size()<2:
		return false
	for i in range(1,path.size()):
		var point := Vector3(path[i].x,goal.y,path[i].y)
		var closing := i==path.size()-1
		face(point)
		await physics_frame
		if first_watch.field.target()==id:
			return true
		hold(KEY_W,true)
		for tick in 180:
			var gap: Vector3 = (point-game.player.global_position)*Vector3(1,0,1)
			if gap.length() < (2.25 if closing else .30):
				break
			face(point)
			await physics_frame
		hold(KEY_W,false)
		for j in 10: await physics_frame
		face(goal)
		await physics_frame
		if first_watch.field.target()==id:
			return true
	return false


func play() -> void:
	var user := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not expect(not user.is_empty() and ProjectSettings.globalize_path("user://").begins_with(user+"/")
		and not FileAccess.file_exists(ConvoyState.SLOT),"isolated empty user slot"): return
	var version := Engine.get_version_info()
	if not expect(version.major==4 and version.minor==6 and version.patch==3
		and ProjectSettings.get_setting("physics/3d/physics_engine")=="Jolt Physics","Godot 4.6.3 and Jolt"): return
	var scene: String = ProjectSettings.get_setting("application/run/main_scene")
	if not expect(scene=="res://beta/start.tscn" and change_scene_to_file(scene)==OK,"configured player scene"): return
	await scene_changed
	beta = current_scene
	for i in 3: await process_frame
	if not expect(is_instance_valid(beta.startup) and beta.startup.title.visible
		and beta.startup.title.cursor=="new","First Watch title selects New game"): return
	await press(KEY_ENTER)
	for i in 18000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not expect(is_instance_valid(game) and is_instance_valid(game.watch) and is_instance_valid(game.front),
		"New game launches hosted session"): return
	first_watch = game.watch
	if not await registration() or not await advance_to_raid():
		return
	await scouts()


func registration() -> bool:
	if not expect(first_watch.opening.phase=="treatment" and paused and not game.convoy.active(),"medical opening, no manifest"): return false
	await press(KEY_ENTER)
	await press(KEY_ENTER)
	for i in 500:
		if not first_watch.opening.phase: break
		await process_frame
	if not expect(not paused and not first_watch.opening.phase,"Skip treatment and Get up return control"): return false
	for i in 15: await physics_frame
	var cot: Vector3 = game.player.global_position
	if not expect(await approach("ticket") and game.player.global_position.distance_to(cot)>1.5,"walk to Mara and focus"): return false
	await press(KEY_E)
	if not expect(first_watch.opening.phase=="report","ordinary interaction starts report"): return false
	var answered := false
	for i in 30:
		if first_watch.opening.phase=="boot": break
		if first_watch.sub.answers.has("survivors"):
			answered = true
			await press(KEY_1+first_watch.sub.answers.keys().find("survivors"))
		else:
			await press(KEY_ENTER)
	if not expect(answered and first_watch.opening.phase=="boot","answer Mara and power on device"): return false
	for i in 450:
		if first_watch.sub.cue=="Register": break
		await process_frame
	await press(KEY_ENTER)
	for i in 10:
		if first_watch.opening.phase=="debrief":
			break
		if not expect(first_watch.creator.visible and first_watch.creator.page==i,"registration page "+str(i+1)): return false
		await press(KEY_ENTER)
	if not expect(game.convoy.active() and first_watch.opening.phase=="debrief" and FileAccess.file_exists(ConvoyState.SLOT),
		"sign default manifest and autosave"): return false
	for i in 12:
		if not first_watch.opening.phase: break
		await press(KEY_ENTER)
	return expect(not paused and game.story.has("heard_brief") and game.convoy.day==1,"first watch briefing complete")


func advance_to_raid() -> bool:
	if not expect(await approach("ticket"),"focus Mara again"): return false
	await press(KEY_E)
	for i in 10:
		if first_watch.sub.answers.has("plan"): break
		await press(KEY_ENTER)
	if not expect(first_watch.sub.answers.has("plan") and first_watch.chat.person=="ticket","Mara offers route"): return false
	await press(KEY_1+first_watch.sub.answers.keys().find("plan"))
	await press(KEY_ENTER)
	if not expect(game.convoy.route=="ticket" and not paused,"select Mara's route and return to game"): return false
	for day in range(1,4):
		if not expect(await approach("fire"), "focus campfire day "+str(day)): return false
		await press(KEY_E)
		if not expect(first_watch.note.visible and first_watch.note.actions.has("sleep"),"campfire offers review"): return false
		await press(KEY_1+first_watch.note.actions.keys().find("sleep"))
		if not expect(first_watch.note.actions.has("dawn") and not first_watch.note.warning,"ration forecast permits dawn"): return false
		await press(KEY_1+first_watch.note.actions.keys().find("dawn"))
		if not expect(game.convoy.day==day+1 and not paused,"stand watch to day "+str(day+1)): return false
		for i in 10: await physics_frame
	var wave = game.yard.defense
	for i in 240:
		if wave.active: break
		await physics_frame
	return expect(wave.active and wave.label=="Ironhide scouts" and game.story.has("watch_scouts")
		and "defense" not in game.convoy.fixed,"day 4 triggers Ironhide scouts without a barricade")


# Defend against the skitters while waiting for a real Ironhide projectile.
func scouts() -> void:
	var wave = game.yard.defense
	var food: int = game.bag.count("food")
	var water: int = game.bag.count("water")
	var active := {}
	var raised := false
	var in_view := 0
	var fired := false
	var lanes := {}
	for i in 4800:
		for body in wave.attackers:
			if not is_instance_valid(body) or not game.targets.has(body) or not body.visible: continue
			var brain = body.get_node("Brain")
			var kind: String = body.get_meta("enemy")
			active[body.get_instance_id()] = kind
			lanes[wave.lanes[body.get_meta("lane")].name] = true
			if kind!="heavy": continue
			if not brain.eyes.sees or brain.eyes.prey!=game.player:
				in_view = 0
				continue
			if brain.ploy.step==brain.ploy.RAISE and is_instance_valid(brain.ploy.glint) and brain.ploy.glint.visible:
				raised = true
				var camera: Camera3D = game.player.camera
				var cue: Vector3 = brain.ploy.glint.global_position
				if camera.is_position_in_frustum(cue) and game.ray(camera.global_position,cue,[game.player.get_rid()]).is_empty():
					in_view += 1
				else:
					in_view = 0
			elif brain.ploy.step!=brain.ploy.BURST:
				in_view = 0
			if brain.ploy.step==brain.ploy.BURST and game.has_node("Slugs"):
				for row in game.get_node("Slugs").rows:
					if row.left>0 and row.owner==brain:
						fired = true
						break
		if fired or not wave.active or game.hp<=0: break
		await return_fire(true)
	if not expect(active.values().count("heavy")==1 and active.values().count("skitter")==2,"all three authored scouts entered"): return
	if not expect(lanes.keys()==["Front gate"],"all arrivals entered by Front gate"): return
	if not expect(raised and fired,"Ironhide warns the player and launches its own projectile"): return
	if not expect(in_view>=12,"direct warning before the burst has %d clear camera samples" % in_view): return
	if not await finish_raid(): return
	if not expect(game.bag.count("food")>=food+Front.SUPPLIES.food and game.bag.count("water")>=water+Front.SUPPLIES.water,
		"victory supplies reach the bag"): return
	print("FIRST_WATCH_SCOUTS_RESULT passed=",checks, " shots=",shots," hits=",hits," hp=",game.hp)
	quit(0)


func return_fire(scouts_only: bool) -> void:
	var wave = game.yard.defense
	if game.delay>0:
		await physics_frame
		return
	if game.rounds==0 and game.bag.count(game.weapon.ammo_id)>0:
		await press(KEY_R)
		return
	var target: CharacterBody3D
	var best := INF
	var eye: Vector3 = game.player.camera.global_position
	for body in wave.attackers:
		if not is_instance_valid(body) or not game.targets.has(body) or not body.visible: continue
		if scouts_only and body.get_meta("enemy")!="skitter": continue
		var point: Vector3 = body.get_child(0).global_position
		if eye.distance_to(point)<best and game.ray(eye,point,[game.player.get_rid()]).get("collider")==body:
			best = eye.distance_to(point)
			target = body
	if not is_instance_valid(target):
		await physics_frame
		return
	face(target.get_child(0).global_position)
	var before: int = game.rounds
	var health: int = target.get_meta("hp")
	await click()
	if game.rounds<before:
		shots += 1
		if not is_instance_valid(target) or int(target.get_meta("hp",health))<health: hits += 1


func finish_raid() -> bool:
	var wave = game.yard.defense
	for tick in 2500:
		if not wave.active or game.hp<=0: break
		await return_fire(false)
	for tick in 5: await physics_frame
	if not expect(shots>0 and hits>0,"ordinary mouse input spends rounds and hits scouts"): return false
	return expect(not wave.active and wave.attackers.is_empty() and not game.director.fighting and game.hp>0,"survive and clear the scout raid")
