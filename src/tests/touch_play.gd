extends SceneTree
# Use a fresh XDG_DATA_HOME with LONESTAR_FRONT=1 LONESTAR_TOUCH=1
# LONESTAR_NATIVE_DESK_LOGICAL_WINDOW=1. Run with LONESTAR_FIRST_WATCH=1 and 0.
# godot --headless --path src --fixed-fps 60 -s res://tests/touch_play.gd
# Append -- --touch-travel with First Watch enabled to test free travel.
const Layout = preload("res://gameplay/thumbs_portrait_layout.gd")
const Desk = preload("res://beta/desk_touch_geometry.gd")
const Driver = preload("res://tests/touch_drive.gd")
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
	# Both edges can arrive before even one physics tick.
	touch(id,at,true)
	touch(id,at,false,cancel)


func drag(id: int, at: Vector2, delta: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = at+delta
	e.relative = delta
	root.push_input(e,true)


func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e,true)


func ticks(n := 3) -> void:
	for i in n:
		await physics_frame


func pad(id: String) -> Vector2:
	for item in t.pads:
		if item.id==id:
			return t.get_global_transform_with_canvas()*item.at
	check(false,"missing live pad "+id)
	return Vector2.INF


func panel(view, id: String) -> void:
	await ticks()
	if check(view.visible and view.targets.has(id),"live "+id+" touch target"):
		tap(0,view.get_global_transform_with_canvas()*view.targets[id].get_center())


func run() -> void:
	if FileAccess.file_exists(ConvoyState.SLOT) or FileAccess.file_exists("user://relief.v1.json") or FileAccess.file_exists("user://settings.cfg"):
		print("Use a fresh isolated profile")
		quit(2)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(480,320)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	beta = current_scene
	await ticks()
	var free := "--touch-travel" in OS.get_cmdline_user_args()
	if free:
		if not check(beta.startup!=null,"First Watch free travel title") or not await Driver.free_travel(self):
			quit(1)
			return
	elif beta.startup:
		await panel(beta.startup.title,"new")
	elif not await Driver.retry_title(self):
		quit(1)
		return
	for i in 6000:
		if is_instance_valid(beta.game) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not check(is_instance_valid(game) and game.front and game.front.thumbs,"actual hosted mobile session"):
		quit(1)
		return
	t = game.front.thumbs
	if free:
		check(beta.menu.running and not beta.menu.opened,"touch travel closes the desk on arrival")
	elif beta.startup:
		if not check(game.watch and game.watch.opening.phase=="treatment","New game reaches treatment"):
			quit(1)
			return
		await panel(game.watch.sub,"advance")
		await panel(game.watch.sub,"advance")
		await ticks(130)
	else:
		for page in 4:
			await ticks(30)
			check(game.news.reading() and game.news.page==page,"stock opening page "+str(page))
			if page==0:
				touch(5,t.size*.5,true)
				tap(6,t.size*.5)
				touch(5,t.size*.5,false,true)
				check(game.news.page==0,"foreign and canceled taps leave the story page in place")
			tap(0,t.size*.5)
	await ticks(12)
	if check(not paused and t.mode=="walk" and t.size==Vector2(480,320),"short landscape walk"):
		await movement()
		if game.watch:
			await first_watch()
		elif not free:
			await combat()
			await travel()
			if not paused:
				await Driver.run(self)
	print("TOUCH_PLAY watch=",beta.startup!=null," travel=",free," passed=",passed," failed=",failed)
	if failed:
		quit(1)
	else:
		await beta.shutdown()


func movement() -> void:
	var start: Vector3 = game.player.position
	var stick := Layout.stick_center(t.size)
	var look := t.size*Vector2(.66,.32)
	var y: float = game.player.rotation.y
	touch(3,stick,true)
	drag(3,stick,Vector2.UP*Layout.stick_radius(t.size)*.17)
	check(t.axis.length()>0 and t.axis.length()<.05,"fine movement just outside dead zone")
	drag(3,stick,Vector2.UP*Layout.stick_radius(t.size)*.6)
	touch(7,look,true)
	drag(7,look,Vector2(24,0))
	await ticks(7)
	check(game.player.position.distance_to(start)>.05 and absf(angle_difference(y,game.player.rotation.y))>.08,"move and look together")
	touch(7,pad("fire"),true)
	check(t.gaze==7 and not t.held.has(7),"duplicate finger cannot become FIRE")
	touch(7,look,false,true)
	drag(3,stick,Vector2.UP*Layout.stick_radius(t.size)*1.45)
	await ticks()
	check(t.gaze<0 and t.stick==3 and game.player.sprinting,"look cancellation leaves sprint")
	touch(7,look,true)
	touch(3,stick,false)
	await ticks()
	check(t.gaze==7 and game.player.direction.is_zero_approx() and not game.player.sprinting,"stick release leaves only gaze")
	drag(7,look,Vector2(-24,0))
	touch(7,look,false)
	touch(3,stick,true)
	drag(3,stick,Vector2.LEFT*20)
	touch(7,look,true)
	root.size = Vector2i(640,360)
	await ticks()
	y = game.player.rotation.y
	drag(7,look,Vector2.RIGHT*20)
	check(t.stick<0 and t.gaze<0 and t.axis.is_zero_approx() and is_equal_approx(y,game.player.rotation.y),"resize rejects stale drag")
	root.size = Vector2i(480,320)
	await ticks()


func first_watch() -> void:
	var n: int = game.rounds
	tap(4,pad("aim"))
	touch(2,pad("fire"),true)
	await ticks(16)
	check(not t.fire and not t.aim and game.rounds==n,"holstered controls cannot latch")
	touch(2,pad("fire"),false)
	tap(1,pad("Escape"))
	var menu = game.watch.pause
	await panel(menu,"settings")
	await panel(menu.options,"page1")
	await panel(menu.options,"+sensitivity")
	await panel(menu.options,"back")
	await panel(menu,"resume")
	await ticks()
	var look := t.size*Vector2(.66,.32)
	var y: float = game.player.rotation.y
	touch(3,look,true)
	drag(3,look,Vector2(48,0))
	var turn := absf(angle_difference(y,game.player.rotation.y))
	check(GameSettings.sensitivity>1 and absf(turn-.25*GameSettings.sensitivity)<.001,"First Watch sensitivity reaches right drag")
	drag(3,look,Vector2(-48,0))
	touch(3,look,false)
	var stick := Layout.stick_center(t.size)
	touch(2,stick,true)
	drag(2,stick,Vector2.UP*Layout.stick_radius(t.size))
	for i in 55:
		if t.walk_focus=="Talk to Mara":
			break
		await physics_frame
	touch(2,stick,false)
	await ticks(10)
	if not check(t.walk_focus=="Talk to Mara","walk to the real Mara interaction"):
		return
	var use := pad("E")
	tap(3,use,true)
	await ticks()
	if not check(not paused and not game.watch.busy(),"canceled USE leaves dialogue closed"):
		return
	touch(3,use,true)
	drag(3,use,Vector2.LEFT*80)
	touch(3,use,false)
	check(not paused,"returning to USE after drag-off cannot confirm")
	tap(3,use)
	check(paused and game.watch.opening.phase=="report","valid USE starts Mara's report")


func combat() -> void:
	var aim := pad("aim")
	var fire := pad("fire")
	var look := t.size*Vector2(.66,.32)
	var n: int = game.rounds
	tap(4,aim,true)
	await ticks()
	check(not t.aim and not game.armory.aiming,"canceled AIM does not toggle")
	tap(4,aim)
	await ticks()
	check(t.aim and game.armory.aiming,"AIM tap engages sights")
	tap(4,aim)
	tap(2,fire,true)
	await ticks()
	check(game.rounds==n,"canceled quick FIRE spends nothing")
	tap(2,fire)
	await ticks(24)
	check(game.rounds==n-1,"sub-tick FIRE tap spends exactly one round")
	n = game.rounds
	touch(1,look,true)
	touch(2,fire,true)
	var y: float = game.player.rotation.y
	drag(2,fire,Vector2(16,0))
	check(is_equal_approx(y,game.player.rotation.y),"dedicated look finger owns camera while firing")
	tap(8,fire)
	await ticks(18)
	check(t.fire and game.rounds<=n-2,"foreign FIRE release leaves original repeat running")
	touch(1,look,false)
	y = game.player.rotation.y
	drag(2,fire,Vector2(16,0))
	check(absf(angle_difference(y,game.player.rotation.y))>.02,"FIRE drag steers without a look finger")
	touch(2,fire,false,true)
	n = game.rounds
	await ticks(30)
	check(not t.fire and game.rounds==n,"canceled repeat stays stopped")
	touch(1,look,true)
	touch(2,fire,true)
	t.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await ticks(20)
	check(t.held.is_empty() and t.gaze<0 and not t.fire and game.rounds==n,"focus loss clears pending shot and owners")
	key(KEY_F5)
	if check(game.message=="Saved","ordinary save before buffered shot"):
		var before: int = game.bag.get_instance_id()
		tap(4,aim)
		touch(1,look,true)
		tap(2,fire)
		key(KEY_F9)
		await ticks(10)
		check(game.bag.get_instance_id()!=before and game.rounds==n,"a rapid tap cannot fire into a restored save")
		check(t.gaze<0 and not t.aim and not game.armory.aiming,"restoring also clears gaze and sights")


func travel() -> void:
	var stick := Layout.stick_center(t.size)
	touch(1,stick,true)
	drag(1,stick,Vector2.LEFT*20)
	key(KEY_F1)
	await ticks()
	var resume: Vector2 = Desk.layout(t.size).resume.get_center()
	check(t.mode=="travel_desk" and t.stick<0 and beta.menu.opened,"travel takes ownership from held stick")
	tap(2,resume,true)
	check(beta.menu.opened,"canceled travel Resume keeps desk open")
	tap(2,resume)
	await ticks()
	check(not paused and not beta.menu.opened and t.mode=="walk","touch Resume returns control to the player")
