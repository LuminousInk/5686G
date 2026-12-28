extends RefCounted

# Traffic stays on the surveyed deck, including bridges. The same continuous
# distance describes both carriageways and a half-circle at each terminal.
const Cast = preload("res://world/population/cast.gd")
# Road, number of trucks, cruise speed, load sequence, first trip on the loop.
const LINES := [
	[0,16,15.4,["water","cargo","ammo","cargo","water"],0.],
	[1,5,12.7,["cargo","water","cargo"],.327],
	[5,4,12.9,["ammo","cargo"],.122],
	[6,2,10.2,["water","ammo"],.68],
	[7,3,11.4,["water","cargo"],.438],
	[8,2,9.4,["water"],.116]]
const SCALE := .713
const WHEEL := .776*SCALE
const ACTIVE_RANGE := 385.
var routes := []
var world
var host: Node3D


func setup(population) -> void:
	host = population
	world = population.world
	if not Cast.ready():
		return
	for line: Array in LINES:
		var road = world.roads[line[0]]
		var curve: Curve3D = road.curve
		var margin := 63. if line[0]==0 else 35.
		var length := curve.get_baked_length()-2.*margin
		var lane := 5.28 if line[0]==0 else 2.31
		var run := length+PI*lane
		var offset: float = line[4]*run*2.
		if line[0]==0:
			# An approaching tanker at Sunset Service is visible from the start.
			var marker: Vector3 = Vector3(-324.,0.,1583.)-world.position
			offset = run+length-(curve.get_closest_offset(marker)-margin)
		var convoys := []
		for i in line[1]:
			var key: String = line[3][i%line[3].size()]
			if not Cast.records.has(key):
				continue
			var at := fposmod(offset+run*2.*i/line[1]+sin(i*8.75)*127.,2.*run)
			convoys.append({"key":key,"distance":at,"speed":line[2],"rig":null,"tires":[]})
		if not convoys.is_empty():
			routes.append({"road":road,"length":length,"lane":lane,"run":run,"margin":margin,
				"speed":line[2],"convoys":convoys,"name":road.name})


func unload(trip: Dictionary) -> void:
	if trip.rig:
		trip.tires.clear()
		trip.rig.queue_free()
		trip.rig = null


func close() -> void:
	for route: Dictionary in routes:
		for trip: Dictionary in route.convoys:
			unload(trip)


func spawn(trip: Dictionary,route: Dictionary,pose: Transform3D) -> void:
	var body := AnimatableBody3D.new()
	body.name = String(route.name)+"_"+str(trip.key)
	body.sync_to_physics = false
	body.transform = pose
	var model := Cast.place(body,trip.key,Vector3.ZERO,0.,SCALE,357.)
	if not model:
		body.free()
		return
	for tire: MeshInstance3D in model.find_children("Tire*","MeshInstance3D",true,false):
		trip.tires.append(tire)
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.31,2.84,7.24)*SCALE
	hull.position = Vector3(0.,1.534,.175)*SCALE
	hull.shape = box
	body.add_child(hull)
	host.add_child(body)
	body.reset_physics_interpolation()
	trip.rig = body


func pose(route: Dictionary,meter: float) -> Transform3D:
	var back: bool = meter>=route.run
	var d := meter-float(route.run) if back else meter
	var point := minf(route.length,d)
	var location: float = route.margin+(route.length-point if back else point)
	var curve: Curve3D = route.road.curve
	var center := curve.sample_baked(location)
	var front := curve.sample_baked(location-1.6).direction_to(curve.sample_baked(location+1.6))
	if back:
		front = -front
	var angle: float = maxf(0.,d-route.length)/route.lane
	var right := front.cross(Vector3.UP)
	center += (right*cos(angle)+front*sin(angle))*float(route.lane)
	# Both approaches turn towards the median, then face the opposite way.
	front = front*cos(angle)-right*sin(angle)
	return Transform3D(Basis.looking_at(front,Vector3.UP,true),center+Vector3(world.position))


func seat(road,t: Transform3D) -> Transform3D:
	var at := t.origin-Vector3(world.position)
	var axle := t.basis.z*1.75
	var front: Vector3 = road.drape(at+axle)
	var rear: Vector3 = road.drape(at-axle)
	var left: Vector3 = road.drape(at-t.basis.x)
	var right: Vector3 = road.drape(at+t.basis.x)
	var forward := rear.direction_to(front)
	var normal := forward.cross(left.direction_to(right)).normalized()
	var foot := (front+rear+left+right)*.25+Vector3(world.position)+Vector3.UP*.018
	return Transform3D(Basis.looking_at(forward,normal,true),foot)


func advance(dt: float,at: Vector3,observer: bool) -> void:
	var flat := Vector3(at.x,0.,at.z)
	var human: bool = not observer or world.game.car.driving
	for route: Dictionary in routes:
		for i in route.convoys.size():
			var trip: Dictionary = route.convoys[i]
			var next: Dictionary = route.convoys[(i+1)%route.convoys.size()]
			var delta := fposmod(next.distance-trip.distance,route.run*2.)
			var approach := float(route.length)-fposmod(trip.distance,route.run)
			var speed := lerpf(3.4,route.speed,smoothstep(0.,38.,approach))
			speed = minf(speed,maxf(0.,(delta-11.)*.67))
			if human and trip.rig:
				var relative: Vector3 = trip.rig.to_local(at)
				var width := 2.86 if world.game.car.driving else 2.13
				if relative.z>=0. and absf(relative.x)<width and absf(relative.y)<4.:
					speed = minf(speed,maxf(0.,(relative.z-8.)*.73))
			trip.speed = move_toward(trip.speed,speed,dt*(8.7 if speed<trip.speed else 2.2))
			var distance: float = dt*trip.speed
			trip.distance = fposmod(trip.distance+distance,route.run*2.)
			var flat_pose := pose(route,trip.distance)
			if flat.distance_squared_to(flat_pose.origin)>ACTIVE_RANGE*ACTIVE_RANGE:
				unload(trip)
				continue
			var frame := seat(route.road,flat_pose)
			if not trip.rig:
				spawn(trip,route,frame)
			if not trip.rig:
				continue
			trip.rig.transform = frame
			for tire: MeshInstance3D in trip.tires:
				tire.rotate_x(distance/WHEEL)
