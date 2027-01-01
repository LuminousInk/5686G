extends SceneTree
# A phone player can look at the travel desk and come back to the title.
# Use a fresh XDG_DATA_HOME with LONESTAR_FRONT=1 LONESTAR_TOUCH=1
# LONESTAR_FIRST_WATCH=1 LONESTAR_NATIVE_DESK_LOGICAL_WINDOW=1.
# godot --headless --path src --fixed-fps 60 -s res://tests/phone_travel_desk.gd
const Desk = preload("res://beta/desk_touch_geometry.gd")
const KEYS := ["Press ","ESC","Esc","F1","F9","WASD","ENTER"]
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


func tap(at: Vector2, cancel := false) -> void:
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = at
		e.pressed = down
		e.canceled = cancel and not down
		root.push_input(e,true)


func frames(n := 4) -> void:
	for i in n:
		await process_frame


func to_desk() -> void:
	var title = beta.startup.title
	tap(title.get_global_transform_with_canvas()*title.targets.travel.get_center())
	await frames()


func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(640,360)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	beta = current_scene
	await frames()
	var desk = beta.menu
	for size in [Vector2i(640,360),Vector2i(360,640),Vector2i(1280,720)]:
		root.size = size
		await frames()
		await to_desk()
		check(desk.opened and not beta.startup.title.visible,"desk opens at "+str(size))
		var back: Vector2 = Desk.layout(desk.size).resume.get_center() if Desk.compact(Vector2(size)) else Vector2(110,605)
		check(desk.pointer_row(back)==-1,"Back is where the finger lands at "+str(size))
		tap(back,true)
		await frames()
		check(desk.opened,"canceled Back keeps the desk at "+str(size))
		tap(back)
		await frames()
		check(beta.startup.title.visible and not desk.opened and not desk.loading,"Back returns to the title at "+str(size))
		if desk.opened:
			beta.startup.home()
			await frames()
	await to_desk()
	for i in desk.STOPS.size():
		desk.choose(i)
		var words: String = (desk.tip() if desk.has_method("tip") else desk.STOPS[i][5])+" "+desk.hint
		check(not KEYS.any(func(k): return k in words),"stop %d names no keys: %s" % [i,words])
	check(not quit_on_go_back,"Android Back does not close the app by itself")
	beta.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames()
	check(beta.startup.title.visible and not desk.opened,"Android Back returns to the title")
	print("PHONE_TRAVEL_DESK passed=",passed," failed=",failed)
	quit(1 if failed else 0)
