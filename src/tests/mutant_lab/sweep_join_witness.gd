extends "res://tests/mutant_lab/fall_join_witness.gd"
## Reuse the equipped terminal measurements at every close attack tick.
## Seed the exact animation phase, without delivering a fictional hit.

const Arcs = preload("res://tests/mutant_lab/sweep_set.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var gestures := Arcs.new()


func _turn(i: int) -> bool:
	var track := gestures.tracks[i]
	var gun := team.guns[i]
	team.player.global_position = track.target()
	await physics_frame
	await physics_frame
	var home := gun.gear.emitter.global_position
	var pose := Bridge.capture(gun.gear.stance.rig)
	var duration := maxi(track.duration / track.STEP, track.impact / track.STEP + Fire.Sweep.COOLDOWN)
	for age in duration:
		gun.state = &"idle"
		gun.cooldown = 0
		gun.elapsed = 0
		gun.tick = 120
		gun.fired_at = gun.tick - gun.interval
		if not gun.swing(track):
			return false
		gun.elapsed = age
		if not gun._pose() or not _entry(i, pose, home):
			push_error("Sweep to fall failed at row %d age %d" % [i, age])
			return false
		var phase := minf(float(age * track.STEP) / track.duration, 1.0)
		var end := track.path.retract(phase, 1)
		if age * track.STEP < track.impact and end > 0.0001:
			return false
		if age * track.STEP >= track.impact and end < 0.9999:
			return false
	return true


func _run() -> void:
	root.add_child(world)
	var args := OS.get_cmdline_user_args()
	var ok := args.size() == 4 and team.open(world, args[0], args[1])
	if ok:
		var plan := Take.read(args[2], args[3])
		ok = gestures.mount(team.arsenal, team.course.arsenal.sha256, plan)
	if ok:
		team.shot.connect(func(_i, _a, _b, _k, _hit): faults += 1)
		for i in team.guns.size():
			if not await _turn(i):
				ok = false
				break
	if ok:
		ok = tests > 0 and faults == 0 and peak_drift < 0.001 and peak_step < 0.061 and peak_angle < deg_to_rad(4.0)
	var detail := "joins=%d ticks=%d longest=%d drift_mm=%.6f step_mm=%.3f angle_deg=%.3f" % [
		tests, ticks, longest, peak_drift * 1000, peak_step * 1000, rad_to_deg(peak_angle)]
	gestures.close()
	team.close()
	world.free()
	await process_frame
	if ok:
		print("PASS sweep joins | ", detail)
	else:
		push_error("Interrupted " + detail)
	quit(0 if ok else 1)
