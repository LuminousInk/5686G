extends SceneTree

# Use a fresh XDG_DATA_HOME and LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1
# with --headless --fixed-fps 60. Add LONESTAR_TOUCH=1 for phone controls.
# Each route saves a real slot.
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
var phone := OS.get_environment("LONESTAR_TOUCH")!=""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("FIRST_WATCH_HUD_", "PASS " if ok else "FAIL ",label)
	if not ok:
		quit(2)
	return ok


func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame


func touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	root.push_input(event,true)


func cards_clear(hud, thumbs: Thumbs) -> bool:
	for card in hud.layout.cards.values():
		var bounds: Rect2 = card.rect
		if not Rect2(Vector2.ZERO,hud.size).encloses(bounds):
			return false
		for button in thumbs.pads:
			var radius: float = button.r*1.18
			if bounds.intersects(Rect2(button.at-Vector2.ONE*radius,Vector2.ONE*radius*2.)):
				return false
	return true


func walk_to_mara(game) -> bool:
	var thumbs: Thumbs = game.front.thumbs
	var hud = game.watch.overlay
	var start: Vector3 = game.player.global_position
	var stick := Layout.stick_center(thumbs.size)
	var pull := Vector2.UP*Layout.stick_radius(thumbs.size)
	touch(stick,true)
	var drag := InputEventScreenDrag.new()
	drag.relative = pull
	drag.position = stick+pull
	root.push_input(drag,true)
	for frame in 240:
		await physics_frame
		if hud.action:
			break
	touch(stick+pull,false)
	for frame in 5:
		await process_frame
	var distance: float = start.distance_to(game.player.global_position)
	if not check(distance>1.0 and thumbs.stick<0 and thumbs.axis==Vector2.ZERO,
			"walking stick moved %.2f m and released" % distance):
		return false
	if not check(hud.visible and hud.action=="Talk to Mara" and game.focus()==hud.action and thumbs.walk_focus==hud.action,
			"reticle, world interaction and touch focus agree on Mara"):
		return false
	var cards: Dictionary = hud.layout.cards
	if not check(cards.has("action") and cards.action.cap=="TALK" and cards.action.words=="Mara"
			and not cards.has("bearing") and not cards.has("guide") and cards_clear(hud,thumbs),
			"one readable TALK prompt replaces reached Mara guidance and clears the live buttons"):
		return false
	for pad in thumbs.pads:
		if pad.id=="E" and pad.text=="TALK":
			touch(pad.at,true)
			await process_frame
			touch(pad.at,false)
			await process_frame
			break
	return check(game.watch.opening.phase=="report" and game.watch.sub.visible and not hud.visible,
			"live TALK tap opens Mara’s report and hides the walk HUD")


func keyboard_walk(game) -> bool:
	var hud = game.watch.overlay
	var start: Vector3 = game.player.global_position
	# The movement poll reads held physical keys, not just viewport events.
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_W
		event.physical_keycode = KEY_W
		event.pressed = pressed
		Input.parse_input_event(event)
		if pressed:
			for frame in 240:
				await physics_frame
				if hud.action:
					break
	for frame in 5:
		await process_frame
	var distance: float = start.distance_to(game.player.global_position)
	if not check(distance>1.0 and not Input.is_physical_key_pressed(KEY_W),
			"keyboard walk moved %.2f m and released" % distance):
		return false
	var cards: Dictionary = hud.layout.cards
	if not check(hud.visible and hud.action==game.focus() and hud.action=="Talk to Mara" and
			cards.has("action") and cards.action.cap=="E" and cards.action.words==hud.action
			and not cards.has("bearing") and not cards.has("guide"),"desktop shows one E prompt for Mara"):
		return false
	await key(KEY_E)
	return check(game.watch.opening.phase=="report" and game.watch.sub.visible and not hud.visible,
			"E opens Mara’s report and hides the walk HUD")


func register(watch) -> bool:
	for frame in 300:
		if watch.creator.visible:
			break
		if watch.sub.answers:
			await key(KEY_1)
		elif watch.sub.cue:
			await key(KEY_ENTER)
		else:
			await process_frame
	if not check(watch.creator.visible,"report, handoff and power prompts lead to registration"):
		return false
	for page in 5:
		if not check(watch.creator.visible and watch.creator.page==page,"registration page %d" % (page+1)):
			return false
		await key(KEY_E)
	for frame in 12:
		if not watch.sub.visible:
			break
		if watch.sub.cue:
			await key(KEY_ENTER)
		else:
			await process_frame
	return check(watch.overlay.visible and watch.game.convoy.active() and
			watch.ledger.days("water")==3 and watch.ledger.days("food")==6,
			"signed manifest returns to the HUD with three days of water and six of food")


func switch_to_pad(game) -> bool:
	for opening in [true,false]:
		for pressed in [true,false]:
			var event := InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_BACK
			event.pressed = pressed
			root.push_input(event,true)
			await process_frame
		if not check(game.watch.logbook.visible==opening and game.watch.overlay.visible!=opening,
				"controller View "+("opens" if opening else "closes")+" the yard record"):
			return false
	await process_frame
	var cards: Dictionary = game.watch.overlay.layout.cards
	return check(cards.has_all(["action","log"]) and cards.action.cap=="A" and cards.log.words.begins_with("View"),
			"live controller input changes both the action and record hints")


func track_supplies(game) -> bool:
	var hud = game.watch.overlay
	var book = game.watch.logbook
	if phone:
		for button in game.front.thumbs.pads:
			if button.id=="Tab" and button.text=="TX77":
				touch(button.at,true)
				await process_frame
				touch(button.at,false)
				await process_frame
				break
	else:
		if not await switch_to_pad(game):
			return false
		await key(KEY_TAB)
	if not check(book.visible and not hud.visible and book.tab==0,"open the yard record from the HUD"):
		return false
	for step in 3:
		await key(KEY_RIGHT)
	if not check(book.tab==3 and book.selected=="pallet","supplies page selects the broken pallets"):
		return false
	await key(KEY_E)
	for frame in 5:
		await process_frame
	if not check(not book.visible and hud.visible and game.convoy.tracked=="pallet"
			and hud.pin=="pallet" and hud.position_3d.is_finite(),"confirmed supply pin returns to live wayfinding"):
		return false
	var cards: Dictionary = hud.layout.cards
	if not check(cards.has("bearing") and "Salvage broken pallets" in cards.bearing.words and "\u00a0m" in cards.bearing.words
			and "Tracking" in cards.bearing.words and not cards.has("guide") and not cards.has("notice"),
			"one objective carries the tracking confirmation, location and distance"):
		return false
	if not check(cards_clear(hud,game.front.thumbs) if phone else cards.action.cap=="E" and cards.log.words.begins_with("Tab"),
			"tracked objective clears touch controls" if phone else "keyboard hints return with keyboard input"):
		return false
	for frame in 360:
		await process_frame
	return check(hud.left==0 and cards.has("bearing") and "Salvage broken pallets" in cards.bearing.words
			and "Tracking" not in cards.bearing.words,"tracking confirmation expires while the objective stays")


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not check(not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/")
			and not FileAccess.file_exists(ConvoyState.SLOT),"fresh isolated campaign required"):
		return
	# The headless default window can be much smaller than a real handset.
	var initial := Vector2i(480,320) if phone else Vector2i(1280,720)
	root.size = initial
	await process_frame
	if not check(root.size==initial,str(initial)+" landscape with project stretch"):
		return
	if not check(change_scene_to_file("res://beta/start.tscn")==OK,"beta scene loads"):
		return
	await scene_changed
	var beta = current_scene
	await process_frame
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and
			beta.startup.title.cursor=="new","fresh title offers New game"):
		return
	await key(KEY_ENTER)
	for frame in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	var game = beta.game
	if not check(is_instance_valid(game) and is_instance_valid(game.watch) and is_instance_valid(game.front)
			and is_instance_valid(game.front.thumbs)==phone and not beta.menu.loading,
			"First Watch starts with "+("touch controls" if phone else "keyboard controls")):
		return
	var watch = game.watch
	var hud = watch.overlay
	for cue in ["Skip treatment","Get up"]:
		if not check(watch.sub.visible and watch.sub.cue==cue and not hud.visible,cue):
			return
		await key(KEY_ENTER)
	for frame in 180:
		await process_frame
		if hud.visible and (not phone or game.front.thumbs.mode=="walk"):
			break
	if not check(hud.visible and not game.hud.visible and hud.pin=="ticket" and hud.position_3d.is_finite(),
			"opening enables the First Watch bearing without a second HUD"):
		return
	if phone:
		if not await walk_to_mara(game):
			return
	elif not await keyboard_walk(game):
		return
	if not await register(watch):
		return
	await key(KEY_F5)
	if not check(hud.visible and hud.report=="Saved" and hud.left>0 and not hud.fault and FileAccess.file_exists(ConvoyState.SLOT),
			"save key shows a timed acknowledgement after a successful checkpoint"):
		return
	var resized := Vector2i(320,480) if phone else Vector2i(1920,1080)
	root.size = resized
	for frame in 3:
		await process_frame
	if not check(root.size==resized and (hud.size.x<hud.size.y)==phone and hud.visible and hud.report=="Saved"
			and hud.left>0 and hud.action==game.focus() and hud.layout.cards.has_all(["stock","action","notice"])
			and hud.layout.cards.notice.words=="Saved" and (cards_clear(hud,game.front.thumbs) if phone else hud.layout.cards.has("log")),
			str(resized)+" retains the save notice, stock and live prompt"):
		return
	for frame in 220:
		await process_frame
	if not check(hud.left==0 and hud.visible and hud.action==game.focus() and not hud.layout.cards.has("notice"),"notice expires and interaction stays current"):
		return
	if not await track_supplies(game):
		return
	await beta.shutdown()
