extends RefCounted
## Occupied hands carry the item through the strike. Identify its contact
## by the original imported edge, independent of the muzzle marker.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const Surface = preload("res://tests/mutant_lab/sweep_surface.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const RATE := 480
const STEP := RATE / 60
const FIELDS := ["loadout", "surface", "edge", "weight", "tick", "carrier", "station",
		"position", "gap_mm", "peak_sample"]
const RADIUS := 0.32
const HEIGHT := 1.8
const REACH := 2.45

var gear: Held
var motion := Take.new()
var path := Join.new()
var station := Vector3.ZERO
var local := Vector3.ZERO
var impact := 0
var duration := 0
var ready := false


static func valid(row: Dictionary, pin: String, ticks: int) -> bool:
	if row.size() != FIELDS.size() or not row.has_all(FIELDS):
		return false
	if not Take._digest(row.loadout) or row.loadout != pin or not Take._digest(row.surface):
		return false
	if not row.edge is Array or row.edge.size() != 2:
		return false
	if not Take._integer(row.edge[0], Surface.MAX_POINTS) or not Take._integer(row.edge[1], Surface.MAX_POINTS):
		return false
	if row.edge[0] == row.edge[1] or not Take._scalar(row.weight) or row.weight < 0 or row.weight > 1:
		return false
	if not Take._integer(row.tick, ticks / STEP) or row.tick < 15 or (row.tick + 6) * STEP > ticks:
		return false
	if not Take._integer(row.peak_sample, ticks + 1) or not Take._vector(row.station, 2):
		return false
	if not Take._scalar(row.gap_mm) or row.gap_mm < 0 or row.gap_mm >= 2:
		return false
	if not Take._vector(row.position, 3) or not Take._vector(row.carrier, 3):
		return false
	var mark := Vector2(row.station[0], row.station[1])
	return mark.x > RADIUS and mark.y > 0 and mark.length() < REACH


func _bind(row: Dictionary) -> bool:
	var surface := Surface.new()
	if not surface.collect(gear) or surface.digest() != row.surface:
		return false
	var a := int(row.edge[0])
	var b := int(row.edge[1])
	if not surface.edge(a, b):
		return false
	local = surface.vertices[a].lerp(surface.vertices[b], row.weight)
	station = Vector3(row.station[0], 0, row.station[1])
	impact = int(row.tick) * STEP
	path.turnaround = float(impact) / duration
	return local.distance_to(Held._vector(row.carrier)) < 0.00001


func _measure(row: Dictionary) -> bool:
	var stride := RATE / Take.RATE
	var expected := Held._vector(row.position)
	var height := expected.y + gear.wearer.fit.lift
	if height < RADIUS or height > HEIGHT - RADIUS:
		return false
	motion.begin()
	var prior: Array[Quaternion] = []
	for j in motion.rig.get_bone_count():
		prior.append(motion.rig.get_bone_pose_rotation(j))
	for tick in range(0, duration + 1, stride):
		motion.seek(minf(float(tick) / RATE, motion.animation.length))
		if not gear._align():
			return false
		var carrier := gear.carrier.transform
		# A joint can keep turning while the marker nearly stops. Measure
		# the arc at a one-metre radius so a 6 cm step also limits rotation.
		var angular := 0.0
		for j in prior.size():
			var current := motion.rig.get_bone_pose_rotation(j)
			angular = maxf(angular, current.angle_to(prior[j]))
			prior[j] = current
		path.add(carrier * gear.emitter.position, angular)
		var v := carrier * local
		var margin := Vector2(v.x - station.x, v.z - station.z).length() - RADIUS
		if margin < -0.00001 or (tick < impact / 2 and margin < 0.05):
			return false
		if tick == impact:
			if v.distance_to(expected) > 0.00002 or absf(margin - row.gap_mm * 0.001) > 0.00002:
				return false
	return true


func attach(item: Held, row: Dictionary, take: Dictionary, ticks: int) -> bool:
	if gear or not item or ticks % STEP or not valid(row, item.loadout_pin, ticks):
		return false
	gear = item
	duration = ticks
	if not _bind(row) or not Bridge.mount(gear, motion, take, &"sweep", ticks / (RATE / Take.RATE) + 1):
		detach()
		return false
	ready = _measure(row)
	# A rejected station may have left the carrier at the contact pose.
	# Always restore both the rig and the carrier before returning.
	gear.stance.begin()
	var restored := gear._align()
	if not ready or not restored:
		detach()
		return false
	return true


func intact() -> bool:
	return ready and gear.intact() and is_instance_valid(motion.player)


func can_begin() -> bool:
	return intact() and Surface.neutral(gear)


func point() -> Vector3:
	return gear.carrier.global_transform * local


func target() -> Vector3:
	var wearer := gear.wearer
	return wearer.body.global_position + wearer.visual.global_basis.orthonormalized() * station


func sample(tick: int, clock: float, distance: float) -> bool:
	if tick < 0 or tick > duration or not can_begin():
		return false
	if tick == 0:
		motion.begin()
	var time := minf(float(tick) / RATE, motion.animation.length)
	return gear._sample(motion, time, clock, distance)


func restore(clock: float, distance: float) -> bool:
	if not intact():
		return false
	gear.stance.begin()
	return gear.sample(0, clock, distance)


func detach() -> void:
	ready = false
	if is_instance_valid(motion.player):
		motion.player.free()
	motion = Take.new()
	gear = null
	path = Join.new()
