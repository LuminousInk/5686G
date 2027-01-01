extends "res://tests/vehicle_dismount.gd"

# Run with --fixed-fps 60 and the First Watch settings in vehicle_first_watch.gd.
# Stage collision shapes only and inspect the active viewport camera.
var active: Camera3D
var path: PhysicsShapeQueryParameters3D


func visible_cab() -> bool:
	var eye := active.global_position
	path.transform = Transform3D(Basis.IDENTITY,eye)
	var roof: Vector3 = car.to_global(Vector3(0,2.2,0))
	return car.get_world_3d().direct_space_state.intersect_shape(path,1).is_empty() and game.ray(roof,eye,path.exclude).is_empty()


func drive() -> void:
	var spot: Vector3 = car.space.step_out()
	if not check(spot.is_finite(),"clear door to test the chase camera"):
		return
	game.player.global_position = spot
	game.player.velocity = Vector3.ZERO
	await ticks(6)
	if not await enter():
		return
	await ticks(35)
	active = root.get_camera_3d()
	path = PhysicsShapeQueryParameters3D.new()
	path.shape = car.view.ball
	path.exclude = car.space.others()
	var original := active.global_position
	check(visible_cab() and active==game.conversation.camera,"unobstructed active chase camera")
	# A low bridge. A horizontal-only cast misses an obstacle that already
	# contains the chase pivot, even though the cab itself is clear.
	for h in [3.36,3.18,2.95]:
		var roof := obstacle(Vector3(0,h,-1.4),Vector3(3,.12,4.))
		await ticks(5)
		var clearance: float = -roof.to_local(active.global_position).y-.06
		check(visible_cab() and clearance>=car.view.ball.radius,
			"chase stays below an overhead obstruction at %.2f m, clearance %.3f m" % [h,clearance])
		await ticks(15)
		check(car.view.reach>3.5,"camera stays behind the cab under a %.2f m bridge" % h)
		var blocked := active.global_position
		roof.queue_free()
		await ticks(2)
		check(active.global_position.distance_to(blocked)<.6,"camera eases back after clearing the bridge")
		await ticks(150)
		check(visible_cab() and original.distance_to(active.global_position)<.08,"normal chase framing recovers")
	# A thin crossbeam starts inside the camera sphere behind the pivot.
	var beam := obstacle(Vector3(0,3.05,-.22),Vector3(3,.7,.08))
	await ticks(5)
	check(visible_cab(),"clear cab sightline while dropping below the crossbeam")
	await ticks(20)
	check(visible_cab() and beam.to_local(active.global_position).y<-.35-car.view.ball.radius,"camera clears thin crossbeam")
	beam.queue_free()
	await ticks(90)
	await tap(KEY_C)
	await ticks(26)
	check(active.global_position.distance_to(car.body.global_transform*TruckView.HOOD)<.02,"hood pose preserved")
	await tap(KEY_C)
	await ticks(30)
	await pass_under_bridge()
	await park()
	check(not car.driving and game.player.camera.current,"hands view back to player")


func pass_under_bridge() -> void:
	var bridge := obstacle(Vector3(0,3.18,3.8),Vector3(4,.12,3.8))
	var last := active.global_position
	var worst := 0.
	var gap := INF
	var under := 0
	var blocked := 0
	var passed := false
	key(KEY_W,true)
	for i in 200:
		await process_frame
		var eye := active.global_position
		var point := bridge.to_local(eye)
		if not visible_cab():
			blocked += 1
		if absf(point.z)<1.9 and absf(point.x)<2:
			under += 1
			gap = minf(gap,-point.y-.06)
		worst = maxf(worst,eye.distance_to(last))
		last = eye
		if point.z>3.2:
			passed = true
			break
	key(KEY_W,false)
	check(passed and under>=10,"drive until the chase camera clears the far edge (%d frames under cover)" % under)
	check(gap>=car.view.ball.radius and blocked==0,"no camera overlap or loss of sight to cab, minimum gap %.3f m" % gap)
	check(worst<.5,"no camera snap at either end of the bridge, peak step %.3f m" % worst)
	bridge.queue_free()
