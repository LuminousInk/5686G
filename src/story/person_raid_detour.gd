extends RefCounted

# The baked first-bell friendly route has one source-verified authored destination.
# Use the actual existing body shape and transform; never disable or move a collider here.
static func step_clear(body, motion: Vector3) -> bool:
	var shape := body.get_child(0) as CollisionShape3D
	if not shape or not shape.shape is CapsuleShape3D:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = shape.global_transform
	q.motion = motion
	q.collision_mask = 1
	q.exclude = [body.get_rid()]
	var space: PhysicsDirectSpaceState3D = body.get_world_3d().direct_space_state
	if not space.intersect_shape(q,1).is_empty():
		return false
	var limits := space.cast_motion(q)
	return limits.size()==2 and limits[0]>=.999
