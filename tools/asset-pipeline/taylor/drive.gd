extends RefCounted

# Only the initial parked pose is supplied. Take the gate road south and
# turn west into Shift Street in the game's actual four-wheel chassis.
const WAYPOINTS := [Vector2(115,57),Vector2(115,70),Vector2(112,73),Vector2(95,73),Vector2(74,73)]
var impacts := 0


func run(game) -> bool:
	var truck = game.car
	var stream = game.corridor.sectors
	var base: Vector2 = stream.centers.wattz
	var start: Vector3 = stream.location("wattz",[115,0,33])
	var foot = truck.space.footing(start,0.)
	if foot==null or not truck.space.open(foot):
		return false
	truck.crashed.connect(func(_severity,_way,_body): impacts += 1)
	truck.transform = foot
	truck.linear_velocity = Vector3.ZERO
	truck.angular_velocity = Vector3.ZERO
	if not truck.enter_vehicle():
		print("TAYLOR could not board at ",truck.position)
		return false
	var hull: int = truck.hp
	var best_speed := 0.
	var current := 0
	var worst := 0.
	for i in 1800:
		await game.get_tree().physics_frame
		var pos := Vector2(truck.position.x,truck.position.z)-base
		var error := minf(absf(pos.x-115.),absf(pos.y-73.))
		worst = maxf(worst,error)
		if error>3.5 or impacts or truck.hp!=hull:
			print("TAYLOR truck left lane at ",pos," impacts=",impacts," hull=",truck.hp)
			return false
		var last := WAYPOINTS.size()-1
		if current<last and pos.distance_to(WAYPOINTS[current])<5.:
			current += 1
		var to: Vector2 = WAYPOINTS[current]-pos
		var aim: Vector3 = truck.global_basis.inverse()*Vector3(to.x,0,to.y)
		var steer := clampf(atan2(aim.x,aim.z)*2.7,-.93,.93)
		var desired := 7. if current==0 or current==3 else 4.5
		if current==last:
			desired = minf(desired,to.length()*.9)
		var speed: float = truck.pace()
		best_speed = maxf(best_speed,speed)
		truck.drive(Vector2(steer,clampf((desired-speed)*.38,-1,.72)))
		if current==last and to.length()<2.4 and truck.linear_velocity.length()<2.4:
			truck.drive(Vector2.ZERO,true)
			var exited: bool = truck.exit_vehicle()
			print("TAYLOR drove to ",pos," peak_mps=",best_speed," lateral_m=",worst,
				" hull=",truck.hp," impacts=",impacts," dismount=",exited)
			return exited
	print("TAYLOR drive timeout at ",truck.position," target=",WAYPOINTS[current])
	return false
