extends "res://tests/wrist_start.gd"

# Native inventory input after a signed New Game. See wrist_start.gd for flags.
var screen: PadScreen

func _initialize() -> void:
	run.call_deferred()

func tap(point: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 3
		event.pressed = down
		root.push_input(event,true)


func mouse(point: Vector2, button: int) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = button
		event.pressed = down
		root.push_input(event,true)


func spot(field: String, value: Variant) -> Vector2:
	for cell in screen.spots:
		if cell.has(field) and cell[field]==value:
			return screen.get_global_transform_with_canvas()*cell.rect.get_center()
	return Vector2.INF


func cells_fit(surface: PadScreen, tube := false) -> bool:
	var physical := root.get_screen_transform()*surface.get_global_transform_with_canvas()
	var bounds := Rect2(Vector2.ZERO,root.size)
	if tube:
		var height := root.size.y*WristPad.GLASS.y/(2.*absf(WristPad.RAISED.z)*tan(deg_to_rad(Viewmodel.LENS*.5)))
		var scale := height/WristPad.PAGE.y
		physical = Transform2D.IDENTITY.scaled(Vector2.ONE*scale)
		bounds = Rect2(Vector2.ZERO,WristPad.PAGE*scale)
	var targets: Array[Rect2] = []
	var tabs := []
	var row := false
	var visible_rows := 0
	var close := false
	for hit in surface.spots:
		var cell: Rect2 = physical*hit.rect
		if not bounds.encloses(cell) or minf(cell.size.x,cell.size.y)<43.99:
			print("BAD CELL ",hit," ",cell," at ",root.size)
			return false
		for other in targets:
			if cell.intersects(other):
				return false
		targets.append(cell)
		for button in ([] if tube else game.front.thumbs.pads):
			var r: float = button.r*1.18
			if hit.rect.intersects(Rect2(button.at-Vector2.ONE*r,Vector2.ONE*r*2.)):
				return false
		if hit.has("tab"):
			tabs.append(hit.tab)
		if hit.has("row"):
			visible_rows += 1
			row = row or hit.row==game.pad.cursor
		close = close or hit.get("key","")=="Tab"
	return tabs==range(game.pad.TABS.size()) and close and row and visible_rows>=mini(2,game.pad.row_count())


# Exercise the real page at tube resolution without requiring owner artwork.
# The nominal projection checks control size, not a rendered arm or a ray hit.
func tube_layout() -> void:
	key(KEY_I)
	var tube := SubViewport.new()
	tube.size = Vector2i(WristPad.PAGE)
	tube.disable_3d = true
	tube.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(tube)
	var page := PadScreen.new()
	page.game = game
	page.kind = "pad"
	page.base = 24
	page.size = WristPad.PAGE
	tube.add_child(page)
	page.set_process(false)
	for size in [Vector2i(1024,600),Vector2i(1280,720)]:
		root.size = size
		await settle()
		var valid := true
		for i in game.pad.TABS.size():
			page.queue_redraw()
			await settle()
			valid = valid and game.pad.tab==i and cells_fit(page,true)
			key(KEY_E)
		check(valid,"Nominal wrist projection keeps 44 px touch targets at "+str(size))
	tube.queue_free()
	key(KEY_I)
	await settle()


func touch_route() -> void:
	var thumbs: Thumbs = game.front.thumbs
	await settle()
	for button in thumbs.pads:
		if button.id=="I":
			tap(thumbs.get_global_transform_with_canvas()*button.at)
			break
	await settle()
	check(game.pad.tab==0 and thumbs.mode=="pad","Touch PAD opens inventory from First Watch")
	if game.wrist.up():
		key(KEY_Z)
		await settle()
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
			valid = valid and game.pad.tab==i and cells_fit(screen)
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
	var food: int = game.bag.count("food")
	game.hp -= 2
	tap(spot("tab",2))
	tap(eat)
	check(game.pad.tab==2 and game.pad.receipt.is_empty() and game.bag.count("food")==food and game.hp==game.progress.max_hp()-2,"An old Eat target cannot act after a tab switch")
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
	check(game.pad.cursor==game.convoy.profile.job,"Inventory highlights the issued gun")
	if game.wrist.up():
		for i in 32:
			await process_frame
		var point := wrist_tab_point(1)
		if point.is_finite():
			if Front.touch: tap(point)
			else: mouse(point,MOUSE_BUTTON_LEFT)
		check(game.pad.tab==1,"A projected input hits the real Resources tab")
		key(KEY_Q)
		joy(JOY_BUTTON_RIGHT_STICK)
		await settle()
		check(game.wrist.enlarged and not screen.spots.is_empty(),"R3 opens the enlarged display")
		key(KEY_Z)
		await settle()
		check(game.wrist.up() and game.pad.tab==0 and game.pad.cursor==game.convoy.profile.job,"Z returns to the same item on the wrist")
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
	await settle()
	check(screen.spots.is_empty(),"A quick release clears targets even when First Watch hides the HUD")


func motion() -> void:
	var wrist: WristPad = game.wrist
	wrist.advance_lift(false,1.)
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


func desktop_route() -> void:
	Prefs.options.contrast = 1
	key(KEY_I)
	await check_redraws(screen)
	mouse(spot("tab",1),MOUSE_BUTTON_LEFT)
	await settle()
	mouse(spot("row",0),MOUSE_BUTTON_WHEEL_UP)
	await settle()
	check(game.pad.tab==1 and InventoryState.RESOURCES[game.pad.cursor]=="rubber","Mouse selects Resources and scrolls to the final row")
	var before: Dictionary = game.bag.stock.duplicate()
	mouse(spot("key","R"),MOUSE_BUTTON_LEFT)
	check(game.bag.stock==before and game.pad.receipt=="None to drop","Mouse cannot spend an empty resource")
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_LEFT_STICK)
	check(game.bag.count("metal_scrap")==before.metal_scrap-1 and game.pad.receipt=="Dropped 1 Metal Scrap","L3 drops one selected resource in Resources")
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_DPAD_DOWN)
	game.hp -= 4
	joy(JOY_BUTTON_A)
	check(game.bag.count("food")==before.food-1 and "+4 HP" in game.pad.receipt,"A eats the selected supply in Resources")
	joy(JOY_BUTTON_B)
	Prefs.options.contrast = 0


func scrap_and_save() -> void:
	var start: Vector3 = game.player.position
	var batch := ["toolbox","supply_crate"]
	for id in batch:
		game.player.position = game.pad.bodies[id].position+Vector3.UP*.4
		check(game.pad.collect(id),"Collect "+id+" through the existing pickup verb")
	game.player.position = start
	var before: Dictionary = game.bag.stock.duplicate()
	key(KEY_F5)
	key(KEY_I)
	for step in game.convoy.profile.job+1:
		key(KEY_UP)
	var preview: Dictionary = PadPages.build(game,"pad",game.pad.cursor).detail
	var metal: int = 43+game.progress.bonus("metal")
	check(metal>43 and preview.stats.size()==6 and ["Metal","+%d" % metal] in preview.stats and ["Water","+5"] in preview.stats,"Preview both pickups with the Settlers bonus once")
	var fill: int = game.bag.limit("water")-game.bag.count("water")-2
	game.bag.exchange({"water":fill})
	var full: Dictionary = game.bag.stock.duplicate()
	key(KEY_X)
	check(game.pad.junk==batch and game.bag.stock==full and "3 more water" in game.pad.receipt,"A partial stack reports its shortfall and keeps the entire batch")
	game.bag.exchange({"water":-fill})
	key(KEY_X)
	check(game.pad.junk.is_empty() and game.pad.cursor==game.pad.row_count()-1,"Scrap all returns the cursor to a live row")
	check(game.bag.count("metal_scrap")==before.metal_scrap+metal and game.bag.count("water")==before.water+5,"Scrapped amounts match the preview")
	key(KEY_I)
	key(KEY_F9)
	check(game.bag.stock==before and game.pad.junk==batch and not game.pad.bodies.toolbox.visible and not game.pad.bodies.supply_crate.visible,"F5 and F9 restore pending pickups and all inventory counts")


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
		await tube_layout()
		await touch_route()
	else:
		await desktop_route()
	scrap_and_save()
	for kind in ["AudioStreamPlayer","AudioStreamPlayer2D","AudioStreamPlayer3D"]:
		for n in current_scene.find_children("*",kind,true,false):
			n.stop()
			n.stream = null
	await create_timer(.2,true,false,true).timeout
	print("WRIST_INVENTORY ",passed,"/",failed)
	quit(2 if failed else 0)
