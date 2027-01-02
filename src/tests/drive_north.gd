extends SceneTree
# The road north to Milepost 9, driven several ways in the truck the game gives you, by held keys, mouse and trigger.
# Prints how each ended. It measures difficulty; only a crash of the game itself fails it.
# LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 godot --headless --path src --fixed-fps 60 -s res://tests/drive_north.gd
const STYLES := [
	{"name":"steady 16 m/s, never shoots","pace":16,"shoot":false,"boost":false},
	{"name":"steady 16 m/s, shoots","pace":16,"shoot":true,"boost":false},
	{"name":"foot down, never shoots","pace":99,"shoot":false,"boost":true},
	{"name":"foot down, shoots","pace":99,"shoot":true,"boost":true},
	{"name":"24 m/s, shoots badly","pace":24,"shoot":true,"boost":false,"rate":.6,"wobble":.07}
]
const TRIES := 4
var game
var car
var down := {}


func _initialize() -> void:
	run.call_deferred()


func hold(code: Key, on: bool) -> void:
	if down.get(code,false)==on:
		return
	down[code] = on
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func trigger(on: bool) -> void:
	if down.get("fire",false)==on:
		return
	down.fire = on
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func quarry() -> Node3D:
	var best := INF
	var found: Node3D = null
	for body in game.targets:
		if is_instance_valid(body) and body!=game.dummy and body.visible and not body.is_queued_for_deletion():
			var far: float = body.global_position.distance_to(car.global_position)
			if far<best and far<95:
				best = far
				found = body
	return found


# Swing the view with the mouse, no faster than a hand does.
func aim_at(body: Node3D, rate: float, wobble: float, clock: int) -> float:
	var line: Array = car.view.line()
	var way: Vector3 = (body.global_position+Vector3.UP*1.05-line[0]).normalized()
	var now: Vector3 = line[1]
	var right := angle_difference(atan2(way.x,way.z),atan2(now.x,now.z))+sin(clock*.05)*wobble
	var drop := asin(clampf(now.y,-1,1))-asin(clampf(way.y,-1,1))+cos(clock*.037)*wobble*.5
	var most := 4.5*rate/60
	var e := InputEventMouseMotion.new()
	e.screen_relative = Vector2(clampf(right,-most,most),clampf(drop,-most,most))/.002
	e.relative = e.screen_relative
	root.push_input(e)
	return now.angle_to(way)


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	car = game.car
	await wait(30)
	if game.front:
		game.front.show_state("")
	paused = false
	game.story.mark("raid_prologue")
	game.story.quests["act1_timetable"].stage = "scout"
	game.story.quests["act1_ranch_scout"].stage = "road"
	await wait(30)
	for style in STYLES:
		for n in TRIES:
			seed(100+n)
			await attempt(style,n)
	print("NORTH end")
	quit()


func attempt(style: Dictionary, n: int) -> void:
	var sites = game.director.sites
	sites.clear()
	for body in game.targets.duplicate():
		if is_instance_valid(body) and body!=game.dummy:
			game.targets.erase(body)
			body.queue_free()
	game.story.marks.erase("road_clear")
	game.story.flags.erase("road_clear")
	game.story.quests["act1_ranch_scout"].stage = "road"
	game.hp = game.progress.max_hp()
	car.hp = car.max_hull()
	car.boost.meter = 1.0
	var lane = game.corridor.roads[0]
	var origin: Vector3 = game.corridor.position
	var spot := func(z: float) -> Vector3: return origin+lane.at_north(origin.z-z)
	if not car.driving:
		game.player.position = car.position+Vector3(2.2,.2,0)
		car.enter_vehicle()
	var first: Vector3 = spot.call(-330.0)
	var next: Vector3 = spot.call(-345.0)
	car.position = first+Vector3.UP*.8
	car.rotation = Vector3(0,atan2(next.x-first.x,next.z-first.z),0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await wait(90)
	var ticks := 0
	var fought := -1
	var slowest := 99.0
	var low: int = car.hp
	var left := 3
	for i in 60*200:
		ticks = i
		if car.position.z<-1120 or not car.driving or game.hp<=0 or car.hp<=0:
			break
		var z: float = car.position.z
		var target: Vector3 = spot.call(z-maxf(18,car.pace()*1.1))
		var way: Vector3 = target-car.position
		var off := angle_difference(car.global_rotation.y,atan2(way.x,way.z))
		hold(KEY_A,off>.04)
		hold(KEY_D,off<-.04)
		hold(KEY_W,car.pace()<style.pace)
		hold(KEY_S,car.pace()>style.pace+5)
		var busy: bool = sites.live.has("road")
		if busy:
			left = sites.live.road.left()
			if fought<0:
				fought = i
		elif game.story.has("road_clear"):
			left = 0
		hold(KEY_SHIFT,style.boost and busy and absf(off)<.15)
		var body := quarry() if style.shoot else null
		if body:
			var miss := aim_at(body,style.get("rate",1.0),style.get("wobble",0.0),i)
			trigger(miss<.16 and not car.guns.jammed.roof_mount)
		else:
			trigger(false)
		low = mini(low,car.hp)
		await physics_frame
	for code in [KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT]:
		hold(code,false)
	trigger(false)
	print("NORTH %s | try %d | %s | hull %d of %d | health %d | enemies left %d | %.0f s, met at %.0f s | z=%.0f" % [style.name,n+1,"arrived" if car.position.z<-1120 else "wrecked" if car.hp<=0 or not car.driving else "died" if game.hp<=0 else "ran out of time",car.hp,car.max_hull(),game.hp,left,ticks/60.0,fought/60.0,car.position.z])
	sites.clear()
	await wait(20)
	if game.hp<=0 or game.front and not game.front.state.is_empty():
		await wait(200)
		game.front.retry()
		game.front.show_state("")
		paused = false
		await wait(30)
	if car.hp<=0:
		car.hp = car.max_hull()
