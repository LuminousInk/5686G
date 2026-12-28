extends RefCounted
## One terminal body take. A private track contains sampled rigid-body motion
## in the actor's visual frame. It grants no pickup, ammo, damage or reward.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Parts = preload("res://tests/mutant_lab/release_parts.gd")
const FORMAT := "mutant-lab-release-1"
const RATE := 4 * Take.RATE
const STRIDE := RATE / 60
const FIELDS := ["format", "rate", "loadout", "take", "step", "impact", "back", "flight", "indices", "report"]

var gear: Held
var motion := Take.new()
var parts := Parts.new()
var flight: Array[Transform3D] = []
var release := 0
var impact := 0
var ground := Vector3.INF
var landing := 0
var duration := 0
var handoff_error := 0.0
var ready := false


static func _frame(row: Array) -> Transform3D:
	var q := Quaternion(row[3], row[4], row[5], row[6]).normalized()
	return Transform3D(Basis(q), Vector3(row[0], row[1], row[2]))


static func valid(data: Dictionary, pin: String) -> bool:
	if data.size() != FIELDS.size() + 1 + int(data.has("contact")) or not data.has_all(FIELDS):
		return false
	if not data.format is String or data.format not in [FORMAT, Parts.WHOLE]:
		return false
	if data.format == Parts.WHOLE:
		if not data.has("contact") or not Take._digest(data.get("controls")):
			return false
	elif not data.get("groups") is Array or data.groups.size() < Parts.COUNT:
		return false
	if data.has("contact") and not Take._vector(data.contact, 3):
		return false
	if not Take._digest(data.loadout) or data.loadout != pin or not Source._reference(data.take):
		return false
	if not Source._reference(data.report):
		return false
	if not Take._integer(data.rate, RATE + 1) or data.rate != RATE or not Take._digest(data.indices):
		return false
	for field in ["step", "impact", "back"]:
		if not Take._integer(data[field], RATE * 10 + 1):
			return false
	if data.step < STRIDE or int(data.step) % STRIDE != 0 or data.back <= data.step:
		return false
	if not data.flight is Array:
		return false
	if data.flight.size() < 2 or data.step + data.flight.size() > RATE * 10 + 1:
		return false
	if data.impact <= data.step or data.impact >= data.step + data.flight.size():
		return false
	var prior := Transform3D.IDENTITY
	for i in data.flight.size():
		var row: Variant = data.flight[i]
		if not Take._vector(row, 7):
			return false
		var q := Quaternion(row[3], row[4], row[5], row[6])
		if absf(q.length_squared() - 1.0) > 0.0001:
			return false
		var frame := _frame(row)
		if frame.origin.length() > 10.0:
			return false
		if i > 0 and (prior.origin.distance_to(frame.origin) > 0.05 or \
				q.angle_to(prior.basis.get_rotation_quaternion()) > 0.10):
			return false
		prior = frame
	if data.format == Parts.WHOLE and not prior.is_equal_approx(_frame(data.flight[-2])):
		return false
	return true


static func binding(held: Held, data: Dictionary, report: Dictionary) -> bool:
	if not report.get("action") is String or report.action != "defeat" or not report.get("result") is Dictionary:
		return false
	if data.format == Parts.WHOLE:
		if not held.rotor or not Take._digest(report.get("release_sha256")) or report.release_sha256 != data.controls:
			return false
		if not Take._integer(report.get("release_tick"), Take.RATE * 10) or report.release_tick * 4 != data.step:
			return false
		var error: Variant = report.result.get("relative_hand_error")
		if not Take._scalar(error) or error < 0.0 or error >= 0.0002:
			return false
	elif report.has("release_sha256"):
		return false
	var support: Variant = report.result.get("support")
	if not support is Dictionary or not Take._integer(support.get("back_contact_tick"), RATE * 10 + 1):
		return false
	return report.get("take_sha256") is String and report.take_sha256 == data.take.sha256 and \
			report.get("hold_sha256") is String and report.hold_sha256 == held.stance_pin and \
			report.get("kit_sha256") is String and report.kit_sha256 == held.wearer.fit.settings_pin and \
			support.back_contact_tick == data.back


func _mount(data: Dictionary) -> bool:
	var hold := gear.stance
	if not motion.prepare(gear.wearer.visual, gear.wearer.actor, data.take.path, data.take.sha256):
		return false
	if motion.action != &"defeat" or motion.rig != hold.rig or motion.skin != hold.skin or \
			motion.reference != hold.reference or motion.calibration != hold.calibration or motion.tick != hold.tick:
		return false
	duration = roundi(motion.animation.length * RATE)
	if duration % STRIDE != 0 or landing > duration - STRIDE or release + flight.size() - 1 > duration:
		return false
	if not motion.mount(gear.wearer.visual):
		return false
	hold.begin()
	var start := Bridge.capture(hold.rig)
	motion.begin()
	if not Bridge.matches(motion.rig, start):
		return false
	for tick in range(0, release + 1, 4):
		motion.seek(tick / float(RATE))
		if not gear._align():
			return false
	var delta := flight[0].affine_inverse() * gear.carrier.transform
	handoff_error = delta.origin.length()
	if handoff_error > 0.0001 or delta.basis.get_rotation_quaternion().angle_to(Quaternion.IDENTITY) > 0.002:
		return false
	motion.seek((duration - STRIDE) / float(RATE))
	var stop := Bridge.capture(motion.rig)
	motion.seek(motion.animation.length)
	return Bridge.matches(motion.rig, stop) and not Bridge.matches(motion.rig, start)


static func covered(report: Dictionary, bounds: Array) -> bool:
	# These extrema include the display mesh and dressed body at every native
	# subframe. The free prop and moving rotor still require a separate sweep.
	var measured: Variant = report.result.get("bounds")
	if not measured is Dictionary or not Take._vector(bounds, 4):
		return false
	for key in ["actor", "outfit"]:
		var pair: Variant = measured.get(key)
		if not pair is Array or pair.size() != 2 or not Take._vector(pair[0], 3) or not Take._vector(pair[1], 3):
			return false
		for axis in 3:
			if pair[0][axis] >= pair[1][axis]:
				return false
		if pair[0][0] < -bounds[0] or pair[1][0] > bounds[0] or pair[0][1] < -0.001 or \
				pair[1][1] > bounds[1] or pair[0][2] < -bounds[2] or pair[1][2] > bounds[3]:
			return false
	return true


func attach(held: Held, path: String, pin: String, cache: Dictionary, bounds: Array = []) -> bool:
	if gear or not held or not held.intact():
		return false
	var data := Take.read(path, pin)
	if not valid(data, held.loadout_pin):
		return false
	var report := Take.read(data.report.path, data.report.sha256)
	if not binding(held, data, report) or (not bounds.is_empty() and not covered(report, bounds)):
		return false
	gear = held
	release = int(data.step)
	impact = int(data.impact)
	landing = int(data.back)
	for row in data.flight:
		flight.append(_frame(row))
	ground = Vector3.INF
	if data.has("contact"):
		var mark := Vector3(data.contact[0], data.contact[1], data.contact[2])
		ground = flight[impact - release] * mark
		if not ground.is_finite() or ground.length() > 10.0 or absf(ground.y + gear.wearer.fit.lift) > 0.0031:
			detach()
			return false
	if not _mount(data) or not parts.mount(gear, data, cache):
		detach()
		return false
	ready = true
	if not restore(0.0, 0.0):
		detach()
		return false
	return true


func intact() -> bool:
	return ready and gear and gear.intact() and is_instance_valid(motion.player) and parts.intact(gear)


func _hand(index: int, relative: Transform3D) -> Transform3D:
	var wrist := relative * motion.rig.get_bone_global_pose(gear.joints[index])
	return wrist.orthonormalized() * gear.references[index].inverse()


func sample(tick: int, clock: float, distance: float) -> bool:
	if not intact() or tick < 0 or tick > duration or not is_finite(clock) or not is_finite(distance) or distance < 0:
		return false
	# A seek is absolute. Pauses and replay cannot restart a physics drop.
	if tick == 0:
		motion.begin()
	else:
		motion.seek(tick / float(RATE))
	if tick < release:
		if parts.separated:
			parts.display(false)
		if not gear._align():
			return false
	else:
		if not parts.whole:
			var relative := gear.wearer.visual.global_transform.affine_inverse() * motion.rig.global_transform
			for side in 2:
				var frame := _hand(side, relative)
				if not frame.is_finite():
					return false
				parts.pieces[side].transform = frame * parts.neutral
		gear.carrier.transform = flight[mini(tick - release, flight.size() - 1)]
		if not parts.separated:
			parts.display(true)
	var strength := 1.0 - smoothstep(float(release), float(landing), float(tick))
	return gear.wearer.heat.sample(clock, distance, strength)


func restore(clock: float, distance: float) -> bool:
	if not intact():
		return false
	parts.display(false)
	gear.stance.begin()
	return gear.sample(0.0, clock, distance)


func detach() -> void:
	ready = false
	parts.detach()
	if gear and gear.intact() and gear.wearer.visual.is_inside_tree():
		gear.stance.begin()
		gear.sample(0.0, maxf(gear.last_clock, 0.0), maxf(gear.last_distance, 0.0))
	if is_instance_valid(motion.player):
		motion.player.free()
	motion = Take.new()
	parts = Parts.new()
	flight.clear()
	gear = null
