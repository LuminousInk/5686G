extends RefCounted

# Analytic two-link reach. The pole sets the plane of an elbow or knee.
# Keep both bone lengths when the requested endpoint lies out of reach.
static func place(skin: Skeleton3D, chain: Vector3i, target: Transform3D, hint: Vector3) -> void:
	var upper := skin.get_bone_global_pose(chain.x)
	var lower := skin.get_bone_global_pose(chain.y)
	var end := skin.get_bone_global_pose(chain.z)
	var first := lower.origin-upper.origin
	var second := end.origin-lower.origin
	var axis := upper.origin.direction_to(target.origin)
	var distance := clampf(upper.origin.distance_to(target.origin),.05,first.length()+second.length()-.001)
	var along := (first.length_squared()-second.length_squared()+distance*distance)/(2.*distance)
	var pole := hint.slide(axis).normalized()
	var bend := axis*along+pole*sqrt(maxf(0.,first.length_squared()-along*along))
	var far := axis*distance-bend
	upper.basis = Basis(Quaternion(first.normalized(),bend.normalized()))*upper.basis
	lower.origin = upper.origin+bend
	lower.basis = Basis(Quaternion(second.normalized(),far.normalized()))*lower.basis
	target.origin = lower.origin+far
	skin.set_bone_global_pose(chain.x,upper)
	skin.set_bone_global_pose(chain.y,lower)
	skin.set_bone_global_pose(chain.z,target)
