class_name BuildBook
extends RefCounted

# Shared facts about building pieces: size, solid parts, where one piece offers a place to another, and overlap maths.
# One module is 2 m wide. Origins sit at the centre of the footprint, on the ground.
const GROUPS := [
	["Structure",["foundation","floor","wall","wall_window","doorway","gate_door","half_wall","roof","stairs","fence","post"]],
	["Defence",["barricade","corrugated_wall","auto_turret","boxcar_gate"]],
	["Power",["generator","light","pylon"]],
	["Comforts",["bed","water_pump","campfire","crate_box"]],
	["Kits",["kit_shack","kit_tower","kit_nest","kit_wall","kit_water"]]]
const SIZE := {"floor":Vector3(2,.18,2),"foundation":Vector3(2,.6,2),"wall":Vector3(2,2.6,.14),"wall_window":Vector3(2,2.6,.14),
	"doorway":Vector3(2,2.6,.14),"half_wall":Vector3(2,1.1,.14),"roof":Vector3(2,.18,2),"stairs":Vector3(2,2.6,4),"fence":Vector3(2,1.2,.12),
	"post":Vector3(.16,2.6,.16),"gate_door":Vector3(1.05,2.1,.07),"barricade":Vector3(.96,1.05,.36),"corrugated_wall":Vector3(.96,2.5,.36),
	"boxcar_gate":Vector3(10.96,7.1,2.96),"auto_turret":Vector3(.96,1.25,.78),"generator":Vector3(.96,1.12,.78),"light":Vector3(.5,2.5,.5),"pylon":Vector3(.5,3.4,.5),
	"water_pump":Vector3(1,1.4,1),"bed":Vector3(1,.6,2),"crate_box":Vector3(1,.8,.7),"campfire":Vector3(.9,.35,.9),
	"kit_shack":Vector3(4,2.96,4),"kit_tower":Vector3(2,4.06,6),"kit_nest":Vector3(3,1.6,3.2),"kit_wall":Vector3(4,2.5,.36),"kit_water":Vector3(3.5,2.5,1)}
const DECKS := ["floor","foundation","roof"]
const WALLS := ["wall","wall_window","doorway","half_wall"]
const FRAME := ["floor","foundation","roof","wall","wall_window","doorway","half_wall","stairs","fence","post","gate_door"]
# Pieces that line up end to end, and their spacing.
const RUNS := {"wall":2.0,"wall_window":2.0,"doorway":2.0,"half_wall":2.0,"fence":2.0,"barricade":1.0,"corrugated_wall":1.0}
const WAYS := [Vector3(0,0,1),Vector3(1,0,0),Vector3(0,0,-1),Vector3(-1,0,0)]
const LIMIT := 120


# Boxes a body bumps into, as [centre, size].
static func parts(id: String) -> Array:
	var s: Vector3 = SIZE[id]
	match id:
		"doorway":
			return [[Vector3(-.775,1.3,0),Vector3(.45,2.6,.14)],[Vector3(.775,1.3,0),Vector3(.45,2.6,.14)],[Vector3(0,2.375,0),Vector3(1.1,.45,.14)]]
		"wall_window":
			return [[Vector3(-.75,1.3,0),Vector3(.5,2.6,.14)],[Vector3(.75,1.3,0),Vector3(.5,2.6,.14)],[Vector3(0,.475,0),Vector3(1,.95,.14)],[Vector3(0,2.275,0),Vector3(1,.65,.14)]]
		"gate_door":
			return [[Vector3(s.x*.5,s.y*.5,0),s]]
		"stairs":
			var steps := []
			for i in 8:
				var tall := s.y*(i+1)/8
				steps.append([Vector3(0,tall*.5,1.75-i*.5),Vector3(2,tall,.5)])
			return steps
	return [[Vector3(0,s.y*.5,0),s]]


# Places a host offers this piece: [offset, yaw, step]. The piece may turn by whole steps there; 0 fixes it.
static func offers(host: String, id: String) -> Array:
	var h: float = SIZE[host].y
	var list := []
	if id=="kit_shack":
		# A shack lines up with floors already there.
		if host=="floor":
			for way in WAYS:
				for side in [-1,1]:
					list.append([way*3+Vector3(way.z,0,-way.x)*side,0.0,PI/2])
	elif host in DECKS:
		if id in DECKS:
			# Foundations level their tops with whatever they join. Other decks share one underside.
			var y: float = h-SIZE[id].y if "foundation" in [host,id] else 0.0
			for way in WAYS:
				list.append([way*2+Vector3.UP*y,0.0,PI/2])
			if host=="foundation" and id!="roof":
				list.append([Vector3.UP*h,0.0,PI/2])
		elif id in WALLS or id=="fence":
			for way in WAYS:
				list.append([way+Vector3.UP*h,atan2(way.x,way.z),PI])
		elif id=="post":
			for way in WAYS:
				list.append([way+Vector3(way.z,h,-way.x),0.0,PI/2])
		elif id=="stairs":
			for way in WAYS:
				# Climb to this edge from below, or start from this edge and climb inward.
				list.append([way*3-Vector3.UP*SIZE.stairs.y,atan2(way.x,way.z),0.0])
				list.append([Vector3.UP*h-way,atan2(way.x,way.z),0.0])
	elif host in WALLS or host=="fence":
		if id in WALLS or id=="fence":
			for x in [-1,1]:
				list.append([Vector3(2*x,0,0),0.0,PI])
				for z in [-1,1]:
					list.append([Vector3(x,0,z),PI/2,PI])
			if host!="fence":
				list.append([Vector3.UP*h,0.0,PI])
		elif id in ["floor","roof"] and host!="fence":
			for z in [-1,1]:
				list.append([Vector3(0,h,z),0.0,PI/2])
		elif id=="post":
			for x in [-1,1]:
				list.append([Vector3(x,0,0),0.0,PI/2])
		elif id=="gate_door" and host=="doorway":
			list = [[Vector3(-.525,.02,0),0.0,0.0],[Vector3(.525,.02,0),PI,0.0]]
	elif host=="post":
		if id in WALLS or id=="fence":
			for way in WAYS:
				list.append([way,atan2(way.z,way.x),PI])
		elif id=="post":
			list.append([Vector3.UP*h,0.0,PI/2])
		elif id in ["floor","roof"]:
			for way in WAYS:
				list.append([way+Vector3(way.z,h,-way.x),0.0,PI/2])
	elif host=="stairs":
		if id in ["floor","roof"]:
			list.append([Vector3(0,h,-3),0.0,PI/2])
		elif id=="stairs":
			for x in [-2,2]:
				list.append([Vector3(x,0,0),0.0,0.0])
	elif host==id and RUNS.has(id):
		for x in [-1,1]:
			list.append([Vector3(RUNS[id]*x,0,0),0.0,PI])
	return list


# World boxes for overlap tests: [centre, half size, x axis, z axis]. A negative margin forgives touching edges.
static func boxes(id: String, at: Vector3, turn: float, margin := 0.0) -> Array:
	var basis := Basis(Vector3.UP,deg_to_rad(turn))
	var list := []
	for part in parts(id):
		var half: Vector3 = part[1]*.5+Vector3(margin,clampf(margin,-.04,1),margin)
		half = half.max(Vector3(.02,.02,.02))
		list.append([at+basis*part[0],half,Vector2(basis.x.x,basis.x.z),Vector2(basis.z.x,basis.z.z)])
	return list


static func overlap(a: Array, b: Array) -> bool:
	if absf(a[0].y-b[0].y)>=a[1].y+b[1].y:
		return false
	var d := Vector2(b[0].x-a[0].x,b[0].z-a[0].z)
	for axis: Vector2 in [a[2],a[3],b[2],b[3]]:
		var reach: float = a[1].x*absf(a[2].dot(axis))+a[1].z*absf(a[3].dot(axis))+b[1].x*absf(b[2].dot(axis))+b[1].z*absf(b[3].dot(axis))
		if absf(d.dot(axis))>=reach:
			return false
	return true


static func meet(one: Array, two: Array) -> bool:
	for a in one:
		for b in two:
			if overlap(a,b):
				return true
	return false


# A post fills the corner its neighbours already share.
static func passes(a: String, b: String) -> bool:
	return (a=="post" and b in FRAME) or (b=="post" and a in FRAME)


static func tidy(point: Vector3) -> Vector3:
	# Whole metres must come out exact, so round in double precision.
	var at := Vector3(snappedf(point.x,.001),snappedf(point.y,.001),snappedf(point.z,.001))
	return Vector3(at.x,0,at.z) if absf(at.y)<=.02 else at


static func angle(degrees: float) -> float:
	return fposmod(snappedf(degrees,.01),360.0)


static func group_of(id: String) -> int:
	for i in GROUPS.size():
		if id in GROUPS[i][1]:
			return i
	return 0

