extends SceneTree

# Native input regression. Run in a fresh XDG_DATA_HOME with --fixed-fps 60,
# LONESTAR_FIRST_WATCH=1 and LONESTAR_FRONT=1. Add LONESTAR_TOUCH=1 for phones.
const Prefs = preload("res://first_watch/ui/preferences.gd")
var game
var failed := 0
var passed := 0
var screen: PadScreen

func _initialize() -> void:
	run.call_deferred()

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
			reviewed = reviewed or watch.creator.page==4
			key(KEY_E) # Next on each page, then Sign.
		elif watch.sub.visible and watch.sub.answers:
			key(KEY_1)
		elif watch.sub.visible and watch.sub.cue:
			key(KEY_E)
		elif not watch.busy():
			break
	var ready: bool = reviewed and game.convoy.active() and game.story.has("heard_brief") and not watch.busy()
	check(ready,"Report, TX-77, review, signature and debrief reach free play")
	return ready


func settle() -> void:
	for i in 4:
		await process_frame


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


func cells_fit() -> bool:
	var physical := screen.get_viewport().get_screen_transform()*screen.get_global_transform_with_canvas()
	var bounds := Rect2(Vector2.ZERO,root.size)
	var targets: Array[Rect2] = []
	var tabs := []
	var row := false
	for hit in screen.spots:
		var cell: Rect2 = physical*hit.rect
		if not bounds.encloses(cell) or minf(cell.size.x,cell.size.y)<43.99:
			print("BAD CELL ",hit," ",cell," at ",root.size)
			return false
		for other in targets:
			if cell.intersects(other):
				return false
		targets.append(cell)
		for button in game.front.thumbs.pads:
			var r: float = button.r*1.18
			if hit.rect.intersects(Rect2(button.at-Vector2.ONE*r,Vector2.ONE*r*2.)):
				return false
		if hit.has("tab"):
			tabs.append(hit.tab)
		if hit.has("row") and hit.row==game.pad.cursor:
			row = true
	return tabs==range(game.pad.TABS.size()) and spot("key","Tab").is_finite() and row


func touch_route() -> void:
	var thumbs: Thumbs = game.front.thumbs
	await settle()
	for button in thumbs.pads:
		if button.id=="I":
			tap(thumbs.get_global_transform_with_canvas()*button.at)
			break
	await settle()
	check(game.pad.tab==0 and thumbs.mode=="pad","Touch PAD opens inventory from First Watch")
	for size in [Vector2i(568,320),Vector2i(844,390),Vector2i(320,568),Vector2i(390,844),Vector2i(1280,720)]:
		root.size = size
		await settle()
		var valid: bool = root.size==size and screen.visible and game.hud.visible
		for i in game.pad.TABS.size():
			var point := spot("tab",i)
			if not point.is_finite():
				valid = false
				break
			tap(point)
			await settle()
			valid = valid and game.pad.tab==i and cells_fit()
		check(valid,"Touch tabs, actions and selected row fit and clear the rail at "+str(size))
	tap(spot("tab",0))
	await settle()
	key(KEY_UP)
	await settle()
	var water: int = game.bag.count("water")
	game.ap = 94
	tap(spot("row",game.pad.cursor))
	await settle()
	check(game.bag.count("water")==water,"Touching the selected supply only inspects it")
	tap(spot("key","Enter"))
	await settle()
	check(game.ap==100 and game.bag.count("water")==water-1 and "+6 AP" in game.pad.receipt,"Drink reports actual capped AP gained")
	tap(spot("tab",1))
	await settle()
	var eat := spot("key","H")
	tap(spot("tab",2))
	tap(eat)
	check(game.pad.tab==2 and game.pad.receipt.is_empty(),"An old Eat target cannot act after a tab switch")
	await settle()
	tap(spot("key","Tab"))
	await settle()
	check(game.pad.tab==-1 and thumbs.mode=="walk","Touch Close returns control to play")


func controls() -> void:
	var before: Dictionary = game.bag.stock.duplicate()
	game.hp -= 2
	joy(JOY_BUTTON_Y)
	await settle()
	var surface: PadScreen = game.wrist.page if game.wrist.up() else screen
	check(game.pad.tab==0 and screen.kind=="pad" and not surface.spots.is_empty(),"Y opens a live inventory page")
	if game.wrist.up():
		joy(JOY_BUTTON_RIGHT_STICK)
		await settle()
		check(game.wrist.enlarged and not screen.spots.is_empty(),"R3 opens the enlarged display")
	joy(JOY_BUTTON_Y)
	check(game.pad.tab==-1 and game.bag.stock==before and game.hp==game.progress.max_hp()-2,"Second Y closes without spending food")
	key(KEY_I)
	check(game.pad.tab==0,"I opens inventory")
	joy(JOY_BUTTON_LEFT_SHOULDER)
	joy(JOY_BUTTON_LEFT_SHOULDER)
	var feel: float = game.front.feel
	joy(JOY_BUTTON_DPAD_RIGHT)
	check(game.pad.tab==4 and game.front.feel>feel,"Shoulders wrap, Settings D-pad adjusts the live value")
	joy(JOY_BUTTON_DPAD_LEFT)
	key(KEY_E)
	key(KEY_E)
	var equipped: String = game.weapon.id
	var marks: Dictionary = game.story.marks.duplicate()
	joy(JOY_BUTTON_A)
	check(game.story.marks==marks and game.pad.receipt=="Already equipped","Inspecting the equipped gun cannot change ownership")
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_A)
	check(game.pad.tab==0 and game.weapon.id==equipped and "tonight" in game.pad.receipt,"Signed first-night weapon lock stays in force")
	key(KEY_H)
	check(game.bag.count("food")==before.food-1 and "+2 HP" in game.pad.receipt,"Eat reports actual capped healing")
	key(KEY_H)
	check(game.bag.count("food")==before.food-1 and game.pad.receipt=="HP already full","Full HP refusal costs nothing")
	key(KEY_I)
	check(game.pad.tab==-1 and game.modal.is_empty(),"I closes and clears the modal")


func motion() -> void:
	var wrist: WristPad = game.wrist
	check(WristPad.fits(Vector2(1280,720)) and not WristPad.fits(Vector2(844,390)) and not WristPad.fits(Vector2(720,1280)),"Physical glass requires a readable displayed size")
	wrist.advance_lift(true,.2)
	var halfway := wrist.lift
	wrist.advance_lift(false,.05)
	check(halfway>0 and halfway<1 and wrist.lift>0 and wrist.lift<halfway,"Lower reverses an interrupted lift")
	Prefs.options.motion = 1
	wrist.advance_lift(true,.016)
	var still := wrist.lift==1 and wrist.power==1 and wrist.clock==0 and wrist.jolt==0
	wrist.advance_lift(false,.016)
	check(still and wrist.lift==0 and wrist.power==0,"Reduced motion opens and closes without travel")
	Prefs.options.motion = 0
	Prefs.options.contrast = 1
	key(KEY_I)
	await settle()
	check(wrist.high_contrast() and not wrist.up() and not screen.spots.is_empty(),"High contrast exposes the flat page")
	key(KEY_ESCAPE)
	Prefs.options.contrast = 0


func scrap_and_save() -> void:
	var start: Vector3 = game.player.position
	game.player.position = game.pad.bodies.toolbox.position+Vector3.UP*.4
	check(game.pad.collect("toolbox"),"Collect a repair kit through the existing pickup verb")
	game.player.position = start
	var before: Dictionary = game.bag.stock.duplicate()
	key(KEY_F5)
	key(KEY_I)
	key(KEY_UP)
	var fill: int = game.bag.limit("metal_scrap")-game.bag.count("metal_scrap")
	game.bag.exchange({"metal_scrap":fill})
	var full: Dictionary = game.bag.stock.duplicate()
	key(KEY_X)
	check(game.pad.junk==["toolbox"] and game.bag.stock==full and "No room" in game.pad.receipt,"Full stack preserves the entire scrap batch")
	game.bag.exchange({"metal_scrap":-fill})
	key(KEY_X)
	check(game.pad.junk.is_empty() and game.bag.count("metal_scrap")>before.metal_scrap and game.pad.cursor==game.pad.row_count()-1,"Scrap all returns the cursor to a live row")
	key(KEY_I)
	key(KEY_F9)
	check(game.bag.stock==before and game.pad.junk==["toolbox"] and not game.pad.bodies.toolbox.visible,"F5 and F9 restore the pending pickup and all inventory counts")


func run() -> void:
	root.size = Vector2i(1280,720)
	if not await enter_first_watch():
		check(false,"First Watch reached free play")
		quit(2)
		return
	screen = game.hud.screen
	await controls()
	await motion()
	if Front.touch:
		await touch_route()
	scrap_and_save()
	for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for n in current_scene.find_children("*",kind,true,false):
			n.stop()
			n.stream = null
	await create_timer(.2,true,false,true).timeout
	print("WRIST_INVENTORY ",passed,"/",failed)
	quit(2 if failed else 0)
