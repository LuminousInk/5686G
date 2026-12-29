extends RefCounted

# Centreline survey at 24 m intervals out from Canyon Dam. Only the final
# service descent is graded. x,z are offsets from the road end; y is the
# formation level below the existing road mesh, in the atlas height datum.
const END := Vector2i(238,-1951)
const PROFILE := [
	Vector3(0,3.42,0), Vector3(19.321,4.38,14.230),
	Vector3(37.813,5.95,29.525), Vector3(55.617,7.22,45.617),
	Vector3(72.861,7.15,62.308), Vector3(89.659,7.05,79.449),
	Vector3(106.112,6.47,96.921), Vector3(122.309,4.22,114.631),
	Vector3(138.334,1.62,132.497), Vector3(154.263,.18,150.449),
	Vector3(170.171,.32,168.419), Vector3(186.132,1.57,186.343),
	Vector3(202.220,3.66,204.153), Vector3(218.514,4.45,221.773),
	Vector3(235.101,2.36,239.119), Vector3(252.074,-.15,256.086),
	Vector3(269.539,-1.42,272.545)]


# Use the same lattice as every terrain tile, pavement vertex, prop and
# contact. Write once before building the routes and starting any workers.
static func grade_spur(world) -> void:
	if world.plan.sw!=[[1050.,-2370.],[723.,-1618.],[238.,-1951.]]:
		return
	var profile = world.relief
	var line := PackedVector2Array()
	for p: Vector3 in PROFILE:
		line.append(Vector2(p.x,p.z))
	for z in range(-1960,-1624,profile.STEP):
		for x in range(232,560,profile.STEP):
			var key := Vector2i(x,z)
			var offset := Vector2(key-END)
			if absf(offset.x-offset.y)>101. or profile.foundations.has(key):
				continue
			var best := INF
			var height := 0.
			var station := 0.
			var crossfall := 0.
			for i in range(1,line.size()):
				var a := line[i-1]
				var b := line[i]
				var nearest := Geometry2D.get_closest_point_to_segment(offset,a,b)
				var distance := nearest.distance_squared_to(offset)
				if distance>=best:
					continue
				best = distance
				var fraction := a.distance_to(nearest)/a.distance_to(b)
				station = 24.*(i-1+fraction)
				height = lerpf(PROFILE[i-1].y,PROFILE[i].y,fraction)
				crossfall = a.direction_to(b).cross(offset-nearest)
			var apron := 1.-smoothstep(17.,42.,station)
			var bank := 68. if crossfall>0. else 46.
			var weight := 1.-smoothstep(12.+apron*9.,bank,sqrt(best))
			weight *= (1.-smoothstep(344.,384.,station))*smoothstep(-15.,-7.,offset.y)
			weight *= smoothstep(-14.,-5.,offset.x)
			if weight>0.:
				var level := height+crossfall*lerpf(.024,.049,apron)
				profile.foundations[key] = lerpf(profile.ground(x,z),level,weight)
	tie_banks(profile)
	seat_vault(profile)
	profile.route_nodes.clear()


# The old service bridge has a 31.176 m crown and a cambered 31.096 m
# walkway. Ease its ends down to the existing hills on the same 8 m lattice.
# The Vault, spring, campsite and source lane retain their own ground.
static func tie_banks(profile) -> void:
	for north in range(1896,2097,profile.STEP):
		for x in range(80,425,profile.STEP):
			var key := Vector2i(x,-north)
			var p := Vector2(key-END)
			var east := p.x>=15.
			var run := maxf(0.,(74.-p.x if east else p.x+46.)*.762)
			run += maxf(0.,(p.x-90. if east else -p.x-54.)*(.43 if east else .24))
			var drop := maxf(0.,absf(p.y+51.)-6.)*(.667 if p.y > -51. else .42)
			var fill := 31.08-Vector2(run,drop).length()
			if fill < -16.:
				continue
			var current: float = profile.ground(x,-north)
			if fill>current:
				profile.foundations[key] = fill


# The hillside used to rise through the floor of the Vault. Cut only
# material above its foundation, with a sloping bank behind the room.
# Keep the original story anchor exactly level. It sits 1/8 of a cell
# north of the two front nodes, so they carry 7/8 of its height.
static func seat_vault(profile) -> void:
	var datum: float = profile.grade(253.,-2001.,{})
	var sill := datum+1.2
	for north in range(2000,2081,profile.STEP):
		for x in range(200,305,profile.STEP):
			var key := Vector2i(x,-north)
			var p := Vector2(key-END)
			var side := maxf(0.,absf(p.x-14.)-12.)
			var end := maxf(0.,absf(p.y+69.)-12.)
			var level := sill-.21+Vector2(side,end).length()*.58
			if profile.ground(x,-north)>level:
				profile.foundations[key] = level
	# A level apron across the width of the ramp keeps its lower edge
	# seated across the full opening. Preserve the surveyed door elevation.
	var apron: float = (datum*8.-profile.ground(256,-2008))/7.
	for x in [248,256]:
		profile.foundations[Vector2i(x,-2000)] = apron
		profile.foundations[Vector2i(x,-1992)] = datum-3.275
