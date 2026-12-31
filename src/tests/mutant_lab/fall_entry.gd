extends RefCounted
## Interrupt one action at its evaluated pose. Rejoin the measured hold
## without completing an interrupted reload, attack, or second reaction.

const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const Lane = preload("res://tests/mutant_lab/approach_lane.gd")
const Fall = preload("res://tests/mutant_lab/fall_player.gd")
const Bank = preload("res://tests/mutant_lab/brake_bank.gd")
const Effects = preload("res://tests/mutant_lab/volley_fx.gd")
const Guard = preload("res://tests/mutant_lab/guard_track.gd")

var track: Fall
var previous: Take
var path: Join
var phase := 0.0
var frames := 0
var since := 0
var stride: Stride
var lane: Lane
var walking := 0
var bank: Bank
var segment: Bank.Segment
var tick := 0
var waiting := false
var settled := false
var dial := 0.0
var catch_angle := 0.0


func from_guard(guard: Guard, remaining: int) -> void:
	# A terminal contact may interrupt a deferred idle or a partial return.
	previous = guard.motion
	path = guard.path
	phase = guard.displayed
	frames = maxi(frames, remaining)


func coast(course: Stride, route: Lane, elapsed: int, end: int, stops: Bank = null) -> void:
	# If necessary, finish the checked path to a planted stance. No shots or
	# fresh motion orders are permitted from the moment of the terminal hit.
	if elapsed > 0 and elapsed < end:
		stride = course
		lane = route
		walking = elapsed
		frames = end - elapsed
		if stops:
			bank = stops
			segment = bank.choose(elapsed)
			if segment:
				frames = segment.entry - elapsed + segment.duration()


func offset() -> float:
	var at := walking + mini(since, frames)
	if segment and at >= segment.entry:
		return segment.forward[(at - segment.entry) * Bank.STEP]
	return stride.offset(minf(at / float(Fire.HZ), stride.motion.animation.length))


func _walk(clock: float, distance: float) -> bool:
	var body := track.gear.wearer.body
	var at := walking + since
	var travel := offset()
	if not is_finite(travel):
		return false
	body.global_position = lane.start + lane.axis * travel
	if segment and at >= segment.entry:
		var local := at - segment.entry
		# If the hit arrived exactly at the boundary, the incoming stride
		# already supplied its first pose. Activate the indexed bank now.
		if local == 1 and walking == segment.entry:
			bank.motion.begin()
		return bank.sample(segment, local, clock, distance)
	var time := minf(at / float(Fire.HZ), stride.motion.animation.length)
	return stride.sample(time, clock, distance)


func start(motion: Fall, gun: Fire) -> void:
	track = motion
	var reaction := gun.reaction
	if gun.melee.track:
		previous = gun.melee.track.motion
		path = gun.melee.track.path
		phase = gun.melee.phase
	elif gun.reload_phase > 0.0 and gun.reload_phase < 1.0:
		previous = gun.gear.reload_take
		path = gun.gear.return_path
		phase = gun.reload_phase
	elif reaction.current and reaction.age > 0:
		previous = reaction.current
		path = reaction.flinch_path if previous == reaction.short else reaction.stagger_path
		phase = reaction.age / float(reaction.duration(previous))
	else:
		previous = gun.gear.stance
		path = reaction.recoil
		phase = reaction.phase if reaction.current else clampf(float(gun.tick - gun.fired_at) / gun.interval, 0.0, 1.0)
	if phase > 0.0 and phase < 1.0:
		frames = path.duration(phase)
	var meter := gun.gear.meter
	if meter:
		dial = meter.angle
		catch_angle = meter.STEP * (gun.cycles % 3)
		# Bound the peak slope of the smoothstep interpolation to 0.18 rad/tick.
		frames = maxi(frames, ceili(1.5 * absf(dial - catch_angle) / 0.18))
		meter.cancel(dial, catch_angle, 0.0)


func _return(clock: float, distance: float) -> bool:
	var gear := track.gear
	if gear.meter:
		gear.meter.cancel(dial, catch_angle, float(since) / frames)
	if stride:
		if not _walk(clock, distance):
			return false
	else:
		var time := minf(previous.animation.length, path.retract(phase, since / float(frames)) * previous.animation.length)
		if not gear._sample(previous, time, clock, distance):
			return false
	return since < frames or track.sample(0, clock, distance)


func advance(clock: float, distance: float) -> bool:
	if not track.intact():
		return false
	if waiting or settled:
		return true
	if since == 0 and frames == 0 and not track.sample(0, clock, distance):
		return false
	since += 1
	if since <= frames:
		return _return(clock, distance)
	tick = mini(tick + Fall.STRIDE, track.duration)
	settled = tick == track.duration
	return track.sample(tick, clock, distance)


## Emit each completed physical event once on the first eligible actor tick.
func report(i: int, before: int, pool: Effects, emit: Callable) -> void:
	var gear := track.gear
	var center := gear.positions[0].lerp(gear.positions[1], 0.5)
	if before < track.release and tick >= track.release:
		emit.call(i, &"release", gear.wearer.visual.global_transform * (track.flight[0] * center))
	if before < track.impact and tick >= track.impact:
		var mark := gear.carrier.global_transform * center
		if track.ground.is_finite():
			mark = gear.wearer.visual.global_transform * track.ground
		mark.y = gear.wearer.body.global_position.y
		if track.ground.is_finite():
			pool.burst("metal", mark, Vector3.UP)
		emit.call(i, &"equipment_floor", mark)
	if before < track.landing and tick >= track.landing:
		var body := gear.wearer.body
		var at := body.global_position
		if gear.wearer.fit.bindings.has("chest"):
			var joint := track.motion.skin.get_bind_bone(int(gear.wearer.fit.bindings.chest))
			at = track.motion.rig.global_transform * track.motion.rig.get_bone_global_pose(joint).origin
		at.y = body.global_position.y
		pool.burst("dirt", at, Vector3.UP)
		emit.call(i, &"body_floor", at)
