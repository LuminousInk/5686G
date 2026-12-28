extends RefCounted
## Exhaustive phase checks after the real firing and reload path has passed.
## Seed each possible interruption independently, then use real physics ticks.

const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Reaction = preload("res://tests/mutant_lab/armed_reaction.gd")

var runs := 0
var ticks := 0
var peak_retraction := 0.0
var peak_entry := 0.0
var peak_return := 0.0
var peak_drift := 0.0


func _case(gun: Fire, refill: bool, at: int, strong: bool, pose: Array[Transform3D], home: Vector3) -> bool:
	var reaction := gun.reaction
	var gear := gun.gear
	var count := 0 if refill else gun.capacity - 1
	gun.state = &"reload" if refill else &"burst"
	gun.elapsed = at
	gun.tick += gun.interval + 1
	gun.fired_at = gun.tick - (gun.interval if refill else at)
	gun.cooldown = 0 if refill else gun.interval - at
	gun.rounds = count
	if not gun._pose() or not gun.react(strong) or gun.state != &"stagger":
		return false
	var lead := gun.return_ticks + reaction.lead
	var duration := Reaction.duration(reaction.current)
	if gun.cooldown != lead + duration:
		return false
	var previous := gear.emitter.global_position
	for i in lead + duration:
		if not gun.advance(false) or gun.rounds != count or gun.cycles > 0:
			return false
		var expected := &"idle" if i == lead + duration - 1 else &"stagger"
		if gun.state != expected or gun.cooldown != lead + duration - 1 - i:
			return false
		var now := gear.emitter.global_position
		var length := previous.distance_to(now)
		if not is_finite(length):
			return false
		if i < lead:
			peak_retraction = maxf(peak_retraction, length)
			if i == lead - 1 and now.distance_to(home) >= 0.001:
				return false
		elif i == lead:
			peak_entry = maxf(peak_entry, length)
		elif i == lead + duration - 1:
			peak_return = maxf(peak_return, length)
		peak_drift = maxf(peak_drift, gear.drift)
		previous = now
		ticks += 1
	runs += 1
	return not reaction.current and previous.distance_to(home) < 0.001 and Bridge.matches(gear.stance.rig, pose)


func run(gun: Fire) -> bool:
	if gun.state != &"idle" or not gun.gear.reload_take or not gun.reaction or gun.cycles != 0:
		return false
	var pose := Bridge.capture(gun.gear.stance.rig)
	var home := gun.gear.emitter.global_position
	for refill in [false, true]:
		var length := Fire.RELOAD if refill else gun.interval
		for i in length:
			for strong in [false, true]:
				if not _case(gun, refill, i, strong, pose, home):
					push_error("Interruption failed at phase %d, refill=%s, strong=%s" % [i, refill, strong])
					return false
	return true


func limit() -> bool:
	print("Retractions=%d ticks=%d peak_mm=%.3f entry_mm=%.3f return_mm=%.3f drift_mm=%.6f" % [
		runs, ticks, peak_retraction * 1000, peak_entry * 1000, peak_return * 1000, peak_drift * 1000])
	return runs > 0 and maxf(peak_retraction, maxf(peak_entry, peak_return)) < 0.061 and peak_drift < 0.001
