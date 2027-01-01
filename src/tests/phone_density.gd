extends SceneTree
# Real phones report real pixels. Hold the title and travel desk to thumb-sized
# controls at the pixel size and density of actual screens, and desktop to itself.
# Use a fresh XDG_DATA_HOME with LONESTAR_FRONT=1 LONESTAR_TOUCH=1
# LONESTAR_FIRST_WATCH=1 LONESTAR_NATIVE_DESK_LOGICAL_WINDOW=1.
# godot --headless --path src --fixed-fps 60 -s res://tests/phone_density.gd
const Desk = preload("res://beta/desk_touch_geometry.gd")
# Window pixels, dots per inch, and whether the phone layout belongs there.
const SCREENS := [[Vector2i(2340,1080),416,true],[Vector2i(1080,2340),416,true],
	[Vector2i(3120,1440),560,true],[Vector2i(1600,720),280,true],[Vector2i(640,360),0,true],
	[Vector2i(2560,1600),320,false],[Vector2i(1280,720),0,false],[Vector2i(1920,1080),0,false]]
const THUMB := 43.9
var beta
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS " if ok else "FAIL ",label)
	return ok


func tap(at: Vector2) -> void:
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = at
		e.pressed = down
		root.push_input(e,true)


func frames(n := 4) -> void:
	for i in n:
		await process_frame


# How many density units of glass a panel's rectangle really covers.
func glass(view: Control, r: Rect2, density: float) -> Vector2:
	var to_screen := root.get_screen_transform()*view.get_global_transform_with_canvas()
	return (to_screen*r).size/density


func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	beta = current_scene
	await frames()
	var title = beta.startup.title
	for row in SCREENS:
		root.size = row[0]
		Handset.pretend_dpi = row[1]
		# The platform sends a size change; a density change alone does not.
		root.size_changed.emit()
		await frames()
		title.queue_redraw()
		await frames()
		var label := "%dx%d at %d dpi" % [row[0].x,row[0].y,row[1]]
		check(title.compact_layout==row[2],label+" title layout")
		check(Desk.window_metrics(beta.menu).compact==row[2],label+" travel desk layout")
		if row[2]:
			var density := Handset.density(root)
			var small: Array = title.targets.keys().filter(func(id): return glass(title,title.targets[id],density).y<THUMB)
			check(title.targets.has("new") and small.is_empty(),label+" title buttons fit a thumb "+str(small))
			var frame := Desk.window_metrics(beta.menu)
			var rows: Array = Desk.layout(frame.pixels).rows
			check(rows.all(func(r): return r.size.y>=THUMB and r.size.x>=THUMB),label+" travel rows fit a thumb")
	# The pixels a finger lands on must still find the control drawn there.
	root.size = SCREENS[0][0]
	Handset.pretend_dpi = SCREENS[0][1]
	root.size_changed.emit()
	await frames()
	tap(title.get_global_transform_with_canvas()*title.targets.travel.get_center())
	await frames()
	check(beta.menu.opened,"S25 touch opens the travel desk")
	var metrics := Desk.window_metrics(beta.menu)
	var at: Vector2 = Desk.layout(metrics.pixels).rows[4].get_center()/metrics.scale
	tap(beta.menu.get_global_transform_with_canvas()*at)
	check(beta.menu.loading and beta.menu.selected==4,"S25 touch picks the row under the finger")
	print("PHONE_DENSITY passed=",passed," failed=",failed)
	quit(1 if failed else 0)
