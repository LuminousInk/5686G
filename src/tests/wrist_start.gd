extends SceneTree

# Native input regression. Run in a fresh XDG_DATA_HOME with --fixed-fps 60,
# LONESTAR_FIRST_WATCH=1 and LONESTAR_FRONT=1. Add LONESTAR_TOUCH=1 for phones.
const Prefs = preload("res://first_watch/ui/preferences.gd")
var game
var screen: PadScreen
var failed := 0
var passed := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	failed += int(not ok)
	passed += int(ok)

func key(code: int) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)

func joy(button: int) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		root.push_input(e,true)

func tap(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 3
		event.pressed = down
		root.push_input(event,true)


func spot(field: String, value: Variant) -> Vector2:
	for cell in screen.spots:
		if cell.has(field) and cell[field]==value:
			return screen.get_global_transform_with_canvas()*cell.rect.get_center()
	return Vector2.INF


func mouse(point: Vector2, button: int) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)


func enter_first_watch() -> bool:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT) or FileAccess.file_exists(Front.SETTINGS):
		check(false,"Use an isolated, empty XDG_DATA_HOME for the First Watch checkpoint")
		return false
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		return false
	await scene_changed
	await process_frame
	var host = current_scene
	if not is_instance_valid(host.startup) or host.startup.title.cursor!="new":
		return false
	key(KEY_ENTER)
	for i in 30000:
		await process_frame
		if is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading:
			break
	game = host.game
	if not is_instance_valid(game) or not is_instance_valid(game.watch):
		return false
	var watch = game.watch
	check(watch.opening.phase=="treatment","New Game opens the medical scene")
	for i in 6000:
		await process_frame
		if watch.opening.phase=="cot":
			break
	if watch.opening.phase!="cot":
		return false
	key(KEY_E)
	for i in 800:
		await process_frame
		if not watch.busy():
			break
	if watch.busy():
		return false
	# Walk through the tent doorway using the physical key polled by player_input.
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_W
		event.physical_keycode = KEY_W
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		if down:
			for i in 100:
				await physics_frame
				if watch.field.target()=="ticket":
					break
	key(KEY_E)
	if watch.opening.phase!="report":
		check(false,"Reach Mara from the cot and start her report")
		return false
	var reviewed := false
	for i in 1200:
		await process_frame
		if watch.creator.visible:
			if not Front.touch and watch.creator.page==1:
				await settle()
				key(KEY_DOWN)
				key(KEY_SPACE)
				check(watch.creator.draft.job==1,"Choose Outrider at registration")
			reviewed = reviewed or watch.creator.page==4
			key(KEY_E) # Next on each page, then Sign.
		elif watch.sub.visible and watch.sub.answers:
			key(KEY_1)
		elif watch.sub.visible and watch.sub.cue:
			key(KEY_E)
		elif not watch.busy():
			break
	var ready: bool = reviewed and game.convoy.active() and game.story.has("heard_brief") and not watch.busy()
	if ready:
		var job: int = 0 if Front.touch else 1
		check(game.convoy.profile.job==job and game.weapon.id==game.armory.weapons[job].id,"The signed class receives its issued weapon")
	check(ready,"Report, TX-77, review, signature and debrief reach free play")
	return ready


func settle() -> void:
	for i in 4:
		await process_frame


func supply_cards() -> void:
	var before: Dictionary = game.bag.stock.duplicate()
	var health: int = game.hp
	var energy: int = game.ap
	game.hp = game.progress.max_hp()-2
	game.ap = 94
	key(KEY_I)
	for i in game.convoy.profile.job+2:
		key(KEY_UP)
	check(["HP now","+2"] in PadPages.build(game,"pad",game.pad.cursor).detail.stats,"Food previews the actual room for healing")
	key(KEY_DOWN)
	check(["AP now","+6"] in PadPages.build(game,"pad",game.pad.cursor).detail.stats,"Water previews the capped gain")
	game.ap = 100
	key(KEY_E)
	for i in InventoryState.RESOURCES.find("water"):
		key(KEY_DOWN)
	check(["AP now","Full"] in PadPages.build(game,"pad",game.pad.cursor).detail.stats,"Resources explains a full AP bar")
	game.bag.exchange({"water":-before.water})
	game.ap = 0
	check(["AP now","Empty"] in PadPages.build(game,"pad",game.pad.cursor).detail.stats,"No gain is promised for an empty stack")
	game.bag.exchange({"water":before.water})
	game.hp = health
	game.ap = energy
	key(KEY_I)
	check(game.bag.stock==before,"Reading both supply cards leaves stock unchanged")


func watch_leads() -> void:
	await settle()
	var story: String = game.story.tracked
	var marker: String = game.convoy.tracked
	var goal: String = game.watch.overlay.guidance_hint
	key(KEY_I)
	for i in 3:
		key(KEY_E)
	await settle()
	var page := PadPages.build(game,"pad",game.pad.cursor)
	check(game.pad.tab==3 and goal!="" and page.detail.lead==goal and page.rows[0].text=="First Watch","The first-night wrist objective matches the active HUD")
	Prefs.options.guidance = 0
	check(PadPages.build(game,"pad",game.pad.cursor).detail.lead=="Review your leads on the TX-77.","Landmarks mode avoids giving a tracked direction")
	Prefs.options.guidance = 1
	if Front.touch and not game.wrist.up():
		tap(spot("key","Enter"))
	else:
		joy(JOY_BUTTON_A)
	await settle()
	var record = game.watch.logbook
	check(record.visible and record.tab==1 and game.pad.tab==-1 and game.modal.is_empty(),"The wrist opens TX-77 Leads without stacking menus")
	if game.wrist.mounted:
		for i in 20:
			await process_frame
		check(not game.wrist.visible and game.wrist.lift==0,"The arm finishes lowering while the TX-77 record is paused")
	key(KEY_I)
	await settle()
	check(not record.visible and not paused and game.pad.tab==0,"Gear returns from TX-77 to the inventory")
	key(KEY_I)
	check(game.story.tracked==story and game.convoy.tracked==marker and game.convoy.route.is_empty(),"Reading leads leaves both trackers and the route alone")


# Use the existing camp transactions to stage dawn, then track a destination
# through the player-facing logbook and check the wrist in both states.
func dawn_card() -> void:
	var watch = game.watch
	if not watch.ledger.listen("vance") or not watch.ledger.choose("vance"):
		check(false,"Set up a signed lead for dawn")
		return
	watch.field.dawn()
	await settle()
	var original: String = game.story.objective("act1_timetable")
	for tracked in [false,true]:
		if tracked:
			key(KEY_L)
			await settle()
			key(KEY_ENTER)
			await settle()
		key(KEY_I)
		for i in 3:
			key(KEY_E)
		await settle()
		var page := PadPages.build(game,"pad",game.pad.cursor)
		if tracked:
			check(game.convoy.tracked=="vance" and "bell" in page.detail.lead and "when ready" in page.detail.lead and not game.yard.defense.active,"A tracked expedition leaves the yard bell pending")
		else:
			check(game.convoy.day==2 and game.convoy.tracked.is_empty() and page.detail.lead==original,"The ordinary wake objective returns at dawn")
		key(KEY_I)
	check(game.story.at("act1_timetable","wake") and game.story.objective("act1_timetable")==original,"The wrist never rewrites the underlying objective")


func check_redraws(screen: PadScreen) -> void:
	await settle()
	var draws := [0]
	var count := func(): draws[0] += 1
	screen.draw.connect(count)
	for i in 120:
		await process_frame
	check(draws[0]>0 and draws[0]<20,"Idle inventory reuses its draw commands (%d redraws over 120 frames)" % draws[0])
	var live := true
	for i in 12:
		key(KEY_E)
		await process_frame
		live = live and screen.wrist_layout.revision==game.pad.revision
	screen.draw.disconnect(count)
	check(live and game.pad.tab==0,"Every tab change updates on the next frame")


# Only used when the real wrist and rig are mounted. Project a drawn tab center
# through the glass and the held-object lens into the player's input viewport.
func wrist_tab_point(index: int) -> Vector2:
	var wrist: WristPad = game.wrist
	if not wrist.up():
		return Vector2.INF
	for spot in wrist.page.spots:
		if spot.get("tab",-1)!=index:
			continue
		var target: Vector2 = spot.rect.get_center()/WristPad.PAGE-Vector2(.5,.5)
		var offset := target
		for i in 4:
			offset = target/(1.+offset.length_squared()*.09)
		var at := Vector3(offset.x*WristPad.GLASS.x+WristPad.CENTRE.x,.0135,offset.y*WristPad.GLASS.y-WristPad.CENTRE.y)
		var eye: Vector3 = game.player.camera.global_transform.affine_inverse()*(wrist.glass.global_transform*at)
		if eye.z>=0:
			return Vector2.INF
		var size := wrist.get_viewport().get_visible_rect().size
		var focal := size.y*.5/tan(deg_to_rad(Viewmodel.LENS*.5))
		return size*.5+Vector2(eye.x,-eye.y)*focal/-eye.z
	return Vector2.INF
