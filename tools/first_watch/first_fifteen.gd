extends "observe.gd"
# Run via playtest.sh. The controller reads the live HUD, panel selections and
# resulting receipts. All interaction goes through the project's input stack.
const Posts = preload("res://first_watch/story/posts.gd")
const LIVE_SECONDS := 900


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var userdata := ProjectSettings.globalize_path("user://").trim_suffix("/")
	if not check(out.is_absolute_path() and userdata == out.path_join("data/LoneStarPlaytest")
			and not FileAccess.file_exists(ConvoyState.SLOT) and not FileAccess.file_exists("user://first-watch.cfg")
			and not FileAccess.file_exists(out.path_join("trace.txt")) and OS.get_cmdline_user_args().is_empty(),
			"Requires a new isolated playtest.sh run"):
		return
	trace = FileAccess.open(out.path_join("trace.txt"), FileAccess.WRITE)
	if not check(trace != null, "Cannot write trace"):
		return
	if not check(rendered == (mode != "headless"), "Display does not match requested mode"):
		return
	var scene: String = ProjectSettings.get_setting("application/run/main_scene")
	record("entry=%s engine=%s display=%s renderer=%s adapter=%s sparse=%s hz=%d" % [
		scene, Engine.get_version_info().string, DisplayServer.get_name(),
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), sparse, tick_rate])
	if rendered:
		root.focus_exited.connect(func(): hold("Game window lost focus"))
	if not check(change_scene_to_file(scene) == OK, "Project main scene failed"):
		return
	await scene_changed
	host = current_scene
	await process_frame
	if not check(host.startup != null and host.startup.title.visible and host.startup.title.cursor == "new"
			and not host.startup.title.saved, "Expected fresh First Watch New game"):
		return
	await capture("new_game")
	new_game_at = wall()
	milestone("new_game_requested")
	await press(KEY_ENTER)
	if not check(host.startup.pending == "new", "Enter did not request New game"):
		return
	var arrived := func(): return is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading
	if not await wait_for(arrived, 300, "Fresh New game failed to load"):
		return
	game = host.game
	watch = game.watch
	if not check(watch.opening.phase == "treatment" and watch.opening.time < 1.0
			and not watch.field_test and game.front != null, "Expected complete medical opening"):
		return
	physics_frame.connect(sample)
	record("New game loaded")
	if sparse:
		RenderingServer.render_loop_enabled = false
		root.disable_3d = true
	await opening()
	if stopped:
		return
	# Choose only a route offered by a companion after hearing the lead.
	for id in ["breaker", "randy", "tires", "barrel", "truck", "vance", "fire"]:
		var before := stock()
		if not await interact(id):
			return
		if id in ConvoyState.FINDS:
			if not check(id in game.convoy.found, "Salvage missing " + id) or not transaction(before, id):
				return
		elif id in ConvoyState.COSTS:
			if not await choose("fix") or not check(id in game.convoy.fixed, "Job failed " + id):
				return
			if not transaction(before, id):
				return
			await capture(id + "_ready")
		elif id == "vance":
			if not await wait_for(func(): return watch.sub.visible and "plan" in watch.sub.answers, 120, "No route offered"):
				return
			await capture("lead")
			await answer("plan")
			if not check(game.convoy.route == id and id in game.convoy.heard, "Route choice failed"):
				return
			await capture("tomorrow")
			await press(KEY_E)
		else:
			if not await choose("sleep") or not await choose("dawn"):
				return
	var saved := SaveManager.decode(FileAccess.get_file_as_string(ConvoyState.SLOT))
	if not check(game.convoy.day == 2 and saved.get("day") == 2
			and saved.runtime.convoy.route == game.convoy.route, "Missing or stale dawn checkpoint"):
		return
	milestone("dawn_verified route="+game.convoy.route)
	await capture("day_two")
	await press(KEY_L)
	if not check(watch.logbook.visible and watch.logbook.selected == game.convoy.route, "Expected chosen destination"):
		return
	await capture("track_destination")
	await press(KEY_E)
	if not await wait_for(func(): return watch.overlay.position_3d.is_finite() and watch.overlay.pin == game.convoy.route, 8, "No destination marker"):
		return
	if not await study_map():
		return
	await walk("road")
	if stopped or not check(moving_ticks >= LIVE_SECONDS * tick_rate
			and wall() >= LIVE_SECONDS and elapsed_receipt, "Short, accelerated or missing elapsed receipt"):
		return
	await capture("minute_15")
	if not stopped:
		record("WATCH_15_COMPLETE live_ticks=%d moving_ticks=%d stills=%d" % [
			active_ticks, moving_ticks, snaps.size()])
		stopped = true
		await host.shutdown()


func opening() -> void:
	if not await wait_for(func(): return watch.opening.time >= 4., 180, "Treatment did not advance"):
		return
	await capture("treatment")
	if not await wait_for(func(): return watch.opening.phase == "cot" and watch.sub.cue == "Get up", 300, "No Get up"):
		return
	await capture("cot")
	await press(KEY_E)
	if not await wait_for(func(): return watch.overlay.visible and watch.overlay.position_3d.is_finite(), 90, "No Mara marker"):
		return
	await capture("first_steps")
	if not await interact("ticket"):
		return
	if not await wait_for(func(): return watch.sub.visible and "survivors" in watch.sub.answers, 180, "No rescue choices"):
		return
	await capture("mara")
	await answer("survivors")
	milestone("first_story_choice survivors")
	if not await wait_for(func(): return watch.sub.cue == "Power on", 240, "No power switch"):
		return
	await capture("power_on")
	await press(KEY_E)
	if not await wait_for(func(): return watch.sub.cue == "Register", 90, "No Register cue"):
		return
	await capture("register")
	await press(KEY_E)
	for page in 5:
		if not check(watch.creator.visible and watch.creator.page == page, "Expected creator page %d" % page):
			return
		await capture(["identity", "class", "convoy", "deputy", "review"][page])
		await press(KEY_E)
	if not check(game.convoy.active() and game.bag.count("circuitry") == 0, "Manifest not signed or unexpected starting parts"):
		return
	milestone("manifest_signed")
	await capture("briefing")
	await wait_for(func(): return watch.overlay.visible and not watch.busy(), 180, "Debrief did not finish")


func answer(id: String) -> void:
	record("reply " + watch.sub.answers[id])
	await press(KEY_1 + watch.sub.answers.keys().find(id))


func choose(id: String) -> bool:
	if not check(watch.note.visible and not watch.note.warning and id in watch.note.actions, "Missing safe choice " + id):
		return false
	await capture(watch.note.origin + "_" + (watch.field.choice if id == "fix" else id))
	record("action " + watch.note.actions[id])
	await press(KEY_1 + watch.note.actions.keys().find(id))
	return not stopped


func interact(id: String) -> bool:
	if watch.overlay.pin != id or not watch.overlay.position_3d.is_finite():
		await press(KEY_TAB)
		var tab := 3 if id in Posts.FINDS else 2 if id in Posts.JOBS else 0
		for i in tab:
			await press(KEY_RIGHT)
		var book = watch.logbook
		if not check(book.visible and book.tab == tab and id in book.entries, "Missing log entry " + id):
			return false
		await process_frame
		for i in book.entries.size():
			if book.selected == id:
				break
			await press(KEY_DOWN)
		if not check(book.selected == id, "Could not highlight " + id + " from " + book.selected):
			return false
		await capture("track_" + id)
		await press(KEY_E)
		if not await wait_for(func(): return watch.overlay.visible and watch.overlay.pin == id and watch.overlay.position_3d.is_finite(), 10, "Missing marker " + id):
			return false
	await walk(id)
	if stopped:
		return false
	await capture("prompt_" + id)
	if not check(watch.overlay.action == Posts.action(id, game.convoy.active()), "Prompt changed for " + id):
		return false
	record("use " + watch.overlay.action)
	await press(KEY_E)
	if id in ConvoyState.CREW and game.convoy.active():
		return check(watch.chat.person == id, "Expected %s, got %s. Prompt now %s" % [id, watch.chat.person, watch.overlay.action])
	return not stopped


func walk(id: String) -> void:
	var road := id == "road"
	var prompt := Posts.action(id, game.convoy.active())
	var since := active_ticks
	var anchor: Vector3 = game.player.global_position
	var stuck := 0
	var next_view := 60
	var hz := tick_rate
	var next_check := since + hz
	var progress_tick := since
	var best := INF
	var side := KEY_A
	var detours := 0
	# Keep walking until even the stricter in-motion counter reaches 15 min.
	while moving_ticks < LIVE_SECONDS * hz:
		if not road and watch.overlay.action == prompt:
			# Release movement and let the deceleration finish. The HUD can
			# still be showing the previous frame's target while turning.
			key_down(KEY_W, false)
			await create_timer(0.2).timeout
			if watch.overlay.action == prompt:
				break
		if stopped or not watch.overlay.visible or not watch.overlay.position_3d.is_finite():
			hold("Lost guidance to " + id)
			return
		var pin: Vector3 = watch.overlay.position_3d
		var goal := highway_heading(pin) if road else pin
		if road or watch.overlay.turning:
			goal.y = game.player.camera.global_position.y
		else:
			goal.y -= 1.0 if id in ConvoyState.CREW else 0.63
		look(goal)
		var delta: Vector3 = goal - game.player.camera.global_position
		key_down(KEY_W, delta.normalized().dot(-game.player.camera.global_basis.z) > 0.85)
		await physics_frame
		if active_ticks >= next_check:
			next_check = active_ticks + hz
			var here: Vector3 = game.player.global_position
			var remaining := Vector2(pin.x - here.x, pin.z - here.z).length()
			if remaining < best - 2.:
				best = remaining
				progress_tick = active_ticks
				detours = 0
			stuck = stuck + 1 if Vector2(here.x - anchor.x, here.z - anchor.z).length() < 0.4 else 0
			anchor = here
			if stuck == 1:
				for i in game.player.get_slide_collision_count():
					var hit: KinematicCollision3D = game.player.get_slide_collision(i)
					if hit.get_normal().y < 0.7 and is_instance_valid(hit.get_collider()):
						record("contact %s normal=%v" % [hit.get_collider().name, hit.get_normal()])
				await press(KEY_SPACE)
			if stuck >= 2 or (road and active_ticks - progress_tick > 6 * hz):
				key_down(KEY_W, false)
				# A short side-step can slide straight back into a corner.
				# Back up and give the obstruction a wider berth on retry.
				detours = detours + 1 if active_ticks - progress_tick > 6 * hz else 0
				if detours:
					key_down(KEY_S, true)
					await create_timer(0.75).timeout
					key_down(KEY_S, false)
				record("detour %d %s" % [detours, OS.get_keycode_string(side)])
				key_down(side, true)
				await create_timer(1.4 + minf(3.0, detours * 1.5)).timeout
				key_down(side, false)
				if game.player.global_position.distance_to(here) < 0.6:
					side = KEY_D if side == KEY_A else KEY_A
				next_check = active_ticks + 2 * hz
			if (road and active_ticks - progress_tick > 30 * hz) or (not road and active_ticks - since > 30 * hz):
				key_down(KEY_W, false)
				await capture("blocked_" + id)
				hold("Blocked toward %s target=%v prompt=%s" % [id, goal, watch.overlay.action])
				return
		if road and active_ticks >= next_view * hz:
			await capture("road_%03d" % next_view)
			next_view += 120
	key_down(KEY_W, false)
	await process_frame
