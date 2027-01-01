extends SceneTree

# Run with an empty XDG_DATA_HOME, LONESTAR_FRONT=1, LONESTAR_FIRST_WATCH=1,
# LONESTAR_WEAPON_EQUIP_FIXTURE=1 and --fixed-fps 60. Signing saves automatically.
# Set LONESTAR_WEAPON_JOB to 0–4 for other registrations. Railwright runs the full reload route.
var job := 2
var issued: String
var game
var watch


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("EQUIP_ROUTE_", "PASS " if ok else "FAIL ", label)
	return ok


func run() -> void:
	var requested := OS.get_environment("LONESTAR_WEAPON_JOB")
	if not requested.is_empty():
		if not requested.is_valid_int() or int(requested) not in range(ConvoyState.JOBS.size()):
			quit(2)
			return
		job = int(requested)
	issued = ConvoyState.JOBS[job].gun
	var home := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if OS.get_environment("LONESTAR_WEAPON_EQUIP_FIXTURE")!="1" or home.is_empty() or \
			not ProjectSettings.globalize_path("user://").begins_with(home+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		check(false,"new isolated First Watch data directory required")
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	await process_frame
	var passed := await register()
	if passed:
		passed = await first_watch()
	if passed:
		passed = await switch_weapons()
	if passed:
		print("WEAPON_EQUIP_ROUTE_PASS")
		await current_scene.shutdown()
	else:
		quit(1)


func key(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	return event


func press(code: Key) -> void:
	for down in [true,false]:
		root.push_input(key(code,down))
		await process_frame


func carrying() -> bool:
	var view = game.armory.view
	var art: Node = view.get_node("VisualRoot")
	if not view.visible or not art.is_ancestor_of(game.armory.muzzle):
		return false
	if game.armory.has_new_source(game.weapon):
		return view is Viewmodel and art.find_children("*","Node3D",true,false).any(
			func(node): return node.scene_file_path==game.weapon.mesh_path)
	if not view is ViewmodelRig:
		return false
	# The canonical legacy fallback has a direct marker and camera meshes.
	# An incomplete optional source must never introduce an unrelated scene.
	for child in art.find_children("*","Node3D",true,false):
		if child.scene_file_path and child.scene_file_path!=game.weapon.mesh_path:
			return false
	return not art.find_children("*","MeshInstance3D",true,false).is_empty() and (
			ResourceLoader.exists(game.weapon.mesh_path) or game.armory.muzzle.get_parent()==art)


func inventory(index: int) -> bool:
	await press(KEY_I)
	if game.pad.tab!=0:
		return false
	# The pad can open on the last cursor or the equipped item.
	for step in game.armory.weapons.size():
		if game.pad.cursor==index:
			break
		await press(KEY_UP if game.pad.cursor>index else KEY_DOWN)
	return game.pad.cursor==index


func register() -> bool:
	var beta = current_scene
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","New game selected"):
		return false
	await press(KEY_ENTER)
	for i in 18000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch) and game.watch.opening.phase=="treatment","First Watch treatment"):
		return false
	watch = game.watch
	await press(KEY_ENTER) # Skip treatment
	await press(KEY_ENTER) # Get up
	for i in 180:
		if not watch.opening.phase:
			break
		await process_frame
	Input.parse_input_event(key(KEY_W,true))
	Input.flush_buffered_events()
	for i in 120:
		await physics_frame
		if watch.field.target()=="ticket":
			break
	Input.parse_input_event(key(KEY_W,false))
	Input.flush_buffered_events()
	for i in 8:
		await physics_frame
	if not check(watch.field.target()=="ticket","walked to Mara"):
		return false
	await press(KEY_E)
	for i in 180:
		if watch.creator.visible:
			break
		if watch.sub.answers:
			await press(KEY_1)
		elif watch.sub.cue:
			await press(KEY_ENTER)
		else:
			await process_frame
	if not check(watch.creator.visible and watch.creator.page==0,"opened registration from the TX-77"):
		return false
	await press(KEY_E)
	for step in job:
		await press(KEY_DOWN)
	await press(KEY_SPACE)
	if not check(watch.creator.page==1 and watch.creator.draft.job==job,"chose "+ConvoyState.JOBS[job].title):
		return false
	for i in 4:
		await press(KEY_E)
	for i in 6:
		if watch.opening.phase!="debrief":
			break
		await press(KEY_ENTER)
	return check(game.convoy.first_night() and game.convoy.profile.job==job and game.weapon.name==issued and \
			game.rounds==12 and game.bag.count("ammo")==24 and not watch.busy(),"signed "+issued+" and stock")


func first_watch() -> bool:
	var original: int = game.armory.view.get_node("VisualRoot").get_instance_id()
	var locked := 1 if job==0 else 0
	await press(KEY_1+locked)
	if not check(game.weapon.name==issued and issued in watch.overlay.report,"number key keeps issued kit"):
		return false
	if not check(await inventory(locked),"selected a different item in inventory"):
		return false
	await press(KEY_ENTER)
	await press(KEY_ESCAPE)
	if not check(watch.overlay.visible and issued+" issued until dawn" in watch.overlay.report,"inventory lock reaches the watch overlay"):
		return false
	if not check(game.pad.tab<0 and game.weapon.name==issued and game.armory.view.get_node("VisualRoot").get_instance_id()==original and \
			game.rounds==12 and game.bag.count("ammo")==24,"inventory respects the first-night lock"):
		return false
	# Mark Mara's route, then ask her about that route to open the watch review.
	for visit in 2:
		await press(KEY_E)
		for i in 5:
			if watch.sub.answers.has("plan"):
				break
			await press(KEY_ENTER)
		var option: int = watch.sub.answers.keys().find("plan")
		if not check(option>=0,"Mara offers a route action"):
			return false
		await press(KEY_1+option)
		if visit==0:
			await press(KEY_ENTER)
	if not check(watch.note.visible and watch.note.actions.has("sleep"),"review available at camp"):
		return false
	await press(KEY_1)
	await press(KEY_2)
	return check(game.convoy.day==2 and not watch.busy() and not watch.holstered() and game.weapon.name==issued,"stood watch until dawn")


func switch_weapons() -> bool:
	var arm = game.armory
	var reserve: int = game.bag.count("ammo")
	if not check(carrying(),"issued "+issued+" uses its canonical view after dawn"):
		return false
	if job!=2:
		await press(KEY_1)
		if not check(game.weapon.id=="ember" and carrying(),"default item available after dawn"):
			return false
		await press(KEY_1+job)
		return check(game.weapon.name==issued and carrying() and game.rounds==12 and \
				game.bag.count("ammo")==reserve,"returned to "+issued+" and the original clip")
	await press(KEY_2)
	if not check(game.weapon.id=="sundog" and game.message=="Rattler   ·   1 more raid","unearned item stays locked after dawn"):
		return false
	await press(KEY_1)
	if not check(game.weapon.id=="ember" and game.rounds==0 and arm.clips.sundog==12 and \
			game.bag.count("ammo")==reserve and "Ember" in game.message,"switch preserves signed clip and empty Ember"):
		return false
	await press(KEY_R)
	var loaded: int = game.rounds
	var left: float = arm.view.reload_left
	var visual: int = arm.view.get_node("VisualRoot").get_instance_id()
	if not check(loaded==arm.capacity() and left>0 and game.bag.count("ammo")==reserve-loaded,"reload spends one clip"):
		return false
	await press(KEY_1)
	if not check(arm.view.get_node("VisualRoot").get_instance_id()==visual and arm.view.reload_left>0 and arm.view.reload_left<left and \
			game.rounds==loaded and game.bag.count("ammo")==reserve-loaded,"same selection keeps the live reload"):
		return false
	if not check(await inventory(0),"selected current weapon during reload"):
		return false
	await press(KEY_ENTER)
	var confirmed: bool = game.message=="Ember   ·   Reloading" or game.pad.get("receipt")=="Already equipped"
	await press(KEY_ESCAPE)
	if not check(arm.view.get_node("VisualRoot").get_instance_id()==visual and arm.view.reload_left>0 and \
			confirmed,"inventory confirms current item without restarting reload"):
		return false
	for i in 150:
		if arm.view.reload_left<=0 and game.seat==0:
			break
		await physics_frame
	if not check(arm.view.reload_left<=0 and carrying(),"reload completes with Ember in hand"):
		return false
	# Look up and use one ordinary click so the two clips have different counts.
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(0,-500)
	root.push_input(motion)
	await physics_frame
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event)
		await physics_frame
	if not check(game.rounds==loaded-1 and arm.view.calm>0,"one click spends one round and plays the shot"):
		return false
	await press(KEY_3)
	if not check(game.weapon.id=="sundog" and game.rounds==12 and arm.clips.ember==loaded-1,"number key returns to signed weapon"):
		return false
	await press(KEY_1)
	if not check(game.weapon.id=="ember" and await inventory(2),"inventory highlights Sundog"):
		return false
	await press(KEY_ENTER)
	if not check(not arm.view.visible and arm.view.stow==1,"inventory switch keeps weapon holstered"):
		return false
	for frame in 20:
		await process_frame
		if arm.view.visible:
			return check(false,"weapon raised while inventory remained open")
	await press(KEY_ESCAPE)
	if not check(game.message=="Sundog   ·   12/12 loaded","inventory confirms the equipped clip"):
		return false
	for frame in 45:
		await process_frame
		if arm.view.stow==0:
			break
	if not check(arm.view.stow==0 and carrying(),"canonical view returns when inventory closes"):
		return false
	if not check(game.pad.tab<0 and game.weapon.id=="sundog" and game.rounds==12 and arm.clips.ember==loaded-1 and \
			game.bag.count("ammo")==reserve-loaded and arm.view.is_ancestor_of(arm.muzzle),"inventory switch preserves both clips and reserve"):
		return false
	await press(KEY_F5)
	await press(KEY_1)
	if not check(game.weapon.id=="ember" and game.rounds==loaded-1,"the partial clip survives a return trip"):
		return false
	await press(KEY_F9)
	if not check(carrying(),"restored Sundog mounted with its own effect origin"):
		return false
	return check(game.weapon.id=="sundog" and game.rounds==12 and arm.clips.ember==loaded-1 and \
			game.bag.count("ammo")==reserve-loaded and arm.view.is_ancestor_of(arm.muzzle),"checkpoint restores signed weapon and both clips")
