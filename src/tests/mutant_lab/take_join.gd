extends RefCounted
## Adjacent poses must write the same bones and agree where playback changes.
## Otherwise an omitted track can leave a shoulder at the previous angle.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const RAMP := 0.16
var travel := PackedFloat32Array()
var previous := Vector3.ZERO
var turnaround := -1.0


func add(point: Vector3, minimum := 0.0) -> void:
	# Keep a small positive span at each dwell so the inverse is single valued.
	var span := maxf(previous.distance_to(point), minimum)
	var next := travel[-1] + span + 0.0005 if not travel.is_empty() else 0.0
	travel.append(next)
	previous = point


func _distance(phase: float) -> float:
	var sample := clampf(phase, 0.0, 1.0) * (travel.size() - 1)
	var index := mini(floori(sample), travel.size() - 2)
	return lerpf(travel[index], travel[index + 1], sample - index)


func _end(phase: float, here: float) -> float:
	# Never advance a cancelled windup through its contact pose. Ordinary
	# reversible motions still use the shorter arc to a verified endpoint.
	if turnaround >= 0.0:
		return travel[-1] if phase >= turnaround else 0.0
	return travel[-1] if here > travel[-1] * 0.5 else 0.0


func duration(phase: float) -> int:
	var here := _distance(phase)
	var metres := absf(_end(phase, here) - here)
	return maxi(1, ceili(metres / (0.06 * (1.0 - RAMP))))


static func ramp(time: float) -> float:
	var t := clampf(time, 0.0, 1.0)
	if t < RAMP:
		return 0.5 * t * t / (RAMP * (1.0 - RAMP))
	if t > 1.0 - RAMP:
		return 1.0 - 0.5 * (1.0 - t) * (1.0 - t) / (RAMP * (1.0 - RAMP))
	return (t - RAMP * 0.5) / (1.0 - RAMP)


func retract(phase: float, time: float) -> float:
	# Both endpoints were checked against the hold. Stay on this measured
	# gesture, preserving the tested hand and armor poses.
	var here := _distance(phase)
	var end := _end(phase, here)
	var at := lerpf(here, end, ramp(time))
	var upper := clampi(travel.bsearch(at), 1, travel.size() - 1)
	var subframe := inverse_lerp(travel[upper - 1], travel[upper], at)
	return (upper - 1.0 + subframe) / (travel.size() - 1)


static func _same(a: Variant, b: Variant) -> bool:
	if a is Vector3 and b is Vector3:
		var from: Vector3 = a
		return from.distance_squared_to(b) < 0.0000000001
	if a is Quaternion and b is Quaternion:
		var start: Quaternion = a
		var end: Quaternion = b
		# Opposite quaternion signs represent the same orientation.
		return minf((start - end).length_squared(), (start + end).length_squared()) < 0.00000001
	return false


static func aligned(a: Animation, b: Animation) -> bool:
	if not a or not b or not a.get_track_count() or a.get_track_count() != b.get_track_count():
		return false
	for i in a.get_track_count():
		var j := b.find_track(a.track_get_path(i), a.track_get_type(i))
		if j < 0:
			return false
		var left := a.track_get_key_count(i) - 1
		var right := b.track_get_key_count(j) - 1
		if left < 1 or right < 1:
			return false
		var rest = a.track_get_key_value(i, 0)
		if not _same(rest, a.track_get_key_value(i, left)) or \
				not _same(rest, b.track_get_key_value(j, 0)) or not _same(rest, b.track_get_key_value(j, right)):
			return false
	return true


static func matches(a: Take, b: Take) -> bool:
	return a and b and a.rig == b.rig and a.skin == b.skin and a.reference == b.reference and \
			a.tick == b.tick and a.calibration == b.calibration and aligned(a.animation, b.animation)
