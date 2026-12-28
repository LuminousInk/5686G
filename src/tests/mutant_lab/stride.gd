extends RefCounted
## An equipped rehearsal in the actor's local +Z direction. The caller owns
## clearance, displacement and the physics tick. No world or combat mutation.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const FORMAT := "mutant-lab-stride-1"
const FIELDS := ["format", "action", "take", "stance", "forward"]
var gear: Held
var motion := Take.new()
var forward := PackedFloat64Array()
var ready := false


static func valid(data: Dictionary, stance_pin: String) -> bool:
	if data.size() != FIELDS.size() or not data.has_all(FIELDS) or not data.format is String or data.format != FORMAT:
		return false
	if not Take._digest(data.stance) or data.stance != stance_pin or not Source._reference(data.take):
		return false
	if not data.action is String or data.action not in ["patrol", "rush"] or not data.forward is Array:
		return false
	var steps: Array = data.forward
	if steps.size() < 3 or steps.size() > 10 * Take.RATE + 1:
		return false
	var previous := 0.0
	for value in steps:
		if not Take._scalar(value) or value < previous or value - previous > 0.1:
			return false
		previous = float(value)
	return steps[0] == 0.0 and steps[-1] > 0.0


func _stance() -> Array[Transform3D]:
	var pose: Array[Transform3D] = []
	for i in motion.rig.get_bone_count():
		pose.append(motion.rig.get_bone_pose(i))
	return pose


func _matches(hold: Array[Transform3D]) -> bool:
	for i in hold.size():
		var delta := hold[i].affine_inverse() * motion.rig.get_bone_pose(i)
		if not delta.is_finite() or delta.origin.length() > 0.0001:
			return false
		for axis in 3:
			if delta.basis[axis].distance_to(Basis.IDENTITY[axis]) > 0.0001:
				return false
	return true


func _check_ends(data: Dictionary) -> bool:
	var entry: Dictionary = data.take
	var hold := gear.stance
	if not motion.prepare(gear.wearer.visual, gear.wearer.actor, entry.path, entry.sha256):
		return false
	if motion.action != StringName(data.action) or motion.rig != hold.rig or motion.skin != hold.skin or \
			motion.reference != hold.reference or motion.calibration != hold.calibration or motion.tick != hold.tick:
		return false
	if roundi(motion.animation.length * Take.RATE) + 1 != data.forward.size():
		return false
	if not motion.mount(gear.wearer.visual):
		return false
	# Extra leg tracks may be absent from the stance. Compare the entire
	# evaluated skeleton at each seam, including channels without keys.
	hold.begin()
	var pose := _stance()
	motion.begin()
	var ok := _matches(pose)
	motion.seek(motion.animation.length)
	ok = ok and _matches(pose)
	hold.begin()
	return ok and gear._align()


func attach(held: Held, path: String, pin: String) -> bool:
	if gear or not held or not held.intact():
		return false
	var data := Take.read(path, pin)
	if not valid(data, held.stance_pin):
		return false
	gear = held
	if not _check_ends(data):
		detach()
		return false
	forward = PackedFloat64Array(data.forward)
	ready = true
	return true


func offset(seconds: float) -> float:
	if not ready or not is_finite(seconds) or seconds < 0.0 or seconds > motion.animation.length:
		return NAN
	var t := clampf(seconds * Take.RATE, 0.0, float(forward.size() - 1))
	var k := mini(floori(t), forward.size() - 2)
	return lerpf(forward[k], forward[k + 1], t - k)


func sample(seconds: float, clock: float, distance: float) -> bool:
	if not ready or not is_instance_valid(motion.player) or not is_finite(offset(seconds)):
		return false
	return gear._sample(motion, seconds, clock, distance)


func restore(clock: float, distance: float) -> bool:
	if not ready or not gear.intact() or not gear.wearer.visual.is_inside_tree():
		return false
	gear.stance.begin()
	return gear.sample(0.0, clock, distance)


func detach() -> void:
	# Scene teardown may run after exit. Palm alignment reads world transforms.
	if ready and gear.intact() and gear.wearer.visual.is_inside_tree():
		restore(maxf(0.0, gear.last_clock), gear.last_distance)
	if is_instance_valid(motion.player):
		motion.player.free()
	ready = false
	motion = Take.new()
	gear = null
	forward.clear()
