class_name TruckSleep
extends RefCounted

# Watches the ground under a parked, frozen truck, so it drops when what it stood on is taken away.
const EVERY := 15
var car: TruckChassis
# How far down the ground was under each hub when the truck went to sleep.
var stand := []
var watch := 0


func _init(chassis: TruckChassis) -> void:
	car = chassis


func begin() -> void:
	stand = drops()


# Distance to the ground below each hub, or INF where there is none.
func drops() -> Array:
	var list := []
	for wheel in car.wheels:
		var top := car.global_transform*wheel.hub+Vector3.UP*.3
		car.query.from = top
		car.query.to = top+Vector3.DOWN*8
		var hit := car.get_world_3d().direct_space_state.intersect_ray(car.query)
		list.append(top.y-hit.position.y if hit else INF)
	return list


# Ground that is merely not streamed in does not count as gone.
func undercut() -> bool:
	watch += 1
	if watch%EVERY or stand.is_empty():
		return false
	var now := drops()
	for i in now.size():
		if is_finite(now[i]) and now[i]>stand[i]+.05:
			return true
	return false
