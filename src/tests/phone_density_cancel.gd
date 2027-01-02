extends "res://tests/touch_words.gd"

# Source-only simulated density on genuine title/desk and viewport input.
# Run in fresh XDG with FIRST_WATCH/FRONT/TOUCH=1 and
# LONESTAR_NATIVE_DESK_LOGICAL_WINDOW=1; append -- --portrait to repeat.
const Desk = preload("res://beta/desk_touch_geometry.gd")
const DPI := 416
const THUMB := 43.9

func finish_density() -> void:
	Handset.pretend_dpi = 0
	print("PHONE_DENSITY_CANCEL passed=",passed," failed=",failed)
	if failed:
		quit(1)
	else:
		quit(0)


func run() -> void:
	if "--desktop" in OS.get_cmdline_user_args():
		await desktop_density()
		return
	var dimensions := Vector2i(1080,2340) if "--portrait" in OS.get_cmdline_user_args() else Vector2i(2340,1080)
	root.size = dimensions
	Handset.pretend_dpi = DPI
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		Handset.pretend_dpi = 0
		quit(2)
		return
	await scene_changed
	var beta = current_scene
	for i in 4:
		await process_frame
	var title = beta.startup.title
	if not check(not FileAccess.file_exists(ConvoyState.SLOT),"fresh simulated-density save slot") or not check(title.compact_layout and title.visible and root.size==dimensions,"density selects genuine compact title"):
		finish_density()
		return
	var density := Handset.density(root)
	var metric := Desk.window_metrics(beta.menu)
	var pixels := Vector2(dimensions)
	# Coverage/error are physical window pixels; pixels/scale are density units.
	if not check(absf(density-float(DPI)/160.)<0.0001 and (metric.pixels*density-pixels).length()<0.01 and metric.valid and metric.compact,"physical-to-density conversion exact"):
		finish_density()
		return
	check((beta.menu.size*metric.scale*density-metric.coverage).length()<0.01 and metric.error.x<=1. and metric.error.y<=1.,"desk coverage retains physical pixel units")
	var rows: Array = Desk.layout(metric.pixels).rows
	for i in rows.size():
		var r: Rect2 = rows[i]
		var local: Vector2 = r.get_center()/metric.scale
		var at: Vector2 = beta.menu.get_global_transform_with_canvas()*local
		check(r.size.x>=THUMB and r.size.y>=THUMB and Desk.pointer_row(beta.menu,at,false)==i,"desk density draw/hit parity row "+str(i))
	# The same source title and actual gesture controls from reviewed #224.
	var to_screen: Transform2D = root.get_screen_transform()*title.get_global_transform_with_canvas()
	for id in title.targets:
		var r: Rect2 = title.targets[id]
		check((to_screen*r).size.y/density>=THUMB,"density thumb title "+str(id))
	if not check(title.targets.has("new"),"genuine new target available"):
		finish_density()
		return
	tap(title.get_global_transform_with_canvas()*title.targets["new"].get_center())
	for i in 600:
		if title.loading:
			break
		await process_frame
	for i in 3:
		title.queue_redraw()
		await process_frame
	if not check(title.loading==beta.menu and title.targets.has("cancel_loading"),"genuine density loading title has Cancel"):
		finish_density()
		return
	to_screen = root.get_screen_transform()*title.get_global_transform_with_canvas()
	var cancel: Rect2 = title.targets["cancel_loading"]
	if not check((to_screen*cancel).size.x/density>=THUMB and (to_screen*cancel).size.y/density>=THUMB,"Cancel is thumb-sized in density units") or not cancel_gesture_controls(beta,title):
		finish_density()
		return
	for i in 20000:
		if title.loading==null and not beta.menu.loading:
			break
		await process_frame
	check(title.visible and title.loading==null and not beta.menu.loading and not beta.menu.returning and not beta.menu.running and beta.startup.pending.is_empty(),"density Cancel returns to selectable title")
	check(not is_instance_valid(beta.game) or beta.game.watch==null,"density Cancel never starts First Watch")
	check(not FileAccess.file_exists(ConvoyState.SLOT),"density Cancel never creates checkpoint")
	finish_density()

# Unforced native desktop: no TOUCH flag and no pretend DPI. Real
# legacy full title/desk layout and keyboard Cancel remain unchanged.
func desktop_key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)
		await process_frame


func desktop_size(beta, title, dimensions: Vector2i) -> bool:
	root.size=dimensions
	for i in 4:
		await process_frame
	var metric := Desk.window_metrics(beta.menu)
	if not check(root.size==dimensions and Handset.pretend_dpi==0 and Handset.density(root)==1. and Handset.units(root)==Vector2(dimensions) and not title.fingers() and not title.compact_layout and metric.valid and not metric.compact,"unforced native desktop keeps density1 and full layout "+str(dimensions)):
		return false
	if not check((metric.pixels-Vector2(dimensions)).length()<=1. and (beta.menu.size*metric.scale-metric.coverage).length()<=.01 and metric.error.x<=1. and metric.error.y<=1.,"desktop coverage, scale and actual pixels unchanged"):
		return false
	if not title.visible:
		return true
	for id in title.targets:
		var r: Rect2=title.targets[id]
		if not check(title.hit(r.get_center())==id and Rect2(Vector2.ZERO,title.size).encloses(r),"desktop title actual draw/hit "+str(id)):
			return false
	return true


func desktop_density() -> void:
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not check(not OS.has_feature("mobile") and not OS.has_feature("web") and OS.get_environment("LONESTAR_TOUCH").is_empty() and OS.get_environment("LONESTAR_NATIVE_DESK_LOGICAL_WINDOW")=="1" and Handset.pretend_dpi==0 and not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/") and not FileAccess.file_exists(ConvoyState.SLOT),"unforced fresh desktop profile; no simulated DPI/touch"):
		finish_density()
		return
	root.size=Vector2i(1280,800)
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	var beta=current_scene
	for i in 4:
		await process_frame
	var title=beta.startup.title
	for dimensions in [Vector2i(1280,800),Vector2i(1920,1080)]:
		if not await desktop_size(beta,title,dimensions):
			finish_density()
			return
	for i in title.links.size():
		if title.cursor=="travel":
			break
		await desktop_key(KEY_DOWN)
	if not check(title.cursor=="travel","desktop real title keyboard Travel"):
		finish_density()
		return
	await desktop_key(KEY_ENTER)
	for i in 4:
		await process_frame
	var desk=beta.menu
	if not check(desk.opened and desk.exploring and not desk.loading and not desk.running and not title.visible,"desktop actual Travel opens full desk"):
		finish_density()
		return
	for dimensions in [Vector2i(1280,800),Vector2i(1920,1080)]:
		if not await desktop_size(beta,title,dimensions):
			finish_density()
			return
		var ratio: float=desk.ratio()
		var offset: Vector2=(desk.size-Vector2(1280,720)*ratio)*.5
		var transform: Transform2D=desk.get_global_transform_with_canvas()
		for row in desk.STOPS.size():
			var point:=transform*(offset+Vector2(211.,254.+49.*row+22.5)*ratio)
			if not check(desk.pointer_row(point)==row,"desktop existing full desk row draw/hit "+str(row)):
				finish_density()
				return
	await desktop_key(KEY_ESCAPE)
	for i in 4:
		await process_frame
	if not check(title.visible and not desk.opened and not desk.loading and not is_instance_valid(beta.game),"desktop existing Escape returns title without creating a game"):
		finish_density()
		return
	for i in title.links.size():
		if title.cursor=="new":
			break
		await desktop_key(KEY_DOWN)
	if not check(title.cursor=="new","desktop actual New game selected"):
		finish_density()
		return
	await desktop_key(KEY_ENTER)
	for i in 600:
		if title.loading:
			break
		await process_frame
	for i in 3:
		title.queue_redraw()
		await process_frame
	if not check(title.visible and title.loading==desk and desk.loading and not desk.cancelled and not desk.returning and not title.targets.has("cancel_loading") and not title.fingers(),"desktop actual legacy keyboard-only Cancel"):
		finish_density()
		return
	await desktop_key(KEY_ESCAPE)
	for i in 20000:
		if title.loading==null and not desk.loading:
			break
		await process_frame
	check(title.visible and title.loading==null and not desk.loading and not desk.returning and not desk.running and beta.startup.pending.is_empty(),"desktop keyboard Escape cancels actual loading")
	check(not is_instance_valid(beta.game) or beta.game.watch==null,"desktop canceled load never creates Watch")
	check(not FileAccess.file_exists(ConvoyState.SLOT) and Handset.pretend_dpi==0 and Handset.density(root)==1.,"desktop no checkpoint and real density1 retained")
	finish_density()
