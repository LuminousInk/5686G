extends RefCounted
## A pinned equipped loop. Stop along its measured path from any phase before
## the first stride. Only the approved control take changes the pose.

const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const RATE := 480

var motion := Take.new()
var path := Join.new()
var gear: Held
var period := 0
var seed := 0
var rate := 0
var phase := 0.0
var origin := 0.0


func _measure() -> bool:
	motion.begin()
	for key in period / (RATE / Take.RATE) + 1:
		motion.seek(float(key) / Take.RATE)
		if not gear._align():
			return false
		path.add(gear.carrier.transform * gear.emitter.position)
	return true


func attach(item: Held, entry: Dictionary, ticks: int, i: int, count: int) -> bool:
	if gear or not item or ticks <= 0 or ticks % (RATE / Take.RATE) or i < 0 or i >= count:
		return false
	gear = item
	period = ticks
	# Stagger phases and vary breathing speed without leaving the measured
	# subframes. Eight subframes per step is the source playback rate.
	seed = floori(period * (i + 0.5) / count)
	rate = 7 + i % 3
	var keys := period / (RATE / Take.RATE) + 1
	var ok := Bridge.mount(gear, motion, entry, &"idle", keys) and _measure()
	gear.stance.begin()
	if not gear._align() or not ok:
		detach()
		return false
	return true


func intact() -> bool:
	return gear and gear.intact() and is_instance_valid(motion.player)


func pose(at: float, time: float, distance: float) -> bool:
	if not intact() or not is_finite(at) or at < 0 or at > 1:
		return false
	phase = at
	return gear._sample(motion, at * motion.animation.length, time, distance)


func cycle(tick: int, time: float, distance: float, offset := 0) -> bool:
	if tick < 0 or not intact():
		return false
	if tick == 0:
		motion.begin()
	var sample := (seed + tick * rate - offset) % period
	return pose(float(sample) / period, time, distance)


func begin_return() -> int:
	origin = phase
	return steps_to_hold()


func steps_to_hold() -> int:
	if phase == 0 or phase == 1:
		return 0
	# Give the counterturn time to read even if the muzzle barely moves.
	return maxi(path.duration(phase), ceili(minf(phase, 1.0 - phase) * 20))


func return_to_hold(progress: float, time: float, distance: float) -> bool:
	if not intact() or progress < 0 or progress > 1:
		return false
	if progress == 0:
		motion.begin()
	return pose(path.retract(origin, progress), time, distance)


func detach() -> void:
	if is_instance_valid(motion.player):
		motion.player.free()
	motion = Take.new()
	path = Join.new()
	gear = null
	period = 0
	phase = 0
