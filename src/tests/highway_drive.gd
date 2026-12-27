extends RefCounted


static func run(game, check: Callable) -> void:
	var car = game.car
	var world = game.corridor
	game.player.position = car.position+Vector3(1.6,.003,0)
	var ok: bool = car.mounts.roof_mount=="heavy_mg" and car.enter_vehicle()
	# Stage on the last straight, past the cars left on the south siding. Cross the seam on live wheel forces.
	car.position = Vector3(56,.03,35)
	car.rotation = Vector3(0,PI/2,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.drive(Vector2(0,1))
	for i in 345:
		await game.get_tree().physics_frame
	car.drive(Vector2.ZERO)
	ok = ok and car.position.x>95 and absf(car.position.z-35)<2 and car.position.y>-.02 and car.position.y<.3 and car.engine.gear>1 and car.hp==160
	ok = ok and world.active and world.terrain is Terrain3D and world.roads[0] is RoadLane
	var ridge = world.chunks[world.cell].get_node_or_null("Escarpments")
	ok = ok and ridge is StaticBody3D and ridge.get_child(0).mesh.get_aabb().size.x>100
	ok = ok and world.chunks[world.cell].has_node("OakSavanna")
	var north = world.roads[4]
	var south = world.roads[3]
	ok = ok and world.station=="temple" and north.tracks==2 and south.tracks==1
	ok = ok and north.samples[0]+world.position==Vector3(90,0,26)
	ok = ok and south.samples[0]+world.position==Vector3(-60,0,90)
	ok = ok and north.samples[-1].z < -13950 and south.samples[-1].z > -50
	# Compare streamed terrain directly under the pavement with the unmodified lattice.
	for station in world.plan.stations:
		var point: Vector3 = world.position+world.roads[0].at_north(station.north)
		car.position = point+Vector3.UP*.63
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		for i in 4:
			await game.get_tree().physics_frame
		var grid := point.snapped(Vector3(8,1,8))
		var at: Vector3 = grid-world.position
		var base: float = world.terrain.data.get_height(grid)
		ok = ok and absf(base-world.relief.ground(at.x,at.z))<.002
		var pavement: Dictionary = game.ray(point+Vector3.UP*2,point-Vector3.UP,[car.get_rid()])
		ok = ok and pavement.has("collider") and String(pavement.collider.name).ends_with("Pavement")
		ok = ok and world.station==station.id and world.chunks.size()<=5 and world.chunks.has(floori(station.north/500.0))
	# A dry crossing beneath each bridge, with water confined to off-center hollows.
	var hollows := 0
	for river in world.relief.crossings:
		var waterline: float = river.y+world.relief.WATER_Y
		ok = ok and world.relief.grade(river.x,river.z)>waterline
		for pool in world.relief.pools(river):
			var x: float = river.x+pool.x
			ok = ok and world.relief.grade(x,world.relief.channel(x,river))<waterline
			hollows += 1
	ok = ok and hollows==3
	# The lowest valley is below the old save limit. Preserve clearance there.
	var low := Vector3.ZERO
	for lane in world.roads:
		for p: Vector3 in lane.samples:
			if p.y<low.y:
				low = p
			if absf(p.z+2370)>180 and absf(p.z+9300)>180 and p.distance_to(world.relief.depot)>180:
				ok = ok and absf(p.y-world.relief.grade(p.x,p.z)-.18)<.002
	var original: Vector3 = game.player.position
	game.player.position = world.position+low+Vector3.UP*.2
	var pose: Array = game.saves.snapshot().runtime.pose
	game.player.position = original
	ok = ok and low.y < -20 and absf(pose[1]-.38)<.002
	check.call(ok and world.scenery.rejected>0 and world.scenery.planted>0 and world.daylight is Sky3D
		and world.scenery.excluded(world.roads[1].at_north(3950))
		and world.atlas.catalog.places.size()==341 and world.atlas.catalog.poi.size()==58
		and absf(world.relief.sample(960,-7360))<.01 and world.terrain.global_position==Vector3.ZERO, "Gate 7 | Temple rail junction, terrain, both I-35 termini and bypass")
