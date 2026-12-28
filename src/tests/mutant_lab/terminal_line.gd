extends "res://tests/mutant_lab/health_line.gd"
## A session terminal hit owns cancellation. Presentation may take longer.
## All physics queries are made on step or on a physics input, never from hurt.

const FallSet = preload("res://tests/mutant_lab/fall_set.gd")
const Entry = preload("res://tests/mutant_lab/fall_entry.gd")
const Area = preload("res://tests/mutant_lab/landing_area.gd")
const Brakes = preload("res://tests/mutant_lab/brake_set.gd")
var falls := FallSet.new()
var stops := Brakes.new()
var entries: Array[Entry] = []
var contact_amount := 0
var contact_delay := 0
var next_contact := 0


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage):
		return false
	var plan := Take.read(path, pin)
	if not FallSet.valid(plan):
		issue = "Check the private landing index."
		return false
	if not super.open(parent, plan.reaction.path, plan.reaction.sha256):
		return false
	if not falls.mount(arsenal.items, plan):
		issue = "The landing tracks do not match the verified equipment."
		close()
		return false
	if plan.has("stops") and not stops.mount(course, walks, runs, plan.stops):
		issue = "Check both stop sets against the running and walking tracks."
		close()
		return false
	var profile: Dictionary = game.data("items/weapons").weapons[0]
	contact_amount = int(profile.game_damage)
	contact_delay = int(profile.cooldown_ticks)
	for i in 4:
		course.envelope[i] = maxf(course.envelope[i], falls.bounds[i])
	if stops.ready:
		course.envelope[2] += Brakes.Bank.MARGIN
		course.envelope[3] += Brakes.Bank.MARGIN
	var travel := maxf(walks[0].forward[-1], runs[0].forward[-1])
	if contact_amount < 1 or contact_delay < 1 or not Lane.separate(course, guns.size(), travel) or not reset():
		issue = "Check the landing area and spacing for the entire cast."
		close()
		return false
	return true


func reset() -> bool:
	if stops.ready:
		for i in shooters.size():
			if not stops.intact(i):
				return false
	for track in falls.tracks:
		if not track.restore(0.0, LANE):
			return false
	entries.clear()
	entries.resize(falls.tracks.size())
	next_contact = 0
	return super.reset()


func accepts_pointer() -> bool:
	return super.accepts_pointer() or (stops.ready and _can_trace())


func point(origin: Vector3, end: Vector3, strong: bool) -> bool:
	# The tap is a test contact. Apply one existing damage amount at the
	# corresponding cadence without equipping a player weapon or spending ammo.
	if clock < next_contact or not accepts_pointer():
		return false
	if not receive_ray(origin, end, contact_amount, strong):
		return false
	next_contact = clock + contact_delay
	return true


func _reserve(i: int, turn := 0.0, distance := 0.0) -> Area:
	var area := Area.new()
	var facing := guns[i].gear.wearer.visual.global_basis.z.normalized().rotated(Vector3.UP, turn)
	var bounds: Array = course.envelope
	var entry := entries[i]
	if entry and entry.stride and entry.since < entry.frames:
		# The braking target can rock back onto the trailing foot. Retain the
		# entire original lane until both feet are planted.
		var travelled := (shooters[i].global_position - entry.lane.start).dot(entry.lane.axis)
		bounds = bounds.duplicate()
		bounds[2] += maxf(0.0, travelled)
		distance = maxf(distance, entry.lane.length - travelled)
	if not area.prepare(shooters[i], facing, distance, bounds):
		return null
	return area


func _separate(i: int, test: Area) -> bool:
	for j in guns.size():
		if i != j:
			var other := _reserve(j)
			if not other or not test.disjoint(other):
				return false
	return true


func _target(index: int) -> float:
	var wanted := super._target(index)
	if not active or entries.is_empty() or mode not in [&"aim", &"arrived"]:
		return wanted
	var current := guns[index].gear.wearer.body.rotation.y
	var turn := clampf(angle_difference(current, wanted), -TURN * STEP, TURN * STEP)
	if absf(turn) < 0.00001:
		return wanted
	# A defeated neighbor has lost its collision layer. Preserve its physical
	# footprint even if a living neighbor tracks a dodging player.
	var area := _reserve(index, turn)
	if not area or not _separate(index, area) or not area.clear_path() or not area.supported():
		return current
	return wanted


func _path_clear(check_floor: bool) -> bool:
	if not super._path_clear(check_floor):
		return false
	if check_floor:
		for i in lanes.size():
			if _chosen(i):
				var area := _reserve(i, 0.0, lanes[i].length)
				if not area or not area.supported():
					return false
	return true


func _stop(i: int) -> void:
	var entry := Entry.new()
	entry.start(falls.tracks[i], guns[i])
	if _moving() and _chosen(i):
		var walking := mode == &"patrol"
		var bank: Brakes.Bank
		if stops.ready:
			bank = stops.patrol[i] if walking else stops.rush[i]
		entry.coast(walks[i] if walking else runs[i], lanes[i], elapsed - _delay(i), duration, bank)
	entries[i] = entry
	super._stop(i)


func _events(i: int, before: int) -> void:
	var entry := entries[i]
	var track := entry.track
	var gear := track.gear
	var center := gear.positions[0].lerp(gear.positions[1], 0.5)
	if before < track.release and entry.tick >= track.release:
		cue.emit(i, &"release", gear.wearer.visual.global_transform * (track.flight[0] * center))
	if before < track.impact and entry.tick >= track.impact:
		var mark := gear.carrier.global_transform * center
		if track.ground.is_finite():
			mark = gear.wearer.visual.global_transform * track.ground
		mark.y = gear.wearer.body.global_position.y
		if track.ground.is_finite():
			pool.burst("metal", mark, Vector3.UP)
		cue.emit(i, &"equipment_floor", mark)
	if before < track.landing and entry.tick >= track.landing:
		var body := gear.wearer.body
		var at := body.global_position
		if gear.wearer.fit.bindings.has("chest"):
			var joint := track.motion.skin.get_bind_bone(int(gear.wearer.fit.bindings.chest))
			at = track.motion.rig.global_transform * track.motion.rig.get_bone_global_pose(joint).origin
		at.y = body.global_position.y
		pool.burst("dirt", at, Vector3.UP)
		cue.emit(i, &"body_floor", at)


func _advance(i: int) -> bool:
	if not super._advance(i):
		return false
	if not receivers[i].stopped:
		return true
	var entry := entries[i]
	if not entry or not entry.track.intact():
		return false
	if entry.settled:
		return true
	var area := _reserve(i)
	if not area:
		return false
	var inspect := entry.since == 0 or entry.waiting
	entry.waiting = not area.clear_path() or (inspect and (not area.supported() or not _separate(i, area)))
	var distance := player.global_position.distance_to(shooters[i].global_position)
	var prior := entry.tick
	if not entry.advance(clock * STEP, distance):
		return false
	if prior != entry.tick:
		_events(i, prior)
	return true


func step(axis := 0.0) -> bool:
	if not active or entries.size() != shooters.size():
		return false
	for i in entries.size():
		if not falls.tracks[i].intact() or not stops.intact(i):
			return _lost(i)
	return super.step(axis)


func close() -> void:
	entries.clear()
	stops.close()
	falls.close()
	super.close()
