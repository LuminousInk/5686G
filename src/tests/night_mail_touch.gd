extends SceneTree
# A phone player opens, pages and closes a real Night Mail box by touch alone.
# Use a fresh XDG_DATA_HOME with LONESTAR_FRONT=1 LONESTAR_TOUCH=1
# LONESTAR_FIRST_WATCH=1 LONESTAR_NATIVE_DESK_LOGICAL_WINDOW=1.
# godot --headless --path src --fixed-fps 60 -s res://tests/night_mail_touch.gd
const Desk = preload("res://beta/desk_touch_geometry.gd")
const MISSION := 2
var beta
var game
var t: Thumbs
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


func touch(id: int, at: Vector2, down: bool, cancel := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = at
	e.pressed = down
	e.canceled = cancel
	root.push_input(e,true)


func tap(id: int, at: Vector2, cancel := false) -> void:
	touch(id,at,true)
	touch(id,at,false,cancel)


func ticks(n := 4) -> void:
	for i in n:
		await physics_frame
		await process_frame


func pad(id: String) -> Dictionary:
	for item in t.pads:
		if item.id==id:
			return {"text":item.text,"at":t.get_global_transform_with_canvas()*item.at}
	return {}


# The ledger's own rectangles, or nothing where it has no touch controls.
func button(i: int) -> Vector2:
	var ledger: Control = beta.mail.ledger
	var nav: Array = ledger.get_script().get_script_constant_map().get("NAV",[])
	if nav.is_empty():
		return Vector2.INF
	var k := minf(ledger.size.x/1280,ledger.size.y/720)
	return ledger.get_global_transform_with_canvas()*(nav[i].get_center()*k+(ledger.size-Vector2(1280,720)*k)*.5)


func face(box: Node3D) -> void:
	game.player.position = box.global_position+Vector3.BACK*1.65+Vector3.UP*.1
	await ticks(20)
	game.player.camera.look_at(box.global_position+Vector3.UP*.66)
	await ticks()


func finish() -> void:
	print("NIGHT_MAIL_TOUCH passed=",passed," failed=",failed)
	if failed:
		quit(1)
	else:
		await beta.shutdown()


func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(640,360)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	beta = current_scene
	await ticks()
	var title = beta.startup.title
	tap(0,title.get_global_transform_with_canvas()*title.targets.travel.get_center())
	await ticks()
	check(beta.menu.opened,"touch opens the travel desk")
	tap(0,Desk.layout(beta.menu.size).rows[MISSION].get_center())
	for i in 9000:
		if is_instance_valid(beta.game) and beta.menu.running and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and beta.current==MISSION and game.front and game.front.thumbs,"touch travel reaches the Mission"):
		await finish()
		return
	t = game.front.thumbs
	await ticks(12)
	check(t.mode=="walk" and pad("E").get("text","")!="READ","no READ away from a box")
	await face(beta.mail.boxes.mission)
	check(beta.mail.available()!=null,"standing at the real mail box")
	var read := pad("E")
	if not check(read.get("text","")=="READ","box in view offers a READ pad"):
		await finish()
		return
	var caps: int = game.bag.count("caps")
	tap(1,read.at,true)
	await ticks()
	check(not beta.mail.mail_open,"canceled READ leaves the box shut")
	tap(1,read.at)
	await ticks()
	var ledger = beta.mail.ledger
	check(beta.mail.mail_open and paused and game.bag.count("caps")==caps+10,"READ opens the file and pays once")
	check(t.mode=="mail" and t.pads.is_empty(),"walk controls clear the open file")
	if not check(button(0).is_finite(),"file has touch controls"):
		await finish()
		return
	var page: int = ledger.page
	tap(2,button(1),true)
	check(ledger.page==page,"canceled NEXT stays put")
	touch(2,button(1),true)
	touch(2,Vector2(4,4),false)
	check(ledger.page==page,"dragging off NEXT stays put")
	touch(2,button(1),true)
	tap(3,button(2))
	check(beta.mail.mail_open,"a second finger cannot close the file")
	touch(2,button(1),false)
	check(ledger.page==page+1,"NEXT turns one file")
	tap(2,button(0))
	check(ledger.page==page,"PREVIOUS returns")
	tap(2,button(2))
	await ticks()
	check(not beta.mail.mail_open and not paused and t.mode=="walk","CLOSE returns to walking")
	tap(1,pad("E").at)
	await ticks()
	check(beta.mail.mail_open and game.bag.count("caps")==caps+10,"rereading never pays twice")
	t.key(KEY_ESCAPE)
	await ticks()
	check(not beta.mail.mail_open and not paused and not beta.menu.opened,"Android Back closes the file, not the game")
	await finish()
