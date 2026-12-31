extends SceneTree
# Stock vehicle page UI only. Native fixture places the player at a real safe
# door for cargo transfer; the on-screen actions run through actual touch input.
# No owner variants, private assets, user saves, or whole-route claim.
var beta:Node
var game
var screen:PadScreen
var out:=""
var assertions:=0

func _initialize()->void:
	run.call_deferred()

func fail(why:String)->void:
	print("VEHICLE_TOUCH_HOLD ",why)
	quit(2)

func check(ok:bool,label:String)->bool:
	if not ok:
		fail(label);return false
	assertions+=1
	print("VEHICLE_TOUCH_PASS ",label)
	return true

func frame()->void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame

func ui_key(code:int)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code;e.physical_keycode=code;e.pressed=down
		root.push_input(e,true)
		await process_frame
	await frame()

func button_point(key:String)->Vector2:
	for spot in screen.spots:
		if spot.get("key","")==key:
			return screen.get_global_transform_with_canvas()*spot.rect.get_center()
	return Vector2.INF

func tap(key:String,index:int)->bool:
	var point:=button_point(key)
	if not point.is_finite():return false
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=index;event.position=point;event.pressed=down
		root.push_input(event,true)
		await process_frame
	await frame()
	return true

func valid_cells(expected:Array)->bool:
	var keys:=Array()
	var cells:Array[Rect2]=[]
	var metrics:Dictionary=preload("res://beta/desk_touch_geometry.gd").window_metrics(screen)
	var physical:Transform2D=screen.get_viewport().get_screen_transform()*screen.get_global_transform_with_canvas()
	var viewport_rect:=Rect2(Vector2.ZERO,metrics.pixels)
	if not metrics.valid:return false
	for spot in screen.spots:
		if not spot.has("key"):continue
		var cell:Rect2=physical*spot.rect
		print("VEHICLE_TOUCH_CELL ",{"key":spot.key,"actual_physical":cell,"scale":metrics.scale})
		if not viewport_rect.encloses(cell) or cell.size.x<44. or cell.size.y<44.:return false
		for r in cells:
			if r.intersects(cell):return false
			if absf(r.position.y-cell.position.y)<.01 and maxf(r.position.x-cell.end.x,cell.position.x-r.end.x)<5.95:return false
			if absf(r.position.x-cell.position.x)<.01 and maxf(r.position.y-cell.end.y,cell.position.y-r.end.y)<5.95:return false
		for other in screen.spots:
			if not other.has("row"):continue
			var r:Rect2=physical*other.rect
			if r.intersects(cell):return false
		cells.append(cell)
		keys.append(spot.key)
	return keys==expected

func choose_visible_row(index:int)->bool:
	for spot in screen.spots:
		if not spot.has("row") or int(spot.row)==game.car.bay.cursor:continue
		var chosen:int=int(spot.row)
		var pack_before:Dictionary=game.bag.stock.duplicate(true)
		var trunk_before:Dictionary=game.car.trunk.stock.duplicate(true)
		var mounts_before:Dictionary=game.car.mounts.duplicate(true)
		var point:Vector2=screen.get_global_transform_with_canvas()*spot.rect.get_center()
		for down in [true,false]:
			var event:=InputEventScreenTouch.new()
			event.index=index;event.position=point;event.pressed=down
			root.push_input(event,true)
			await process_frame
		await frame()
		return game.car.bay.cursor==chosen and game.bag.stock==pack_before and game.car.trunk.stock==trunk_before and game.car.mounts==mounts_before
	return false

func snapshot(name:String)->bool:
	await frame()
	var image:=root.get_texture().get_image()
	return image!=null and not image.is_empty() and image.get_size()==root.size and image.save_png(out.path_join(name+".png"))==OK

func exercise(kind:String,sz:Vector2i,photo:bool)->bool:
	game.car.bay.cursor=0
	game.car.bay.open(kind)
	await frame()
	await frame()
	var original:Array=["Enter","X","R","Esc"] if kind=="mounts" else ["F","G","R","Esc"]
	var expected:Array=["Up","Down"]+original
	var count:int=game.car.mods.size() if kind=="mounts" else game.bag.catalog.size()
	if not check(screen.kind==kind and game.front.thumbs.mode==kind and count>1 and valid_cells(expected),"actual "+kind+" distinct nonoverlapping >=44px touch cells at "+str(sz)):return false
	if not check(await tap("Up",3) and game.car.bay.cursor==count-1,"actual touch Previous wraps "+kind):return false
	if not check(await tap("Down",4) and game.car.bay.cursor==0,"actual touch Next wraps "+kind):return false
	if not check(await tap("Down",5) and game.car.bay.cursor==1,"actual touch selects next catalogue row "+kind):return false
	await ui_key(KEY_UP)
	if not check(game.car.bay.cursor==0,"existing keyboard row control remains "+kind):return false
	# Existing controller dpad is translated by the same actual screen.
	var joy:=InputEventJoypadButton.new()
	joy.button_index=JOY_BUTTON_DPAD_DOWN;joy.pressed=true
	root.push_input(joy,true)
	await frame()
	if not check(game.car.bay.cursor==1,"existing controller dpad row control remains "+kind):return false
	if not check(await choose_visible_row(9),"actual visible catalogue row selects without implicit purchase/transfer "+kind):return false
	if photo and not await snapshot(str(sz.x)+"x"+str(sz.y)+"-"+kind):
		fail("no real postdraw vehicle page frame");return false
	if kind=="trunk":
		var item:="metal_scrap"
		game.car.bay.cursor=game.bag.catalog.keys().find(item)
		game.car.bay.open(kind)
		await frame()
		var pack:int=game.bag.count(item)
		var trunk:int=game.car.trunk.count(item)
		if not check(pack>0 and await tap("F",6) and game.bag.count(item)==pack-1 and game.car.trunk.count(item)==trunk+1,"actual touch Store moves one item"):return false
		if not check(await tap("G",7) and game.bag.count(item)==pack and game.car.trunk.count(item)==trunk,"actual touch Take returns one item"):return false
	Front.touch=false
	var desktop:Array=PadPages.bay(game,kind,game.car.bay.cursor).keys.map(func(k):return k[0])
	Front.touch=true
	await frame()
	if not check(desktop==original,"desktop action labels and keys unchanged "+kind):return false
	if not check(await tap("Esc",8) and game.car.bay.screen.is_empty() and game.modal.is_empty(),"actual touch Leave closes "+kind):return false
	return true

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="gl_compatibility":
		fail("expected actual graphical Compatibility and isolated output");return
	out=args[0]
	print("VEHICLE_TOUCH_RENDERER ",DisplayServer.get_name()," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name())
	if FileAccess.file_exists("user://relief.v1.json") or FileAccess.file_exists("user://built_up.v1.json") or FileAccess.file_exists("user://settings.cfg"):
		fail("not a fresh stock test profile");return
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		fail("stock beta startup");return
	await scene_changed
	beta=current_scene
	await frame()
	if beta.startup!=null or not beta.menu.opened or beta.menu.front_page.rows()[1][1]!="built":
		fail("normal stock Built-up menu absent");return
	await ui_key(KEY_DOWN)
	if beta.menu.front_page.at!=1:
		fail("actual menu selection");return
	await ui_key(KEY_ENTER)
	for i in 1800:
		if is_instance_valid(beta.game) and beta.menu.running and not beta.menu.loading and not beta.menu.opened and not paused:break
		await process_frame
	if not is_instance_valid(beta.game) or not beta.menu.running or beta.menu.loading or beta.menu.opened or paused or not beta.menu.front_page.built:
		fail("actual stock Built-up Boneyard did not launch");return
	game=beta.game
	screen=game.hud.screen
	if not Front.touch or not is_instance_valid(game.front.thumbs) or game.car.driving or game.watch!=null:
		fail("actual stock mobile control fixture unavailable");return
	await physics_frame
	var spot:Vector3=game.car.space.step_out()
	if not spot.is_finite() or spot.distance_to(game.car.position)>4.6:
		fail("actual safe stock truck-side fixture unavailable");return
	game.player.position=spot
	game.player.velocity=Vector3.ZERO
	for i in 6:await physics_frame
	for sz in [Vector2i(320,568),Vector2i(480,320),Vector2i(844,390)]:
		root.size=sz
		for i in 5:await frame()
		if root.size!=sz:
			fail("physical viewport not resized "+str(sz));return
		if not await exercise("mounts",sz,true):return
		if not await exercise("trunk",sz,true):return
	print("VEHICLE_TOUCH_NATIVE_PASS assertions=",assertions," stock_actual_taps=true sizes=320x568,480x320,844x390")
	beta.shutdown()
