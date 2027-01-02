extends SceneTree
# Pilar's timed loop through the boneyard, driven by held keys at a few paces. Prints each time.
# LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 godot --headless --path src --fixed-fps 60 -s res://tests/pilar_loop.gd
const PACES := [6.0,9.0,13.0]
const WEST := -14
const NORTH := 0
const WIDE := 104
const DEEP := 100
var game
var car
var down := {}
var grid := AStarGrid2D.new()
var level := {}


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


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func survey() -> void:
	grid.region = Rect2i(WEST,NORTH,WIDE,DEEP)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var space := root.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 1.45
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.exclude = [car.get_rid(),game.player.get_rid()]
	var shut := {}
	for x in range(WEST,WEST+WIDE):
		for z in range(NORTH,NORTH+DEEP):
			var hit: Dictionary = game.ray(Vector3(x,12,z),Vector3(x,-8,z),ask.exclude)
			var id := Vector2i(x,z)
			level[id] = hit.position.y if hit else 99.0
	for id in level:
		var clear: bool = level[id]<3
		for way in [Vector2i.LEFT,Vector2i.UP]:
			if level.has(id+way) and absf(level[id]-level[id+way])>.45:
				clear = false
		if clear:
			ask.transform = Transform3D(Basis(),Vector3(id.x,level[id]+1.85,id.y))
			clear = space.intersect_shape(ask,1).is_empty()
		if not clear:
			shut[id] = true
			grid.set_point_solid(id)
	for id in level:
		if not shut.has(id):
			var tight := 0
			for a in range(-3,4):
				for b in range(-3,4):
					tight += int(shut.has(id+Vector2i(a,b)))
			grid.set_point_weight_scale(id,1.0+tight*.35)
	print("LOOP ground read, %d of %d metres drivable" % [level.size()-shut.size(),level.size()])


func open_near(at: Vector3) -> Vector2i:
	var best := INF
	var found := Vector2i.ZERO
	for id in level:
		if not grid.is_point_solid(id):
			var far := Vector2(at.x-id.x,at.z-id.y).length()
			if far<best:
				best = far
				found = id
	return found


func attempt(pace: float) -> void:
	var sites = game.director.sites
	sites.clear()
	await wait(10)
	if not car.driving:
		game.player.position = car.position+Vector3(2.2,.2,0)
		car.enter_vehicle()
	car.hp = car.max_hull()
	var begin := open_near(Vector3(4,0,38))
	car.position = Vector3(begin.x,level[begin]+.8,begin.y)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await wait(90)
	sites.course()
	var course = sites.live.loop
	var splits := []
	course.passed.connect(func(_i): splits.append(snappedf(course.clock,.1)))
	var ended := ["ran out of road"]
	course.done.connect(func(time): ended[0] = "%.1f s" % time)
	course.failed.connect(func(): ended[0] = "too slow")
	var path := PackedVector2Array()
	var aim := -1
	var still := 0
	var back := 0
	var stuck := 0
	var travelled := 0.0
	var last: Vector3 = car.position
	for i in 60*150:
		if ended[0]!="ran out of road" or not is_instance_valid(course):
			break
		var here: Vector3 = car.position
		travelled += here.distance_to(last)
		last = here
		if aim!=course.next or i%45==0:
			aim = course.next
			path = grid.get_point_path(open_near(here),open_near(course.points[aim]),true)
			# Look past this pole, so the line through it is the line on to the next.
			if aim+1<course.points.size():
				path.append_array(grid.get_point_path(open_near(course.points[aim]),open_near(course.points[aim+1]),true))
		var near := 0
		for n in mini(path.size(),12):
			if path[n].distance_to(Vector2(here.x,here.z))<path[near].distance_to(Vector2(here.x,here.z)):
				near = n
		var target := path[mini(near+5,path.size()-1)] if path.size() else Vector2(course.points[aim].x,course.points[aim].z)
		var off := angle_difference(car.global_rotation.y,atan2(target.x-here.x,target.y-here.z))
		still = still+1 if car.linear_velocity.length()<.6 else 0
		if still>70 and back<=0:
			back = 75
			stuck += 1
			still = 0
		if back>0:
			back -= 1
			hold(KEY_W,false)
			hold(KEY_S,true)
			hold(KEY_A,off<0)
			hold(KEY_D,off>0)
		else:
			var want: float = clampf(pace*(1-absf(off)*.9),3.0,pace)
			hold(KEY_A,off>.05)
			hold(KEY_D,off<-.05)
			hold(KEY_W,car.pace()<want)
			hold(KEY_S,car.pace()>want+2.5)
		await physics_frame
	for code in [KEY_A,KEY_D,KEY_W,KEY_S]:
		hold(code,false)
	print("LOOP held to %.0f m/s | %s | poles at %s | %.0f m driven, backed up %d times, hull %d of %d | truck at %s" % [pace,ended[0],splits,travelled,stuck,car.hp,car.max_hull(),car.position.snapped(Vector3.ONE*.1)])
	sites.clear()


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
	game.player.position = Vector3(30,.5,40)
	await wait(200)
	survey()
	for pace in PACES:
		await attempt(pace)
	print("LOOP end")
	quit()
