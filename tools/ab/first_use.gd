extends SceneTree
# How long is the frame that shows something for the first time, next to showing it again? Measures only.
var game
var zone


func _initialize() -> void:
	run.call_deferred()


func frames(n: int) -> Array:
	var times := []
	for i in n:
		var from := Time.get_ticks_usec()
		await process_frame
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec()-from)/1000.0)
	return times


func middle(times: Array) -> float:
	var t := times.duplicate()
	t.sort()
	return t[t.size()/2]


func once(act: Callable, undo: Callable) -> float:
	var still := middle(await frames(9))
	await act.call()
	var worst: float = (await frames(14)).max()
	await undo.call()
	await frames(6)
	return worst-still


func event(name: String, act: Callable, undo := Callable(self,"nothing")) -> void:
	var first := await once(act,undo)
	var again := minf(await once(act,undo),await once(act,undo))
	print("FIRST %-26s first +%.0f ms, again +%.0f ms, extra %.0f" % [name,first,again,first-again])


func nothing() -> void:
	pass


func click(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()


func run() -> void:
	root.disable_3d = true
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for i in 30:
		await physics_frame
	if game.front:
		game.front.show_state("")
	game.news.pages = []
	paused = false
	game.story.mark("raid_prologue")
	game.player.position = Vector3(0,.1,10)
	game.player.rotation.y = 0
	if OS.get_environment("FIRST_WARM")=="1":
		paused = true
		var from := Time.get_ticks_msec()
		var steps := []
		var mark := func(): steps.append(Time.get_ticks_msec()-from)
		RenderingServer.frame_post_draw.connect(mark)
		var drawn: int = await load("res://beta/first_frames.gd").warm(game)
		print("FIRST loading page held %d ms longer, %d frames" % [Time.get_ticks_msec()-from,drawn])
		RenderingServer.frame_post_draw.disconnect(mark)
		print("FIRST loading frames done at ",steps)
		paused = false
	root.disable_3d = false
	var opening := await frames(12)
	print("FIRST warm=%s first seconds in play: longest %.0f ms, total %.0f ms" % [OS.get_environment("FIRST_WARM"),opening.max(),opening.reduce(func(a,b): return a+b)])
	await frames(40)
	print("FIRST renderer=%s base frame %.0f ms" % [RenderingServer.get_current_rendering_method(),middle(await frames(15))])
	var env: Environment = zone.lighting.env
	var sun: DirectionalLight3D = zone.lighting.sun
	match OS.get_environment("FIRST_WHAT"):
		"fog": await event("fog off",func(): env.fog_enabled = false,func(): env.fog_enabled = true)
		"fogzero":
			var was := env.fog_density
			await event("fog density 0",func(): env.fog_density = 0,func(): env.fog_density = was)
		"shadowfar": await event("shadow distance",func(): sun.directional_shadow_max_distance = 205,func(): sun.directional_shadow_max_distance = 90)
		"ortho":
			var eye := Camera3D.new()
			zone.add_child(eye)
			eye.projection = Camera3D.PROJECTION_ORTHOGONAL
			eye.size = 128
			eye.position = Vector3(0,80,0)
			eye.rotation.x = -PI/2
			await event("camera overhead",func(): eye.make_current(),func(): game.player.camera.make_current())
		"map": await event("yard map",func(): game.overview.toggle(),func(): game.overview.toggle())
		"lamp": await event("headlamp",func(): key(KEY_F),func(): key(KEY_F))
		"spot":
			var lamp := SpotLight3D.new()
			lamp.spot_range = 20
			game.player.camera.add_child(lamp)
			lamp.visible = false
			await event("plain spot lamp",func(): lamp.visible = true,func(): lamp.visible = false)
		"omni":
			var lamp := OmniLight3D.new()
			lamp.omni_range = 12
			game.player.camera.add_child(lamp)
			lamp.visible = false
			await event("plain omni lamp",func(): lamp.visible = true,func(): lamp.visible = false)
		"shot": await event("a shot",func(): click(true); await physics_frame; click(false),func(): await create_timer(.5).timeout)
		"wheel":
			game.player.position = game.car.position+Vector3(2.4,.1,0)
			await frames(20)
			await event("driving view",func(): game.car.enter_vehicle(),func(): game.car.exit_vehicle(); await create_timer(.5).timeout)
	print("FIRST end")
	quit()
