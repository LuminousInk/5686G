extends SceneTree
## Seed every interruptible action tick. Check the path back to the verified
## start of the fall, independently of the live damage and ground tests.

const Line = preload("res://tests/mutant_lab/terminal_line.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Entry = preload("res://tests/mutant_lab/fall_entry.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Reaction = preload("res://tests/mutant_lab/armed_reaction.gd")
var world := Node3D.new()
var team := Line.new()
var tests := 0
var ticks := 0
var peak_drift := 0.0
var peak_step := 0.0
var peak_angle := 0.0
var peak_dial := 0.0
var longest := 0
var faults := 0


func _initialize() -> void:
	call_deferred("_run")


func _pose(gun: Fire, action: StringName, elapsed: int) -> bool:
	gun.state = &"idle"
	gun.return_ticks = 0
	gun.tick = 200
	gun.elapsed = elapsed
	gun.fired_at = gun.tick - gun.interval
	var reaction := gun.reaction
	reaction.clear()
	match action:
		&"refill":
			gun.state = &"reload"
			gun.rounds = 0
		&"recoil":
			gun.state = &"burst"
			gun.fired_at = gun.tick - elapsed
			gun.rounds = gun.capacity - 1
		&"flinch", &"stagger":
			if elapsed == 0:
				return gun._pose() and gun.react(action == &"stagger")
			gun.state = &"stagger"
			reaction.request(action == &"stagger", 1.0)
			reaction.current.begin()
			reaction.age = elapsed - 1
			reaction.remaining -= reaction.age
		_:
			return false
	return gun._pose()


func _entry(i: int, pose: Array[Transform3D], home: Vector3) -> bool:
	var gun := team.guns[i]
	var gear := gun.gear
	var motion := team.falls.tracks[i]
	var old := gear.emitter.global_position
	gun._indicator()
	var prior_dial := gear.meter.angle if gear.meter else 0.0
	var entry := Entry.new()
	entry.start(motion, gun)
	if gear.meter and gear.meter.angle != prior_dial:
		return false
	var count := gun.rounds
	gun.interrupt(true)
	gun.reaction.clear()
	longest = maxi(longest, entry.frames)
	var rig := gear.stance.rig
	for j in entry.frames:
		var prior := Bridge.capture(rig)
		if not entry.advance(1.0, 2.0) or entry.tick != 0 or gun.rounds != count or gun.cycles:
			return false
		if gear.meter:
			peak_dial = maxf(peak_dial, absf(gear.meter.angle - prior_dial))
			prior_dial = gear.meter.angle
		for k in prior.size():
			var before := prior[k].basis.get_rotation_quaternion()
			var after := rig.get_bone_pose_rotation(k)
			peak_angle = maxf(peak_angle, before.angle_to(after))
		var marker := gear.emitter.global_position
		peak_step = maxf(peak_step, old.distance_to(marker))
		old = marker
		peak_drift = maxf(peak_drift, gear.drift)
		ticks += 1
	if not Bridge.matches(rig, pose) or old.distance_to(home) > 0.0001 or gun.state != &"defeat":
		return false
	if gear.meter and (absf(gear.meter.angle) > 0.00001 or
			absf(gear.meter.reading - float(count) / gun.capacity) > 0.00001):
		return false
	if not entry.advance(1.0, 2.0) or entry.tick != motion.STRIDE or not motion.restore(1.0, 2.0):
		return false
	tests += 1
	return Bridge.matches(rig, pose)


func _sweep(i: int) -> bool:
	var gun := team.guns[i]
	var home := gun.gear.emitter.global_position
	var pose := Bridge.capture(gun.gear.stance.rig)
	var durations := {&"recoil": gun.interval, &"refill": Fire.RELOAD,
		&"flinch": Reaction.duration(gun.reaction.short), &"stagger": Reaction.duration(gun.reaction.long)}
	for action in durations:
		for elapsed in durations[action]:
			if not _pose(gun, action, elapsed) or not _entry(i, pose, home):
				push_error("Fall join failed on row %d during %s at %d" % [i, action, elapsed])
				return false
	return true


func _run() -> void:
	root.add_child(world)
	var args := OS.get_cmdline_user_args()
	var ok := args.size() == 2 and team.open(world, args[0], args[1])
	if ok:
		team.shot.connect(func(_i, _a, _b, _k, _hit): faults += 1)
		for i in team.guns.size():
			if not _sweep(i):
				ok = false
				break
	team.close()
	world.free()
	await process_frame
	ok = ok and tests > 0 and faults == 0 and peak_drift < 0.001 and peak_step < 0.061 and peak_angle < deg_to_rad(4.0)
	ok = ok and peak_dial <= 0.18
	var detail := "joins=%d ticks=%d longest=%d drift_mm=%.6f step_mm=%.3f angle_deg=%.3f" % [
		tests, ticks, longest, peak_drift * 1000, peak_step * 1000, rad_to_deg(peak_angle)]
	detail += " dial_deg=%.3f" % rad_to_deg(peak_dial)
	if ok:
		print("PASS terminal joins | ", detail)
	else:
		push_error("Terminal joins failed " + detail)
	quit(0 if ok else 1)
