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
	await frames(40)
	print("FIRST renderer=%s base frame %.0f ms" % [RenderingServer.get_current_rendering_method(),middle(await frames(15))])
	var ahead := func(far: float) -> Vector3: return game.player.position-game.player.global_basis.z*far+Vector3.UP*.1
	await event("a shot",func(): click(true); await physics_frame; click(false),func(): await create_timer(.5).timeout)
	var made := []
	for id in game.enemies:
		await event("enemy "+id,func():
			var body = game.spawn_enemy(id,ahead.call(7.0))
			body.process_mode = Node.PROCESS_MODE_DISABLED
			made.append(body),func():
			for body in made:
				game.targets.erase(body)
				body.queue_free()
			made.clear())
	await event("enemy hit and killed",func():
		var body = game.spawn_enemy("raider",ahead.call(6.0))
		await physics_frame
		game.hurt(body,9999),func(): await create_timer(1).timeout)
	await event("field pad",func(): game.pad.open(0),func(): game.pad.open(0) if game.pad.tab<0 else key(KEY_TAB))
	await event("yard map",func(): game.overview.toggle(),func(): game.overview.toggle())
	await event("headlamp",func(): key(KEY_F),func(): key(KEY_F))
	await event("plot dust",func(): VfxParts.work_dust(game,ahead.call(5.0),Vector3(2,0,2)))
	await event("Texas map",func(): game.corridor.atlas.toggle(),func(): game.corridor.atlas.toggle())
	game.player.position = game.car.position+Vector3(2.4,.1,0)
	await event("driving view",func(): game.car.enter_vehicle(),func(): game.car.exit_vehicle(); await create_timer(.5).timeout)
	print("FIRST end")
	quit()
