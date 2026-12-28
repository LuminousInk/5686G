extends RefCounted
## Interrupt one action at its evaluated pose. Rejoin the measured hold
## without completing an interrupted reload, attack, or second reaction.

const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Join = preload("res://tests/mutant_lab/take_join.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const Lane = preload("res://tests/mutant_lab/approach_lane.gd")
const Fall = preload("res://tests/mutant_lab/fall_player.gd")

var track: Fall
var previous: Take
var path: Join
var phase := 0.0
var frames := 0
var since := 0
var stride: Stride
var lane: Lane
var walking := 0
var tick := 0
var waiting := false
var settled := false
var dial := 0.0
var catch_angle := 0.0


func coast(course: Stride, route: Lane, elapsed: int, end: int) -> void:
	# If necessary, finish the checked path to a planted stance. No shots or
	# fresh motion orders are permitted from the moment of the terminal hit.
	if elapsed > 0 and elapsed < end:
		stride = course
		lane = route
		walking = elapsed
		frames = end - elapsed


func start(motion: Fall, gun: Fire) -> void:
	track = motion
	var reaction := gun.reaction
	if gun.reload_phase > 0.0 and gun.reload_phase < 1.0:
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
		var time := minf((walking + since) / float(Fire.HZ), stride.motion.animation.length)
		var offset := stride.offset(time)
		if not is_finite(offset):
			return false
		gear.wearer.body.global_position = lane.start + lane.axis * offset
		if not stride.sample(time, clock, distance):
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
