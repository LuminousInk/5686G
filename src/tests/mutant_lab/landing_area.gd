extends "res://tests/mutant_lab/approach_lane.gd"
## A wider reservation for an equipped actor, including a backward fall and
## detached gun. Collision queries alone miss neighbors removed by the session.


func supported() -> bool:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree():
		return false
	var space := shooter.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.exclude = query.exclude
	var box := query.shape as BoxShape3D
	var n := maxi(2, ceili(box.size.z / 0.65))
	for lateral in [-0.99, -0.5, 0.0, 0.5, 0.99]:
		var shift := query.transform.basis.x * half_width * float(lateral)
		for k in n + 1:
			var at := query.transform.origin + shift + axis * (float(k) / n - 0.5) * box.size.z
			at.y = start.y
			ray.from = at + Vector3.UP * 0.15
			ray.to = at - Vector3.UP * 0.15
			var found := space.intersect_ray(ray)
			if found.is_empty() or not found.collider is StaticBody3D or found.normal.y < 0.999:
				return false
			if absf(found.position.y - at.y) > 0.002:
				return false
	return true


func _radius(direction: Vector3) -> float:
	var box := query.shape as BoxShape3D
	return half_width * absf(direction.dot(query.transform.basis.x)) + 0.5 * box.size.z * absf(direction.dot(axis))


func disjoint(other) -> bool:
	var delta: Vector3 = other.query.transform.origin - query.transform.origin
	# A separating axis of either floor rectangle proves separation.
	for normal in [axis, query.transform.basis.x, other.axis, other.query.transform.basis.x]:
		if absf(delta.dot(normal)) > _radius(normal) + other._radius(normal) + 0.002:
			return true
	return false
