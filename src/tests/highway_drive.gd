extends RefCounted


static func run(game, check: Callable) -> void:
	var car = game.car
	var world = game.corridor
	game.player.position = car.position+Vector3(1.6,-.52,0)
	var ok: bool = car.mounts.roof_mount=="heavy_mg" and car.enter_vehicle()
	# Stage at the last straight inside the depot. Cross the seam on live wheel forces.
	car.position = Vector3(51,.65,35)
	car.rotation = Vector3(0,PI/2,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.drive(Vector2(0,1))
	for i in 255:
		await game.get_tree().physics_frame
	car.drive(Vector2.ZERO)
	ok = ok and car.position.x>95 and absf(car.position.z-35)<2 and car.position.y>.25
	ok = ok and world.active and world.terrain is Terrain3D and world.roads[0] is RoadLane
	var north = world.roads[4]
	var south = world.roads[3]
	ok = ok and world.station=="temple" and north.tracks==2 and south.tracks==1
	ok = ok and north.samples[0]+world.position==Vector3(90,0,26)
	ok = ok and south.samples[0]+world.position==Vector3(-60,0,90)
	ok = ok and north.samples[-1].z < -13950 and south.samples[-1].z > -50
	for station in world.plan.stations:
		var point: Vector3 = world.position+world.roads[0].at_north(station.north)
		car.position = point+Vector3.UP*.63
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		for i in 4:
			await game.get_tree().physics_frame
		var pavement: Dictionary = game.ray(point+Vector3.UP*2,point-Vector3.UP,[car.get_rid()])
		ok = ok and pavement.has("collider") and String(pavement.collider.name).ends_with("Pavement")
		ok = ok and world.station==station.id and world.chunks.size()<=5 and world.chunks.has(floori(station.north/500.0))
	check.call(ok and world.scenery.rejected>0 and world.scenery.planted>0 and world.daylight is Sky3D
		and world.scenery.excluded(world.roads[1].at_north(3950))
		and world.atlas.catalog.places.size()==341 and world.atlas.catalog.poi.size()==58
		and absf(world.relief.sample(960,-7360))<.01 and world.terrain.global_position==Vector3.ZERO, "Gate 7 | Temple rail junction, terrain, both I-35 termini and bypass")
