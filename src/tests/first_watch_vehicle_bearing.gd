extends "res://tests/first_watch_checkpoint.gd"

# Source-only focused presentation witness. Fresh isolated profile, normal
# title/sign/repair/dawn and physical boarding. Camera steering only is scripted.
# LONESTAR_CHECKPOINT_FIXTURE=1 LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1
# godot --headless --fixed-fps 60 --path src -s res://tests/first_watch_vehicle_bearing.gd

func note_choice(id: String) -> bool:
	if not watch.note.visible or not watch.note.actions.has(id):
		return false
	await key(KEY_1+watch.note.actions.keys().find(id))
	return true


func prepare_trip() -> bool:
	for id in ["breaker","randy","tires","barrel","truck"]:
		if not await interact(id):
			return false
		if id in ConvoyState.COSTS and not await note_choice("fix"):
			return false
	if not check("randy" in game.convoy.fixed and "truck" in game.convoy.fixed
			and game.bag.count("circuitry")==0,"real Randy and truck work orders completed"):
		return false
	if not await choose_lead("lyle") or not await interact("fire") or not await note_choice("sleep") or not await note_choice("dawn"):
		return false
	return check(game.convoy.day==2 and game.convoy.route=="lyle" and game.convoy.tracked.is_empty()
			and not game.convoy.visited,"normal dawn locks Lyle route without manual tracking")


# Follow native navigation toward a side of the actual parked car. A valid
# reticle Drive prompt and real E are required; never place player or vehicle.
func board_actual() -> bool:
	var car = game.car
	for tick in 1200:
		face(car.global_position+Vector3.UP)
		if game.aim(3.5)==car and game.focus().begins_with("Drive"):
			walk(false)
			await physics_frame
			face(car.global_position+Vector3.UP)
			await key(KEY_E)
			return check(car.driving,"physical Drive input boards the repaired truck")
		var side: float = 2.35 if tick<600 else -2.35
		var aim: Vector3 = car.global_position+car.global_basis.x*side
		var here: Vector3 = game.player.global_position
		var nav: RID = game.get_world_3d().navigation_map
		var path := NavigationServer3D.map_get_path(nav,here,aim,true,2)
		for point in path:
			if (point-here).slide(Vector3.UP).length()>.55:
				aim = point
				break
		face(Vector3(aim.x,game.player.camera.global_position.y,aim.z))
		walk(true)
		await physics_frame
	walk(false)
	return check(false,"actual repaired truck was not reachable")


func handbrake(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func move_truck() -> bool:
	var start: Vector3 = game.car.global_position
	walk(true)
	for i in 36:
		await physics_frame
	walk(false)
	handbrake(true)
	for i in 90:
		await physics_frame
		if game.car.linear_velocity.length()<1.:
			break
	handbrake(false)
	var moved: Vector3 = game.car.global_position-start
	return check(game.car.driving and moved.slide(Vector3.UP).length()>.15
			and game.car.linear_velocity.length()<3.,"normal accelerator moves the truck and brake permits safe exit")


func leave_actual() -> bool:
	await key(KEY_E)
	for tick in 8:
		await physics_frame
	return check(not game.car.driving and watch.overlay.visible,"ordinary exit restores on-foot overlay")


func direction(at: Vector3):
	var from: Vector3 = game.car.global_position if game.car.driving else game.player.global_position
	return atan2(at.x-from.x,-(at.z-from.z))


func old_bearing():
	var spots: Array = game.story.goals()
	if spots.is_empty():
		return null
	var from: Vector3 = game.car.global_position if game.car.driving else game.player.global_position
	spots.sort_custom(func(a,b): return a.distance_squared_to(from)<b.distance_squared_to(from))
	return direction(spots[0])


func same_angle(a, b) -> bool:
	if a==null or b==null:
		return a==b
	return absf(wrapf(float(a)-float(b),-PI,PI))<.002


func evidence() -> String:
	return JSON.stringify([game.convoy.snapshot(),game.bag.stock,game.story.snapshot()])


func bearing_check(expedition: bool, label: String) -> bool:
	for tick in 8:
		await physics_frame
	var expected = direction(watch.destination()) if expedition else old_bearing()
	var before := evidence()
	var actual = game.hud.bearing(game)
	return check(same_angle(actual,expected) and same_angle(game.hud.goal,expected)
			and same_angle(game.hud.art.goal,expected) and before==evidence(),label)


func manual_route() -> bool:
	await key(KEY_L)
	if not watch.logbook.visible or watch.logbook.selected!="lyle":
		return false
	await key(KEY_E)
	return game.convoy.tracked=="lyle" and not watch.logbook.visible


func unrelated_pin() -> bool:
	await key(KEY_TAB)
	if not watch.logbook.visible:
		return false
	for i in 3:
		await key(KEY_RIGHT)
	if watch.logbook.tab!=3 or watch.logbook.selected!="pallet":
		return false
	await key(KEY_E)
	return game.convoy.tracked=="pallet" and not watch.logbook.visible


func exercise() -> bool:
	var state: ConvoyState = game.convoy
	if not await board_actual():
		return false
	# The normal board input changes camera/visibility on the next update.
	for i in 8:
		await physics_frame
	var target: Vector3 = watch.destination()
	var previous = old_bearing()
	var selected: float = direction(target)
	print("BEARING BASELINE target=",target," old=",previous," selected=",selected,
		" car=",game.car.global_position," overlay=",watch.overlay.visible," hud=",game.hud.visible)
	if not check(target.is_finite() and not same_angle(previous,selected)
			and not watch.overlay.visible and game.hud.visible,"old story goal differs from actual Wattz approach"):
		return false
	if not await bearing_check(true,"automatic untracked driving bearing follows the real selected route"):
		return false
	if not check(state.tracked.is_empty(),"automatic bearing does not write a tracker"):
		return false
	if not await move_truck() or not await bearing_check(true,"expedition bearing updates after real vehicle movement"):
		return false

	# Isolated presentation preference; never a saved campaign or route change.
	var guidance: int = WristPad.Prefs.options.guidance
	WristPad.Prefs.options.guidance = 0
	var hidden_ok := await bearing_check(false,"guidance off preserves legacy compass")
	WristPad.Prefs.options.guidance = guidance
	if not hidden_ok:
		return false

	if not await leave_actual() or not await manual_route() or not await board_actual():
		return false
	if not await bearing_check(true,"manual tracked route also persists on mounted compass"):
		return false

	# Focused synchronous negative only: no frame, event, save or arrival.
	var was_visited: bool = state.visited
	state.visited = true
	var visited_ok := same_angle(game.hud.bearing(game),old_bearing())
	state.visited = was_visited
	if not check(visited_ok,"visited expedition does not override the ordinary compass"):
		return false

	if not await leave_actual() or not await unrelated_pin() or not await board_actual():
		return false
	if not await bearing_check(false,"unrelated explicit supply tracking keeps ordinary compass"):
		return false
	if not check(state.tracked=="pallet","bearing never clears the unrelated supply tracker"):
		return false

	if not await leave_actual() or not await manual_route():
		return false
	await key(KEY_V)
	for i in 6:
		await physics_frame
	if not check(game.yard.defense.active and game.director.fighting,"voluntary bell starts actual prologue"):
		return false
	if not await board_actual():
		return false
	if not await bearing_check(false,"active raid retains actual story bearing"):
		return false
	return check("Stop the ghouls" in game.story.active_guidance().objective and state.tracked=="lyle",
		"raid objective and expedition tracker survive mounted presentation")


func run() -> void:
	if not isolated() or FileAccess.file_exists(SLOT):
		print("VEHICLE_BEARING REFUSED needs a fresh isolated campaign")
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not await launch("new") or not await register() or not await prepare_trip() or not await exercise():
		quit(1)
		return
	print("FIRST_WATCH_VEHICLE_BEARING_PASS")
	await current_scene.shutdown()
