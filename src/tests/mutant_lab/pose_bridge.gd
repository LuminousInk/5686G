extends RefCounted
## Compare the complete evaluated skeleton where two actions meet. The arm
## tracks alone miss changes to unkeyed legs or weighted helper bones.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")


static func capture(rig: Skeleton3D) -> Array[Transform3D]:
	var pose: Array[Transform3D] = []
	for i in rig.get_bone_count():
		pose.append(rig.get_bone_pose(i))
	return pose


static func matches(rig: Skeleton3D, hold: Array[Transform3D]) -> bool:
	if hold.size() != rig.get_bone_count():
		return false
	for i in hold.size():
		var delta := hold[i].affine_inverse() * rig.get_bone_pose(i)
		if not delta.is_finite() or delta.origin.length() > 0.0001:
			return false
		for axis in 3:
			if delta.basis[axis].distance_to(Basis.IDENTITY[axis]) > 0.0001:
				return false
	return true


static func mount(gear: Held, motion: Take, entry: Dictionary, action: StringName, keys := -1) -> bool:
	var hold := gear.stance
	if not motion.prepare(gear.wearer.visual, gear.wearer.actor, entry.path, entry.sha256):
		return false
	if motion.action != action or motion.rig != hold.rig or motion.skin != hold.skin or \
			motion.reference != hold.reference or motion.calibration != hold.calibration or motion.tick != hold.tick:
		return false
	if keys >= 0 and roundi(motion.animation.length * Take.RATE) + 1 != keys:
		return false
	if not motion.mount(gear.wearer.visual):
		return false
	hold.begin()
	var pose := capture(hold.rig)
	motion.begin()
	var ok := matches(motion.rig, pose)
	motion.seek(motion.animation.length)
	ok = ok and matches(motion.rig, pose)
	hold.begin()
	return ok and gear._align()
