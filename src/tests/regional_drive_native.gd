extends "res://tests/vehicle_first_watch.gd"

# Road index, baked start and distance in metres. One set-down per
# approach. The original chassis, streaming, wheels and ground remain live.
const RUNS := [
	[2,5.,130.], [0,5870.,340.], [0,12900.,340.], [1,600.,370.],
	[5,510.,350.], [6,1050.,350.], [7,610.,360.], [8,950.,350.]
]


func traverse(lane, start: float, length: float) -> bool:
	var world = game.corridor
	var curve: Curve3D = lane.curve
	var point := curve.sample_baked(start)
	var dir := point.direction_to(curve.sample_baked(start+4))
	var at: Vector3 = world.position+lane.drape(point)
	car.global_transform = Transform3D(Basis(Vector3.UP,atan2(dir.x,dir.z)),at+Vector3.UP*.6)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.settle()
	car.drive(Vector2.ZERO,true)
	world.refresh(car.position)
	world.terrain.collision_target = car
	for i in 40:
		await physics_frame
	var worst := 0.
	var hull: int = car.hp
	for tick in 2400:
		var p: Vector3 = (car.position-world.position)*Vector3(1,0,1)
		var along := curve.get_closest_offset(p)
		worst = maxf(worst,p.distance_to(curve.sample_baked(along)))
		if not p.is_finite() or worst>lane.half-1. or car.hp!=hull or not car.driving:
			return check(false,"drive %s at %s cross-track %.2f hull %s -> %s" % [lane.name,p,worst,hull,car.hp])
		if along>=start+length:
			print("REGIONAL_DRIVE ",lane.name," start=",start," metres=",along-start," cross_track=",worst," hull=",hull)
			return true
		var look: Vector3 = car.to_local(world.position+curve.sample_baked(along+14.))
		var steer := clampf(atan2(look.x,look.z)*2.2,-1.,1.)
		car.drive(Vector2(steer,clampf((18.-car.pace())*.3,-.6,.9)))
		await physics_frame
	return check(false,"stalled on "+str(lane.name))


# Inherit the stock campaign's New, registration and repair path. Use
# the actual Drive prompt before handing the pedals to the road probe.
func drive() -> void:
	var start: Vector3 = car.global_position
	var nose: Vector3 = car.global_basis.z
	game.player.global_position = start-nose*5.0+Vector3.UP*.03
	game.player.velocity = Vector3.ZERO
	face(start-nose*2.45+Vector3.UP)
	await ticks(4)
	await tap(KEY_E)
	if not check(car.driving,"board the repaired truck"):
		return
	await ticks(38)
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for row in RUNS:
		if not await traverse(game.corridor.roads[row[0]],row[1],row[2]):
			return
	car.drive(Vector2.ZERO,true)
	print("REGIONAL_DRIVE_PASS")
