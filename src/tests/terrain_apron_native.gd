extends "res://tests/terrain_verge_native.gd"

# Same isolated First Watch launch as terrain_verge_native.gd. The raised
# Alamo forecourt meets a diagonal section of I-35 near the 741 m station.
var lowest := INF
var highest := -INF
var samples := 0
var interior := 0
var contact := INF


func sample(point: Vector3) -> void:
	var surface := floors(point)
	if not surface.is_finite():
		lowest = -INF
		return
	lowest = minf(lowest,point.y-maxf(surface.x,surface.y))
	highest = maxf(highest,point.y-surface.x)
	samples += 1


# Each terrain split is planar between its lattice vertices. In addition
# to the edge crossings, sample any lattice vertex strictly inside a road
# triangle at the barycentrically interpolated height of the pavement.
func interior_vertices(a: Vector3, b: Vector3, c: Vector3, step: float) -> void:
	var origin := Vector2(a.x,a.z)
	var u := Vector2(b.x,b.z)-origin
	var v := Vector2(c.x,c.z)-origin
	var determinant := u.cross(v)
	if absf(determinant)<.000001:
		lowest = -INF
		return
	var lower := a.min(b).min(c)/step
	var upper := a.max(b).max(c)/step
	for x in range(ceili(lower.x),floori(upper.x)+1):
		for z in range(ceili(lower.z),floori(upper.z)+1):
			var delta := Vector2(x,z)*step-origin
			var s := delta.cross(v)/determinant
			var t := u.cross(delta)/determinant
			if s>0. and t>0. and s+t<1.:
				var at := Vector3(x*step,a.y+(b.y-a.y)*s+(c.y-a.y)*t,z*step)
				sample(at)
				contact = minf(contact,collision_gap(at))
				interior += 1


func inspect_apron(body: StaticBody3D, start: int, end: int, max_fill: float) -> bool:
	samples = 0
	interior = 0
	contact = INF
	highest = -INF
	lowest = INF
	var shape := body.get_child(1).shape as ConcavePolygonShape3D
	var faces := shape.get_faces()
	var step: float = world.terrain.vertex_spacing
	for i in range(0,faces.size(),3):
		if -faces[i].z<start or -faces[i].z>end:
			continue
		interior_vertices(body.to_global(faces[i]),body.to_global(faces[i+1]),body.to_global(faces[i+2]),step)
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
	print("TERRAIN_APRON samples=",samples," interior=",interior," interior Jolt cover=",contact,
		" minimum cover=",lowest," maximum deck fill=",highest)
	if samples<1000 or interior==0 or lowest<.005 or contact<=0.:
		return fail("apron protrudes through highway")
	return highest<max_fill or fail("excess fill beneath highway")


func collision_gap(at: Vector3) -> float:
	var top := at+Vector3.UP*12.
	var base := at-Vector3.UP*12.
	var exclude := [game.player.get_rid(),game.car.get_rid()]
	var deck: Dictionary = game.ray(top,base,exclude)
	if not deck or deck.collider.name!=&"i35Pavement":
		return -INF
	exclude.append(deck.collider.get_rid())
	var soil: Dictionary = game.ray(top,base,exclude)
	if soil.get("collider")!=world.terrain:
		return -INF
	return deck.position.y-soil.position.y


func check_jolt(lane, stations: Array, offsets: Array) -> bool:
	var hits := 0
	var gap := 0.
	for north in stations:
		var p: Vector3 = lane.at_north(north)
		var right := p.direction_to(lane.at_north(north+1.)).cross(Vector3.UP).normalized()
		for offset in offsets:
			var at: Vector3 = p+world.position+right*offset
			var depth := collision_gap(at)
			if depth<=0.:
				return fail("lost deck or ground clearance at "+str(at))
			if absf(offset)>=7.8:
				gap = maxf(gap,depth)
			hits += 1
	print("TERRAIN_APRON_JOLT contacts=",hits," outer step=",gap)
	return gap<FPSController.STEP or fail("driveway step")


# Approach uphill and downhill, without a jump or an automatic step
# taller than the controller normally permits. Start beyond the gravel.
func cross(lane, north: int, side: int) -> bool:
	var player = game.player
	var p: Vector3 = lane.at_north(north)
	var right := p.direction_to(lane.at_north(north+1.)).cross(Vector3.UP).normalized()
	var at: Vector3 = p+world.position+right*10.*side
	var ground: Dictionary = game.ray(at+Vector3.UP*16.,at-Vector3.UP*16.,[player.get_rid()])
	if ground.get("collider")!=world.terrain:
		return fail("missing terrain on approach at "+str(at))
	player.position = ground.position+Vector3.UP*.3
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	for tick in 30:
		await physics_frame
	var start: Vector3 = player.position
	var code := KEY_D if side<0 else KEY_A
	var peak := 0.
	key(code,true)
	for tick in 90:
		var previous: Vector3 = player.position
		await physics_frame
		peak = maxf(peak,player.position.y-previous.y)
		if (player.position-start).dot(right)*side < -4.5:
			break
	key(code,false)
	# On a steep crossfall the controller can still be braking in the air
	# after release. Check the landing as well as the powered steps.
	for tick in 60:
		var previous: Vector3 = player.position
		await physics_frame
		peak = maxf(peak,player.position.y-previous.y)
		if player.is_on_floor() and player.velocity.length_squared()<.01:
			break
	var end: Vector3 = player.position
	var deck: Dictionary = game.ray(end+Vector3.UP,end-Vector3.UP,[player.get_rid()])
	print("TERRAIN_APRON_WALK ",north," side=",side," peak rise=",peak)
	if not deck or deck.collider.name!=&"i35Pavement" or not player.is_on_floor() or player.velocity.length_squared()>=.01:
		return fail("could not walk from "+str(start)+" to road")
	return peak<=FPSController.STEP or fail("abrupt step at "+str(end))


func saddle(lane) -> bool:
	game.player.position = world.position+lane.at_north(3324.)+Vector3.UP*.6
	game.player.velocity = Vector3.ZERO
	for tick in 24:
		await physics_frame
	var body = world.chunks[6].get_node("i35Pavement")
	if not inspect_apron(body,3270,3370,.52):
		return false
	if not check_jolt(lane,range(3278,3362),[-7.98,-7.,-5.5,-3.,-1.,1.,3.,5.5,7.,7.98]):
		return false
	for north in [3299,3310,3324,3332]:
		for side in [-1,1]:
			if not await cross(lane,north,side):
				return false
	return true


func capitol(lane) -> bool:
	game.player.position = world.position+lane.at_north(4000)+Vector3.UP*.55
	game.player.velocity = Vector3.ZERO
	for tick in 24:
		await physics_frame
	for cell in [7,8]:
		var body = world.chunks[cell].get_node("i35Pavement")
		if not inspect_apron(body,3970,4130,1.8):
			return false
	if not check_jolt(lane,range(3974,4131),[-7.98,-7.5,-5.5,-4.,-2.,0.,2.,4.,5.5,7.5,7.98]):
		return false
	for north in [3996,3992,4074,4084,4107]:
		for side in [-1,1]:
			if not await cross(lane,north,side):
				return false
	return true


# The original southern apron intersects the highway south of the zero
# station. Keep the negative station and the steeper east face in coverage.
func terminus(lane) -> bool:
	game.player.position = world.position+lane.at_north(-124.)+Vector3.UP*.6
	game.player.velocity = Vector3.ZERO
	for tick in 24:
		await physics_frame
	var body = world.chunks[-1].get_node("i35Pavement")
	if not inspect_apron(body,-168,-80,.64):
		return false
	if not check_jolt(lane,range(-153,-95),[-7.98,-5.5,-2.,0.,2.,4.,5.5,7.,7.5,7.98]):
		return false
	for north in [-120,-124,-132]:
		for side in [-1,1]:
			if not await cross(lane,north,side):
				return false
	return true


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
	if not inspect(body,lane,1) or not inspect_apron(body,716,770,.58):
		quit(1)
		return
	if not check_jolt(lane,range(720,766),[-7.8,-7.,-5.5,-4.]):
		quit(1)
		return
	if not await saddle(lane):
		quit(1)
		return
	if world.relief.austin:
		print("TERRAIN_APRON_SKIP original Capitol pad (alternate Congress grade active)")
	elif not await capitol(lane):
		quit(1)
		return
	if world.relief.antone:
		print("TERRAIN_APRON_SKIP original terminus (alternate San Antone grade active)")
	elif not await terminus(lane):
		quit(1)
		return
	print("TERRAIN_APRON_PASS Alamo and saddle, original Capitol tested=",not world.relief.austin,
		", original terminus tested=",not world.relief.antone)
	quit()
