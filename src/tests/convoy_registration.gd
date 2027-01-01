extends SceneTree

# Run with a fresh XDG_DATA_HOME and --fixed-fps 60. This signs a real
# First Watch checkpoint through the configured main scene and input router.
const Registration = preload("res://first_watch/ui/convoy_registration.gd")
const Cast = preload("res://first_watch/story/roster.gd")
var watch
var panel
var failures := 0
var entry_size := Vector2i(1280,720)


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1
	return ok


func frames(n := 2) -> void:
	for i in n:
		await process_frame


func key(code: Key, character := "") -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		if character:
			event.unicode = character.unicode_at(0)
		event.pressed = down
		root.push_input(event,true)


func touch(point: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 1
	event.position = point
	event.pressed = down
	event.canceled = canceled
	root.push_input(event,true)


func drag(start: Vector2, end: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 1
	event.position = end
	event.relative = end-start
	root.push_input(event,true)


func tap(id: String, canceled := false) -> void:
	if not panel.targets.has(id):
		check(false,"missing target "+id+" on "+str(panel.targets.keys()))
		return
	var box: Rect2 = panel.targets[id]
	var at: Vector2 = panel.get_global_transform_with_canvas()*box.get_center()
	touch(at,true)
	touch(at,false,canceled)
	await frames()


func register() -> bool:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return false
	await scene_changed
	await frames()
	var host = current_scene
	panel = host.startup.title
	if not check(panel.visible and panel.cursor=="new","Fresh title offers New game"):
		return false
	await tap("new")
	for i in 5000:
		await process_frame
		if is_instance_valid(host.game) and is_instance_valid(host.game.watch):
			watch = host.game.watch
			break
	if not check(is_instance_valid(watch) and watch.opening.phase=="treatment","New game starts treatment"):
		return false
	key(KEY_E)
	await frames()
	key(KEY_E)
	for i in 240:
		await process_frame
		if not watch.busy():
			break
	var stick := Thumbs.Layout.stick_center(watch.game.front.thumbs.size)
	var end := stick+Vector2.UP*Thumbs.Layout.stick_radius(watch.game.front.thumbs.size)
	touch(stick,true)
	drag(stick,end)
	for i in 130:
		await process_frame
		if watch.field.target()=="ticket":
			break
	touch(end,false)
	if not check(watch.field.target()=="ticket","Walk from the cot to Mara"):
		print(watch.game.player.position,watch.game.front.thumbs.axis,watch.opening.phase)
		return false
	key(KEY_E)
	for i in 300:
		await process_frame
		if watch.creator.visible:
			break
		if watch.sub.cue or watch.sub.answers:
			key(KEY_E)
	panel = watch.creator
	await frames()
	return check(panel.visible and panel.page==0,"Mara's report, handoff and power switch open registration")


func pad(button: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)
	await frames()


func desktop() -> void:
	await tap("next")
	await tap("next")
	check(panel.page==2 and not panel.compact_layout,"Desktop Convoy page")
	await tap("company")
	key(KEY_F,"F")
	key(KEY_O,"o")
	key(KEY_X,"x")
	key(KEY_ENTER)
	await frames()
	check(panel.draft.company=="Fox","Edit the convoy name")
	for i in ConvoyState.ORIGINS.size():
		await tap("origin%d"%i)
		check(panel.draft.origin==i and Registration.effect(ConvoyState.ORIGINS[i])!="","Select origin %d"%i)
	for i in ConvoyState.AIMS.size():
		await tap("aim%d"%i)
		check(panel.draft.aim==i and Registration.effect(ConvoyState.AIMS[i])!="","Select aspiration %d"%i)
	await tap("origin0",true)
	check(panel.draft.origin==2,"Canceled tap leaves Settlers selected")
	var schemes := true
	for i in ConvoyState.LIMITS.flag:
		await tap("chip:flag:%d"%i)
		schemes = schemes and panel.draft.flag==i
	check(schemes,"All six palette previews select their actual flag")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(panel.draft.flag==0,"D-pad wraps the active palette")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(panel.page==3,"Shoulder advances to deputy")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	check(panel.draft.deputy=="vance","Controller appoints the focused deputy")
	for id in ConvoyState.CREW:
		await tap(id)
		check(panel.draft.deputy==id and panel.face.record==Cast.LOOKS[id],"Select "+ConvoyState.CREW[id].name)
	await tap("lyle")
	var bonus := ConvoyState.bonuses(panel.draft)
	check(Registration.effect(ConvoyState.CREW.lyle,bonus)=="+7 metal per junk batch","Settlers and Lyle show their combined bonus")
	await tap("next")
	await tap("back")
	check(panel.page==3 and panel.draft.deputy=="lyle","Revising the record retains the deputy")


func sweep(ids: Array) -> bool:
	var seen := {}
	for i in 12:
		for id in ids:
			if not panel.targets.has(id):
				continue
			var hit: Rect2 = panel.targets[id]
			if not panel.compact_area.encloses(hit) or hit.size.x<44 or hit.size.y<44 or panel.hit(hit.get_center())!=id:
				return false
			seen[id] = true
		if panel.compact_scroll>=panel.compact_max_scroll:
			break
		await tap("scroll_down")
	return seen.size()==ids.size()


func handheld(size: Vector2i) -> void:
	root.size = size
	await frames(4)
	await tap("tab2")
	var ids := ["company","origin0","origin1","origin2","aim0","aim1","aim2","aim3",
		"-mark","+mark","-flag","+flag","-pattern","+pattern"]
	check(panel.compact_layout and panel.size==Vector2(size) and await sweep(ids),"Convoy controls reachable at "+str(size))
	await tap("tab3")
	check(await sweep(ConvoyState.CREW.keys()),"All deputies reachable at "+str(size))


func browse(tab: String, ids: Array) -> bool:
	var before: Dictionary = panel.draft.duplicate()
	await tap(tab)
	for i in ids.find(panel.cursor):
		await pad(JOY_BUTTON_DPAD_UP)
	for id in ids:
		if panel.cursor!=id or not panel.targets.has(id):
			return false
		if id!=ids.back():
			await pad(JOY_BUTTON_DPAD_DOWN)
	return panel.draft==before


func choose_compact() -> void:
	await tap("tab4")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check(panel.cursor=="lyle" and panel.targets.has("lyle"),"Back from Review immediately shows the appointed deputy on controller")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check(panel.cursor=="origin2" and panel.targets.has("origin2"),"Back to Convoy reveals the selected origin")
	var ids := ["company","origin0","origin1","origin2","aim0","aim1","aim2","aim3","mark","flag","pattern"]
	check(await browse("tab2",ids),"Controller can see each origin, aspiration and flag dial without changing the record")
	check(await browse("tab3",ConvoyState.CREW.keys()),"Controller can see every deputy without appointing")
	await tap("tab2")
	await pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.cursor=="aim0" and panel.targets.has("aim0") and panel.draft.aim==3,"Compact D-pad reveals the next choice without selecting it")
	await tap("tab2")
	await tap("origin0")
	check(panel.draft.origin==0,"Touch changes origin on compact layout")
	for id in ["scroll_down","origin2","scroll_down","scroll_down","aim1","scroll_down","+mark","scroll_down","-flag","+pattern"]:
		await tap(id)
	check(panel.draft.origin==2 and panel.draft.aim==1 and panel.draft.mark==1 and panel.draft.flag==5 and panel.draft.pattern==1,"Compact origin, aspiration and all flag dials apply")
	await tap("next")
	var pos: Vector2 = panel.get_global_transform_with_canvas()*panel.targets.ticket.get_center()
	var end := pos-Vector2(0,100)
	touch(pos,true)
	drag(pos,end)
	touch(end,false)
	check(panel.compact_scroll>0 and panel.draft.deputy=="lyle","Dragging a deputy row scrolls without appointing")
	await pad(JOY_BUTTON_A)
	check(panel.draft.deputy=="lyle" and panel.targets.has(panel.cursor),"Confirm cannot appoint a deputy scrolled out of view")
	for id in ["tab3","vance","scroll_down","scroll_down","lyle"]:
		await tap(id)
	check(panel.draft.deputy=="lyle","A scrolled deputy row accepts touch")


func sign_and_load() -> void:
	var profile: Dictionary = panel.draft.duplicate()
	await tap("next")
	check(panel.page==4 and not watch.game.convoy.active() and not watch.camp.flag.sheet.visible
		and not FileAccess.file_exists(ConvoyState.SLOT),"Draft stays unsigned through Review")
	await tap("next")
	var game = watch.game
	if not check(game.convoy.profile==profile and not panel.visible and watch.opening.phase=="debrief","Sign through Review"):
		return
	check(game.hp==110 and game.progress.bonus("metal")==7 and game.convoy.route=="","Signed effects apply without a route commitment")
	check(watch.ledger.count("water")==21 and watch.ledger.count("food")==42 and watch.ledger.count("metal_scrap")==8,"Seven people's starting rations and metal remain exact")
	for i in 120:
		if watch.opening.phase=="debrief" and watch.sub.visible and watch.sub.cue:
			key(KEY_E)
		await process_frame
	var flag = watch.camp.flag
	check(flag.profile==profile and flag.hoist==1. and flag.sheet.is_visible_in_tree() and flag.paint.size==Vector2i(576,352),"The physical camp banner hoists the selected design")
	var old = game.convoy
	if check(FileAccess.file_exists(ConvoyState.SLOT) and not watch.busy(),"Signed checkpoint exists after briefing"):
		key(KEY_F9)
		await frames(6)
		check(game.convoy!=old and game.convoy.profile==profile and flag.profile==profile
			and watch.ledger.count("food")==42 and watch.ledger.count("water")==21
			and game.progress.bonus("metal")==7,"Load checkpoint restores the signed record without paying twice")


func exercise() -> void:
	await desktop()
	for size in [Vector2i(320,568),Vector2i(390,844),Vector2i(844,390),Vector2i(568,320),Vector2i(480,320)]:
		var space := Rect2(Vector2.ZERO,Vector2(size))
		var cloth := Registration.flag_rect(space)
		check(space.grow(.01).encloses(cloth) and is_equal_approx(cloth.size.aspect(),576./352.),"Flag keeps camp proportions at "+str(size))
		await handheld(size)
	await choose_compact()


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		check(false,"Use a fresh, isolated campaign directory")
		quit(2)
		return
	root.size = entry_size
	OS.set_environment("LONESTAR_FRONT","1")
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	OS.set_environment("LONESTAR_TOUCH","1")
	if not await register():
		quit(2)
		return
	await exercise()
	await sign_and_load()
	for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for source in current_scene.find_children("*",kind,true,false):
			source.stop()
			source.stream = null
	await create_timer(.2,true,false,true).timeout
	current_scene.queue_free()
	await frames(5)
	print("CONVOY_REGISTRATION failures=",failures)
	quit(1 if failures else 0)
