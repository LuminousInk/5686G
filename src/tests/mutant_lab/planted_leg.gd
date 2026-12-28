extends RefCounted
## Two-link leg correction for blends with a fixed foot. Work in skeleton
## coordinates to retain the source unit scale and all carrier transforms.

var rig: Skeleton3D
var thigh: int
var calf: int
var foot: int
var initial: Array[Transform3D] = []
var pole: Vector3
var first_squared: float
var second_squared: float


static func descendant(skeleton: Skeleton3D, child: int, parent: int) -> bool:
	# Exporters may insert scale compensation nodes between limb joints.
	for step in skeleton.get_bone_count():
		if child < 0 or child >= skeleton.get_bone_count():
			return false
		child = skeleton.get_bone_parent(child)
		if child == parent:
			return parent >= 0
	return false


func setup(skeleton: Skeleton3D, indices: Array) -> bool:
	rig = skeleton
	if indices.size() != 3:
		return false
	thigh = indices[0]
	calf = indices[1]
	foot = indices[2]
	if not descendant(rig, calf, thigh) or not descendant(rig, foot, calf):
		return false
	for bone: int in indices:
		var start := rig.get_bone_global_pose(bone)
		if not start.is_finite() or start.basis.determinant() <= 0:
			return false
		initial.append(start)
	var hip := initial[0].origin
	var knee := initial[1].origin
	var ankle := initial[2].origin
	pole = (knee - hip).slide((ankle - hip).normalized())
	first_squared = hip.distance_squared_to(knee)
	second_squared = ankle.distance_squared_to(knee)
	return pole.length_squared() > 1.0e-10 and minf(first_squared, second_squared) > 1.0e-10


static func _swing(a: Vector3, b: Vector3) -> Quaternion:
	# Keep sub-degree rotations through the near-parallel case. The caller
	# checks for antipodal inputs before constructing this shortest arc.
	var cross := a.cross(b)
	return Quaternion(cross.x, cross.y, cross.z, 1.0 + a.dot(b)).normalized()


func _write(index: int, neutral: Transform3D, delta: Quaternion) -> void:
	var frame := rig.get_bone_global_pose(rig.get_bone_parent(index))
	var parent := frame.basis.get_rotation_quaternion()
	var local := parent.inverse() * delta * neutral.basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(index, local.normalized())


func apply() -> bool:
	var hip := rig.get_bone_global_pose(thigh).origin
	var ankle := initial[2].origin
	var reach := ankle - hip
	var distance := reach.length()
	if distance < 0.00001:
		return false
	var direction := reach / distance
	var radial := pole.slide(direction)
	var along := (first_squared - second_squared + distance * distance) / (2.0 * distance)
	var rise_squared := first_squared - along * along
	if rise_squared < 0 or radial.length_squared() <= 1.0e-10:
		return false
	var knee := hip + along * direction + sqrt(rise_squared) * radial.normalized()
	var a := (initial[1].origin - initial[0].origin).normalized()
	var b := (knee - hip).normalized()
	var c := (ankle - initial[1].origin).normalized()
	var d := (ankle - knee).normalized()
	if minf(a.dot(b), c.dot(d)) < -0.9999:
		return false
	_write(thigh, initial[0], _swing(a, b))
	_write(calf, initial[1], _swing(c, d))
	_write(foot, initial[2], Quaternion.IDENTITY)
	return true
