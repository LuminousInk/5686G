extends "res://tests/terrain_verge_native.gd"

# Same isolated First Watch launch as terrain_verge_native.gd. The raised
# Alamo forecourt meets a diagonal section of I-35 near the 741 m station.
var lowest := INF
var highest := -INF
var samples := 0


func sample(point: Vector3) -> void:
	var surface := floors(point)
	if not surface.is_finite():
		lowest = -INF
		return
	lowest = minf(lowest,point.y-maxf(surface.x,surface.y))
	highest = maxf(highest,point.y-surface.x)
	samples += 1


func inspect_apron(body: StaticBody3D) -> bool:
	var shape := body.get_child(1).shape as ConcavePolygonShape3D
	var faces := shape.get_faces()
	var step: float = world.terrain.vertex_spacing
	for i in range(0,faces.size(),3):
		if -faces[i].z<716. or -faces[i].z>770.:
			continue
		for k in 3:
			var a := body.to_global(faces[i+k])
			var b := body.to_global(faces[i+(k+1)%3])
			sample(a)
			# A straight road edge can hit a ridge between its endpoints.
			for axis in [Vector3.RIGHT,Vector3.BACK,Vector3(1,0,1),Vector3(1,0,-1)]:
				var from: float = axis.dot(a)
				var to: float = axis.dot(b)
				var cut := (floorf(minf(from,to)/step)+1.)*step
				while cut<maxf(from,to):
					sample(a.lerp(b,inverse_lerp(from,to,cut)))
					cut += step
	print("TERRAIN_APRON samples=",samples," minimum cover=",lowest," maximum deck fill=",highest)
	if samples<1000 or lowest<.005:
		return fail("driveway protrudes through highway")
	return highest<.58 or fail("excess fill beneath highway")


func check_jolt(lane, body: StaticBody3D) -> bool:
	var hits := 0
	var gap := 0.
	for north in range(720,766):
		var p: Vector3 = lane.at_north(north)
		var right := p.direction_to(lane.at_north(north+1.)).cross(Vector3.UP).normalized()
		for offset in [-7.8,-7.,-5.5,-4.]:
			var at: Vector3 = p+world.position+right*offset
			var top := at+Vector3.UP*6.
			var base := at-Vector3.UP*6.
			var exclude := [game.player.get_rid(),game.car.get_rid()]
			var deck: Dictionary = game.ray(top,base,exclude)
			if deck.get("collider")!=body:
				return fail("lost wheel contact at "+str(at))
			exclude.append(body.get_rid())
			var soil: Dictionary = game.ray(top,base,exclude)
			if soil.get("collider")!=world.terrain:
				return fail("lost ground at "+str(at))
			if offset==-7.8:
				gap = maxf(gap,deck.position.y-soil.position.y)
			hits += 1
	print("TERRAIN_APRON_JOLT contacts=",hits," outer step=",gap)
	return gap<FPSController.STEP or fail("driveway step")


func run() -> void:
	if not await launch() or not await walk():
		quit(1)
		return
	var lane = world.roads[0]
	game.player.position = world.position+lane.at_north(741)+Vector3.UP*.6
	game.player.velocity = Vector3.ZERO
	for tick in 12:
		await physics_frame
	var body = world.chunks[1].get_node("i35Pavement")
	if not inspect(body,lane,1) or not inspect_apron(body) or not check_jolt(lane,body):
		quit(1)
		return
	print("TERRAIN_APRON_PASS")
	quit()
