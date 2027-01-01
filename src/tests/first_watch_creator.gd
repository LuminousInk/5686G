extends SceneTree

# Run with LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1 LONESTAR_TOUCH=1,
# a fresh XDG_DATA_HOME and --fixed-fps 60. Uses the normal title, movement,
# conversation and registration inputs. No staged profile or scene shortcuts.
# Optionally pass -- job0 through -- job4 to sign as a specific class.
const SIZES := [Vector2i(480,320),Vector2i(480,360),Vector2i(568,320),Vector2i(844,390),Vector2i(320,568),
	Vector2i(320,480),Vector2i(390,844),Vector2i(1280,720)]
var failures := 0
var checks := 0
var watch
var creator


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
	print("FIRST_WATCH_CREATOR_", "PASS " if ok else "FAIL ", label)
	return ok


func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func key(code: Key, down: bool, unicode := 0) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.unicode = unicode
	send(event)


func press(code: Key, unicode := 0) -> void:
	key(code,true,unicode)
	key(code,false)
	await process_frame


func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		send(event)
	await process_frame


func enter() -> bool:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return check(false,"project scene loads")
	await scene_changed
	var beta = current_scene
	await process_frame
	if not check(beta.startup!=null and beta.startup.title.visible and beta.startup.title.cursor=="new","New game focused"):
		return false
	await press(KEY_ENTER)
	for i in 20000:
		if is_instance_valid(beta.game) and beta.game.watch!=null and not beta.menu.loading:
			break
		await process_frame
	if not check(is_instance_valid(beta.game) and beta.game.watch!=null and not beta.menu.loading,"New game loads First Watch"):
		return false
	watch = beta.game.watch
	var opening = watch.opening
	if not check(opening.phase=="treatment","treatment underway"):
		return false
	await press(KEY_E)
	await press(KEY_E)
	for i in 240:
		if opening.phase=="":
			break
		await physics_frame
	key(KEY_W,true)
	for i in 240:
		if watch.field.target()=="ticket":
			break
		await physics_frame
	key(KEY_W,false)
	if not check(watch.field.target()=="ticket","walk from cot to Mara"):
		return false
	await press(KEY_E)
	for i in 20:
		if opening.phase!="report":
			break
		await press(KEY_1 if opening.line=="reply" else KEY_E)
	if opening.phase=="give":
		await press(KEY_E)
	if opening.phase=="power":
		await press(KEY_E)
	for i in 240:
		if watch.sub.cue=="Register":
			break
		await physics_frame
	await press(KEY_E)
	creator = watch.creator
	return check(creator.visible and opening.phase=="create" and creator.page==0,"handoff, power, Register")


func tap(panel, id: String, canceled := false) -> void:
	if not panel.targets.has(id):
		check(false,"visible target "+id)
		return
	await gesture(panel,panel.targets[id].get_center(),Vector2.ZERO,canceled)


func gesture(panel, point: Vector2, motion: Vector2, canceled := false) -> void:
	var transform: Transform2D = panel.get_global_transform_with_canvas()
	for down in [true,false]:
		if not down and motion:
			var drag := InputEventScreenDrag.new()
			drag.index = 2
			point += motion
			drag.position = transform*point
			drag.relative = transform.basis_xform(motion)
			root.push_input(drag,true)
		var touch := InputEventScreenTouch.new()
		touch.index = 2
		touch.pressed = down
		touch.canceled = not down and canceled
		touch.position = transform*point
		root.push_input(touch,true)
	await process_frame


func targets_fit(panel, ids: Array) -> bool:
	var previous: Array[Rect2] = []
	var bounds := Rect2(Vector2.ZERO,panel.size)
	for id in ids:
		if not panel.targets.has(id):
			return false
		var target: Rect2 = panel.targets[id]
		if not bounds.encloses(target) or target.size.y<44 or target.size.x<44:
			return false
		for rect in previous:
			if rect.intersects(target):
				return false
		previous.append(target)
		if panel.hit(target.get_center())!=id:
			return false
	return true


func resize_window(dimensions: Vector2i) -> void:
	root.size = dimensions
	for i in 3:
		await process_frame


func identity() -> void:
	var preview = creator.face
	var actor = preview.actor
	check(actor.rig.scene_file_path=="res://first_watch/actors/female.glb" and preview.portrait,"authored Build B portrait")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(actor.rig.scene_file_path=="res://first_watch/actors/male.glb" and actor.anim.is_playing(),"Build A rig and rest animation")
	var angle: float = preview.spin
	await pad(JOY_BUTTON_Y)
	check(preview.spin!=angle and is_equal_approx(actor.rotation.y,preview.spin),"Y rotates live rig")
	await pad(JOY_BUTTON_X)
	check(not preview.portrait and preview.stage.visible,"X reveals outfit")
	await tap(creator,"zoom")
	check(preview.portrait and not preview.stage.visible,"touch restores portrait")
	angle = preview.spin
	await gesture(creator,creator.frame.get_center(),Vector2(68,0),true)
	check(preview.spin!=angle and not creator.drag and actor.reach.attention==0.,"drag releases gaze and touch ownership")
	await gesture(creator,creator.targets.body.get_center(),Vector2(0,-198))
	check(creator.cursor=="body" and not creator.targets.has("body"),"touch scroll moves focused row offscreen")
	await pad(JOY_BUTTON_A)
	check(creator.targets.has("body") and creator.draft.body==0,"A reveals a hidden row without changing it")
	for field in ["skin","hair","tint","beard","dye"]:
		await pad(JOY_BUTTON_DPAD_DOWN)
		check(creator.cursor==field and creator.targets.has(field),"controller reveals "+field)
		await pad(JOY_BUTTON_DPAD_RIGHT)
		check(creator.draft[field]!=ConvoyState.DEFAULT[field] and actor.outfit[field]==creator.draft[field],"live "+field)
	for i in 7:
		await pad(JOY_BUTTON_DPAD_UP)
		if creator.cursor=="name":
			break
	await pad(JOY_BUTTON_A)
	var entry = creator.entry
	if not check(entry.visible,"name editor opens from controller"):
		return
	await press(KEY_SLASH,47)
	check(entry.select_all and entry.value==creator.draft.name and entry.warning!="","invalid input preserves selected name")
	await pad(JOY_BUTTON_X)
	await tap(entry,"ok")
	check(entry.visible and entry.warning!="" and creator.draft.name==ConvoyState.DEFAULT.name,"blank submission rejected visibly")
	for dimensions in SIZES:
		await resize_window(dimensions)
		check(entry.targets.size()==45 and targets_fit(entry,entry.targets.keys()),"45 keyboard targets at "+str(dimensions))
	await resize_window(Vector2i(568,320))
	await tap(entry,"R")
	await tap(entry,"I")
	await tap(entry,"O")
	await tap(entry,"ok")
	check(not entry.visible and creator.draft.name=="Rio","touch name accepted")
	await tap(creator,"name")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(entry.cursor=="A","D-pad moves vertically on actual keys")
	await pad(JOY_BUTTON_A)
	for i in 18:
		await pad(JOY_BUTTON_A)
	check(entry.value.length()==18 and entry.warning!="","visible character limit feedback")
	await pad(JOY_BUTTON_B)
	check(not entry.visible and creator.draft.name=="Rio","cancel preserves draft")


func classes() -> void:
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	var ids := ["job0","job1","job2","job3","job4"]
	var actor = creator.face.actor
	for dimensions in SIZES:
		await resize_window(dimensions)
		check(creator.page==1 and targets_fit(creator,ids),"all five class targets at "+str(dimensions))
		if dimensions.x<960:
			check(creator.compact_layout and creator.compact_max_scroll==0.,"class kit stays visible at "+str(dimensions))
		var fits := true
		for i in ids.size():
			var size: Vector2 = creator.targets.get(ids[i],Rect2()).size
			var width := size.x-14.
			if not creator.compact_layout or creator.Identity._stacked(creator):
				width -= 104.
			var job: Dictionary = ConvoyState.JOBS[i]
			fits = fits and creator.type_size(creator.BODY,job.title,12).x<=width
			if size.y>=51.:
				fits = fits and creator.type_size(creator.BODY,creator.Identity.perk(job,width),12).x<=width
		check(fits,"class label widths at "+str(dimensions))
	await resize_window(Vector2i(480,320))
	await tap(creator,"job2",true)
	check(creator.draft.job==0,"canceled class tap discarded")
	await tap(creator,"job0")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(creator.draft.job==3,"D-pad follows the class grid")
	for i in ids.size():
		await tap(creator,ids[i])
		var dressed := ConvoyState.dressed(creator.draft)
		var job: Dictionary = ConvoyState.JOBS[i]
		var available: float = creator.compact_area.size.x-14.
		var summary: String = creator.Identity.kit_line(creator)
		check(creator.type_size(creator.BODY,summary,12).x<=available and creator.type_size(creator.BODY,job.effect,12).x<=available,"kit and bonus fit "+job.title)
		check(creator.draft.job==i and actor.outfit==dressed and creator.weapons[i].name==job.gun,"live "+job.title+" kit")
		check(actor.skel.get_node("Webbing").visible==dressed.coat and actor.skel.get_node("Scarf").visible==dressed.scarf and actor.skel.get_node("CoatArmsBracer").visible==dressed.plates,"authored "+job.title+" outfit")
		check(not watch.game.convoy.active(),"preview leaves campaign unsigned")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(creator.cursor=="next","controller can reach the class footer")
	await pad(JOY_BUTTON_A)
	check(creator.page==2,"A advances via Next")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check(creator.page==1 and creator.draft.job==4,"Back preserves class choice")
	await resize_window(Vector2i(1280,720))
	await press(KEY_UP)
	await press(KEY_ENTER)
	check(creator.page==1 and creator.draft.job==3,"Enter chooses highlighted class before advancing")
	var args := OS.get_cmdline_user_args()
	if args and check(args[0] in ids,"valid class for signing"):
		await tap(creator,args[0])
		check(creator.draft.job==ids.find(args[0]),"select "+args[0]+" for signing")
	var signed_profile: Dictionary = creator.draft.duplicate()
	for i in 4:
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	var game = watch.game
	check(watch.opening.phase=="debrief" and game.convoy.profile==signed_profile,"normal manifest signs chosen identity and class")
	var job: Dictionary = ConvoyState.JOBS[signed_profile.job]
	check(game.weapon.name==job.gun and game.progress.convoy==ConvoyState.bonuses(signed_profile),"issued "+job.gun+" and mechanical bonuses")
	check(creator.face.render_target_update_mode==SubViewport.UPDATE_DISABLED,"hidden preview stops rendering")


func run() -> void:
	root.size = Vector2i(568,320)
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("A fresh isolated XDG_DATA_HOME is required")
		quit(2)
		return
	if await enter():
		await process_frame
		await identity()
		await classes()
	if current_scene:
		paused = true
		for kind in ["AudioStreamPlayer","AudioStreamPlayer3D","AudioStreamPlayer2D"]:
			for source in current_scene.find_children("*",kind,true,false):
				source.stop()
				source.stream = null
		# The dummy mixer uses wall time even with --fixed-fps.
		OS.delay_msec(200)
		current_scene.queue_free()
		for i in 3:
			await process_frame
	print("FIRST_WATCH_CREATOR_RESULT passed=",checks-failures," failed=",failures)
	quit(0 if failures==0 else 1)
