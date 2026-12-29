extends SceneTree

# Normal steering, wheel queries, brake and dismount. The initial placement
# is the only position assignment. Arguments pick one lane per fresh launch.
var game
var car
var w
var start := Vector3.ZERO
var path := Curve2D.new()
var hits := 0
var peak := 0.
var distance := 0.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	w = game.corridor
	car = game.car
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	var args := OS.get_cmdline_user_args()
	var lane := args[0] if args else "local"
	var key := "stockyards" if lane.begins_with("yards") else "dealey"
	start = w.sectors.location(key,[0,0,0])
	start.y = 0.
	plan(lane)
	game.player.position = car.position+Vector3.RIGHT*1.66
	if path.point_count<4 or not car.enter_vehicle():
		quit(1)
		return
	w.set_physics_process(false)
	var at := path.get_point_position(0)
	var fwd := path.get_point_position(1)-at
	var aim: Vector3 = w.sectors.location(key,[at.x,.73,at.y])
	w.refresh(aim)
	w.director.update(aim,5.)
	for i in 6000:
		await process_frame
		if not w.cities.busy() and not w.sectors.busy():
			break
	var site = w.sectors.loaded.get(key)
	if not site or not site.has_node("District_"+key) or w.sectors.failed or w.sectors.busy():
		print("Incomplete ",lane," start=",aim-start," loaded=",w.sectors.loaded.keys(),
			" sector_busy=",w.sectors.busy()," cities_busy=",w.cities.busy()," failed=",w.sectors.failed)
		push_error("Missing district")
		quit(1)
		return
	car.position = aim
	car.rotation = Vector3(0,atan2(fwd.x,fwd.y),0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.settle()
	car.crashed.connect(contact)
	var ok := await drive()
	var exit_ok: bool = ok and car.exit_vehicle()
	print("DRIVE ",lane," done=",exit_ok," distance=",distance," worst=",peak," impacts=",hits," hp=",car.hp)
	zone.queue_free()
	await process_frame
	quit(int(not exit_ok))


func plan(lane: String) -> void:
	if lane in ["loop","loop_back","yards","yards_back"]:
		var service := preload("res://archive/metroplex/street.gd").new()
		if lane.begins_with("yards"):
			service.yards()
		else:
			service.station_loop()
		if lane.ends_with("_back"):
			service.path.reverse()
		for p in service.path:
			path.add_point(p)
		service.free()
	elif lane.begins_with("local"):
		var service := preload("res://archive/metroplex/street.gd").new()
		service.line(Vector2(-5.8,-4.43),Vector2(-129.,-4.43))
		service.turn(Vector2(-129.,9.57),14.,-PI*.5,-PI)
		service.line(Vector2(-143.,9.57),Vector2(-143.,66.))
		if lane=="local":
			service.path.reverse()
		for p in service.path:
			path.add_point(p)
		service.free()
	elif lane in ["north","south","spur","return"]:
		var trunk := lane in ["north","south"]
		var points := PackedVector2Array()
		for p: Vector3 in w.roads[0 if trunk else 4].samples:
			var here: Vector3 = p+w.position-start
			# The same route returns to these X coordinates far south of Dallas.
			if absf(here.z)>165. or absf(here.x)>170.:
				continue
			if (trunk and absf(here.z)<161.) or (not trunk and here.x>-155. and here.x<-12.):
				points.append(Vector2(here.x,here.z))
		if lane in ["south","return"]:
			points.reverse()
		for p in points:
			if path.point_count and p.distance_to(path.get_point_position(path.point_count-1))>2.2:
				path.clear_points()
				return
			path.add_point(p)


func contact(energy: float, _dir: Vector3, body: Node) -> void:
	hits += 1
	print("IMPACT ",energy," with ",body," at ",car.position-start)


func drive() -> bool:
	var hp: int = car.hp
	var length := path.get_baked_length()
	for i in 4500:
		await physics_frame
		var relative: Vector3 = car.position-start
		var pos := Vector2(relative.x,relative.z)
		distance = path.get_closest_offset(pos)
		peak = maxf(peak,pos.distance_to(path.sample_baked(distance)))
		if i%480==0:
			print("STATION ",distance," ",relative," pace=",car.pace()," error=",peak)
		if hits or car.hp!=hp or peak>1.25:
			print("Lost clearance ",relative)
			return false
		if distance>=length-4.:
			break
		var off := path.sample_baked(distance+5.)-pos
		var axis := Vector2(car.global_basis.x.x,car.global_basis.x.z)
		var steer := atan(6.7*off.dot(axis)/off.length_squared())/.6
		var pedal := clampf((6.4-car.pace())*.55,-.6,.68)
		car.drive(Vector2(signf(steer)*pow(absf(steer),1./1.35),pedal))
	car.drive(Vector2(0.,-1.))
	for i in 240:
		await physics_frame
		if car.pace()<.97:
			car.drive(Vector2.ZERO,true)
		if car.linear_velocity.length()<.28:
			break
	return distance>=length-4. and car.linear_velocity.length()<.5 and not hits and hp==car.hp
