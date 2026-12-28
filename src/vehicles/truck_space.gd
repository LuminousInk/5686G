class_name TruckSpace
extends RefCounted

# Finds room: for the parked truck after a load, and for the driver's feet.
const SLACK := .05
var car
var game


func _init(vehicle) -> void:
	car = vehicle
	game = car.game


func others() -> Array[RID]:
	var list: Array[RID] = [car.get_rid(),game.player.get_rid()]
	for body in game.targets:
		if is_instance_valid(body):
			list.append(body.get_rid())
	return list


# Touching by a few centimetres is only a tight fit.
func open(at: Transform3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.exclude = others()
	for row in car.spec.body.boxes:
		box.size = TruckChassis.vector(row.size)-Vector3.ONE*SLACK*2
		query.transform = at*Transform3D(Basis.IDENTITY,TruckChassis.vector(row.at))
		if not car.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return false
	return true


# The pose of four wheels on the ground here, or null when the ground is missing, steep or broken.
func footing(at: Vector3, yaw: float):
	var turn := Basis(Vector3.UP,yaw)
	var feet := []
	for wheel: TruckWheel in car.wheels:
		var foot := at+turn*Vector3(wheel.hub.x,0,wheel.hub.z)
		var hit: Dictionary = game.ray(foot+Vector3.UP*1.4,foot-Vector3.UP*2.4,others())
		if hit.is_empty() or hit.normal.y<.86:
			return null
		feet.append(hit.position)
	var high: float = maxf(maxf(feet[0].y,feet[1].y),maxf(feet[2].y,feet[3].y))
	var low: float = minf(minf(feet[0].y,feet[1].y),minf(feet[2].y,feet[3].y))
	if high-low>.8:
		return null
	var ahead: Vector3 = (feet[0]+feet[1]-feet[2]-feet[3]).normalized()
	var left: Vector3 = (feet[0]+feet[2]-feet[1]-feet[3]).normalized()
	var up := ahead.cross(left).normalized()
	var base := Basis(up.cross(ahead).normalized(),up,ahead).orthonormalized()
	var mid: Vector3 = (feet[0]+feet[1]+feet[2]+feet[3])*.25
	var along: float = (car.wheels[0].hub.z+car.wheels[2].hub.z)*.5
	return Transform3D(base,mid-ahead*along)


# Nearest clear pose, trying the same heading first. Null when the neighbourhood is full.
func clear(at: Vector3, yaw: float):
	for ring in 13:
		var steps := maxi(1,ring*6)
		for i in steps:
			var off := Vector3(0,0,ring*1.1).rotated(Vector3.UP,yaw+TAU*i/steps)
			for turn: float in ([0.0,PI*.5] if ring else [0.0]):
				var pose = footing(at+off,yaw+turn)
				if pose!=null and open(pose):
					return pose
	return null


# A standing place beside the truck, or INF. Doors first, then the tail and nose, then the roof.
func step_out() -> Vector3:
	var middle: Vector3 = car.global_transform*Vector3(0,1.2,0)
	for spot: Vector3 in [Vector3(1.6,0,.3),Vector3(-1.6,0,.3),Vector3(1.75,0,-1.5),Vector3(-1.75,0,-1.5),Vector3(1.75,0,2),Vector3(-1.75,0,2),
		Vector3(0,0,-3.3),Vector3(0,0,3.4),Vector3(2.6,0,0),Vector3(-2.6,0,0),Vector3(0,0,-4.4),Vector3(0,0,4.6)]:
		var turned := Basis(Vector3.UP,car.global_rotation.y)
		var point: Vector3 = car.global_position+turned*spot
		var top := Vector3(point.x,middle.y+.6,point.z)
		# No stepping through a wall.
		if game.ray(middle,Vector3(point.x,middle.y,point.z),others()):
			continue
		var hit: Dictionary = game.ray(top,top-Vector3.UP*4.2,others())
		if hit and hit.normal.y>.75 and room(hit.position):
			return hit.position+Vector3.UP*.03
	var roof: Vector3 = car.global_transform*Vector3(0,2.08,0)
	return roof+Vector3.UP*.05 if car.global_basis.y.y>.9 and room(roof) else Vector3.INF


func room(feet: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = game.player.get_child(0).shape
	query.transform = Transform3D(Basis.IDENTITY,feet+Vector3.UP*.94)
	query.exclude = [game.player.get_rid()]
	return car.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
