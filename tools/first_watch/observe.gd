extends SceneTree
# Measurement and inputs for the standalone First Watch playthrough.
# Only enables sparse rendering on request. Never changes gameplay or camera state.
var host
var game
var watch
var out := OS.get_environment("WATCH_RUN")
var mode := OS.get_environment("WATCH_MODE")
var sparse := mode == "stills"
var rendered := DisplayServer.get_name() != "headless"
var tick_rate := Engine.physics_ticks_per_second
var interval_start := 0.0
var active_ticks := 0
var moving_ticks := 0
var story_ticks := 0
var previous := Vector3.INF
var distance := 0.0
var snaps := {}
var held := {}
var highway := PackedVector2Array()
var bend := 0
var stopped := false
var trace: FileAccess
var start := Time.get_ticks_msec()
var new_game_at := -1.0
var elapsed_receipt := false


func wall() -> float:
	return (Time.get_ticks_msec() - start) / 1000.0


func record(label: String) -> void:
	var hz := float(tick_rate)
	var line := "wall=%8.2f live=%7.2f moving=%7.2f story_ui=%6.2f m=%6.1f  %s" % [
		wall(), active_ticks / hz, moving_ticks / hz, story_ticks / hz, distance, label]
	if is_instance_valid(game):
		line += "  pos=%v hp=%d" % [game.player.global_position, game.hp]
	print(line)
	if trace:
		trace.store_line(line)
		trace.flush()


# This clock includes actual loading and story time after requesting New Game.
# It does not replace or relax the existing 900-second movement requirement.
func milestone(label: String) -> void:
	if new_game_at>=0.:
		record("WATCH_MILESTONE elapsed_from_new=%8.2f %s" % [wall()-new_game_at,label])


func elapsed_snapshot() -> void:
	var elapsed := wall()-new_game_at
	if elapsed_receipt or new_game_at<0. or elapsed<900.:
		return
	var state: ConvoyState = game.convoy
	var details := {"signed":state.active(),"day":state.day,"route":state.route,
		"tracked":state.tracked,"visited":state.visited,"heard":state.heard,
		"found":state.found,"fixed":state.fixed,"stock":game.bag.stock,
		"quest_stage":game.story.quests["act1_timetable"].stage,
		"opening":watch.opening.phase,"chat":watch.chat.person,
		"note":watch.note.origin if watch.note.visible else "",
		"creator":watch.creator.visible,"logbook":watch.logbook.visible,"busy":watch.busy()}
	elapsed_receipt = true
	record("WATCH_ELAPSED_15 elapsed_from_new=%8.2f state=%s" % [elapsed,JSON.stringify(details)])


func sample() -> void:
	if stopped or not is_instance_valid(watch):
		return
	if Engine.physics_ticks_per_second != tick_rate or Engine.time_scale != 1.0:
		hold("Simulation clock changed")
		return
	# Check short windows as well as the final duration. A slow first load
	# must not conceal a fast-forwarded simulation. Allow physics catch-up.
	if (active_ticks + story_ticks) % (10 * tick_rate) == 0:
		if interval_start > 0 and wall() - interval_start < 9.5:
			hold("Accelerated physics interval")
			return
		interval_start = wall()
	if current_scene != host or host.game != game or game.watch != watch or watch.closed:
		hold("Scene or campaign changed")
		return
	if watch.pause.visible or game.hp <= 0 or host.menu.loading or host.menu.opened or host.startup.title.visible:
		hold("Unexpected pause, death or travel")
		return
	if watch.overlay.fault:
		hold(watch.overlay.fault)
		return
	elapsed_snapshot()
	if paused or watch.busy() or watch.legacy() or watch.opening.phase:
		story_ticks += 1
		previous = Vector3.INF
		if story_ticks % (10 * tick_rate) == 0:
			record("story " + watch.opening.phase + " " + watch.sub.cue)
		return
	active_ticks += 1
	var pos: Vector3 = game.player.global_position
	if previous.is_finite():
		var step := Vector2(pos.x - previous.x, pos.z - previous.z).length()
		distance += step
		# Exclude deceleration, idle drift and jumping in place.
		if step > 0.005 and (KEY_W in held or KEY_A in held or KEY_S in held or KEY_D in held):
			moving_ticks += 1
	previous = pos
	if active_ticks % (30 * tick_rate) == 0:
		record("live checkpoint")


func check(ok: bool, why: String) -> bool:
	if not ok:
		hold(why)
	return ok


func hold(why: String) -> void:
	if stopped:
		return
	stopped = true
	for key in held.keys():
		key_down(key, false)
	record("HELD " + why)
	quit(1)


func key_down(key: Key, down: bool) -> void:
	if held.has(key) == down or (stopped and down):
		return
	if down:
		held[key] = true
	else:
		held.erase(key)
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func stock() -> Dictionary:
	var amounts := {}
	for item in CampLedger.NAMES:
		amounts[item] = watch.ledger.count(item)
	return amounts


func transaction(before: Dictionary, id: String) -> bool:
	var pickup := id in ConvoyState.FINDS
	var change: Dictionary = ConvoyState.FINDS[id] if pickup else ConvoyState.COSTS[id]
	var after := stock()
	for item in before:
		var delta: int = change.get(item, 0) * (1 if pickup else -1)
		if after[item] - before[item] != delta:
			hold("Unexpected %s balance after %s" % [item, id])
			return false
	record("%s verified %s" % [id, after])
	milestone(("salvage_verified " if pickup else "repair_verified ")+id)
	return true


func press(key: Key) -> void:
	key_down(key, true)
	await process_frame
	key_down(key, false)
	await process_frame


func look(goal: Vector3) -> void:
	var player = game.player
	var vector: Vector3 = goal - player.camera.global_position
	var yaw := atan2(-vector.x, -vector.z)
	var pitch := atan2(vector.y, Vector2(vector.x, vector.z).length())
	var radians := Vector2(angle_difference(yaw, player.rotation.y), player.camera.rotation.x - pitch)
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = radians.limit_length(0.18) / (0.002 * game.front.feel)
	motion.relative = motion.screen_relative
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


# Read only the gold I-35 line shown on the relief map. Neither a travel
# beacon nor a developer route is used. The destination stays the HUD pin.
func study_map() -> bool:
	var atlas = game.corridor.atlas
	await press(KEY_N)
	if not check(atlas.visible, "N did not open the road guide"):
		return false
	if atlas.printed:
		await press(KEY_P)
	if not check(not atlas.printed and not atlas.routes.is_empty(), "No highway on the relief map"):
		return false
	await capture("highway_map")
	highway = atlas.routes[0].duplicate()
	highway.reverse() # North to south, toward the mission.
	await press(KEY_N)
	return check(not atlas.visible and not highway.is_empty(), "Could not return from the map")


func highway_heading(pin: Vector3) -> Vector3:
	var here: Vector3 = game.player.position - game.corridor.position
	# Leave the shed first. Take a diagonal approach to the highway, then
	# follow the bends instead of aiming straight at buildings in New Austin.
	if bend == 0 and distance < 110.0:
		return pin
	var ahead := 170.0 if bend == 0 else 12.0
	while bend < highway.size() and highway[bend].y < here.z + ahead:
		bend += 1
	if bend == highway.size():
		return pin
	return Vector3(highway[bend].x, 0, highway[bend].y) + game.corridor.position


func wait_for(condition: Callable, seconds: float, reason: String) -> bool:
	var limit := wall() + seconds
	while not condition.call():
		if stopped or wall() > limit:
			hold(reason)
			return false
		await process_frame
	return true


func capture(label: String) -> void:
	if stopped:
		return
	record(label)
	if not rendered or snaps.has(label):
		return
	if sparse:
		root.disable_3d = false
	await process_frame
	if sparse and is_instance_valid(watch):
		RenderingServer.force_draw()
	else:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if sparse and is_instance_valid(watch):
		root.disable_3d = true
	if not check(image != null and image.get_size() == root.size, "Missing or wrong-sized viewport"):
		return
	var path := out.path_join("%02d_%s.png" % [snaps.size() + 1, label])
	if not check(not FileAccess.file_exists(path) and image.save_png(path) == OK, "PNG write " + label):
		return
	var verified := Image.load_from_file(path)
	if not check(verified != null and verified.get_size() == image.get_size(), "PNG read " + label):
		return
	var dark := 1.0
	var light := 0.0
	for y in range(8, verified.get_height(), 16):
		for x in range(8, verified.get_width(), 16):
			var value := verified.get_pixel(x, y).get_luminance()
			dark = minf(dark, value)
			light = maxf(light, value)
	if not check(light - dark > 0.08, "Blank capture " + label):
		return
	var digest := FileAccess.get_sha256(path)
	if not check(not digest.is_empty() and digest not in snaps.values(), "Missing or repeated image " + label):
		return
	snaps[label] = digest
	record("saved %s sha256=%s live_ticks=%d moving_ticks=%d" % [
		path.get_file(), digest, active_ticks, moving_ticks])
