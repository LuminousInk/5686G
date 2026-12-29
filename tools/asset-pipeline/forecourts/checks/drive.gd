extends SceneTree

# Follow the access roads under power, without snapping the truck to the
# pavement between samples. Standard +Z chassis. End with a safe dismount.
var game
var world
var bumps := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	world = game.corridor
	for i in 14:
		await physics_frame
	game.car.crashed.connect(func(_severity,_way,body):
		bumps += 1
		print("IMPACT ",body))
	var ok := await drive("wattz",[Vector2(14,27),Vector2(43,20),Vector2(73,9.1),Vector2(91,8)])
	if ok:
		ok = await drive("wattz",[Vector2(74,24),Vector2(90,24),Vector2(103,24)])
	if ok:
		ok = await drive("capitol",[Vector2(15,21),Vector2(15,42),Vector2(15,60)])
	if ok:
		ok = await drive("capitol",[Vector2(13,21.84),Vector2(24,21.84),Vector2(35,22.61)])
	if ok:
		ok = await drive("wattz",[Vector2(36.8,112),Vector2(48,109),Vector2(63,104)])
	if ok:
		ok = await drive("wattz",[Vector2(-70,-43),Vector2(-68,-34.2),Vector2(-50,-33)])
	if ok:
		ok = await drive("capitol",[Vector2(-10,-76),Vector2(-10,-54)])
	print("DRIVE ok=",ok," impacts=",bumps)
	quit(int(not ok or bumps>0))


func drive(id: String, path: Array) -> bool:
	var stream = world.sectors
	var car = game.car
	var p: Vector2 = path[0]
	var start: Vector3 = stream.location(id,[p.x,.23,p.y])
	var end: Vector3 = stream.location(id,[path[1].x,.23,path[1].y])
	var chassis := Transform3D(Basis.looking_at(end-start,Vector3.UP,true),start)
	var origin: Vector2 = stream.centers[id]
	game.player.position = start+chassis.basis.x*2.1
	world.refresh(start)
	for i in 6000:
		if not stream.busy() and not world.cities.busy():
			break
		await process_frame
	if stream.busy() or not stream.loaded.has(id) or not stream.forecourts.has(id):
		return false
	for i in 8:
		await physics_frame
	car.transform = chassis
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	if not car.enter_vehicle():
		print("BOARDING FAILED ",game.player.position," ",car.position)
		return false
	var waypoint := 1
	var hull: int = car.hp
	var speed := 0.
	for i in 1800:
		await physics_frame
		var pos := Vector2(car.position.x,car.position.z)-origin
		var target: Vector2 = path[waypoint]-pos
		var distance := target.length()
		if distance<7 and waypoint<path.size()-1:
			waypoint += 1
		var heading: Vector3 = car.global_basis.inverse()*Vector3(target.x,0,target.y)
		var steering := clampf(atan2(heading.x,heading.z)*2.7,-.85,.85)
		var desired := 7.5 if waypoint<path.size()-1 else minf(6.5,distance*.96)
		var pace: float = car.pace()
		speed = maxf(speed,pace)
		car.drive(Vector2(steering,clampf((desired-pace)*.38,-1,.72)))
		if waypoint==path.size()-1 and pos.distance_to(path[-1])<2.4 and car.linear_velocity.length()<2.4:
			car.drive(Vector2.ZERO,true)
			var left: bool = car.exit_vehicle()
			print("ARRIVAL ",id," at=",pos," peak_mps=",speed," hull=",car.hp," exited=",left)
			return left and car.hp==hull
		if i%180==0:
			print("DRIVING ",id," pos=",pos," speed=",pace)
	return false
