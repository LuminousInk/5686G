extends "res://tests/mutant_lab/formation_witness.gd"
## Compare the native full-rate and scheduled guard on the same live rigs.
## The camera stays fixed during the comparison. No pose files are written.

const Clock = preload("res://tests/mutant_lab/guard_schedule.gd")
var reference := PackedVector3Array()
var deadlines := PackedInt32Array()
var schedules: Array[Clock] = []
var drawn := 0
var deferred := 0
var motion_error := 0.0
var screen_error := 0.0
var longest_gap := 0
var crossings := 0


func _capture() -> bool:
	for track in team.guards.tracks:
		if not track.schedule or not track.intact():
			return false
		schedules.append(track.schedule)
		track.schedule = null
	if not await _fresh():
		return false
	var count := team.guards.tracks[0].period
	for tick in count + 1:
		if tick and not _ticks(1):
			return false
		for track in team.guards.tracks:
			reference.append(track.gear.emitter.global_position)
			deadlines.append(track.steps_to_hold())
	for i in roster:
		team.guards.tracks[i].schedule = schedules[i]
	return _check(fired == 0 and reference.size() == (count + 1) * roster, "reference loop")


func _compare(i: int, tick: int) -> bool:
	var track := team.guards.tracks[i]
	var gear := track.gear
	var clock := track.schedule
	var at := tick * roster + i
	var expected := (track.seed + tick * track.rate) % track.period
	if absf(track.phase * track.period - expected) > 0.001 or track.steps_to_hold() != deadlines[at]:
		return _check(false, "logical phase and deadline")
	var gap := tick - clock.last_drawn
	if gap < 0 or gap >= clock.spacing or not is_equal_approx(gear.last_clock, tick * team.STEP):
		return _check(false, "age and effect clock")
	longest_gap = maxi(longest_gap, gap)
	if gap:
		deferred += 1
	else:
		drawn += 1
	if not expected:
		crossings += 1
		if gap:
			return _check(false, "seam")
	var visible := (track.seed + clock.last_drawn * track.rate) % track.period
	var time := track.motion.player.current_animation_position
	if absf(track.displayed * track.period - visible) > 0.001 or \
			absf(time - track.displayed * track.motion.animation.length) > 0.00001:
		return _check(false, "visible phase")
	var tip := gear.emitter.global_position
	var exact := reference[at]
	if tip.distance_to(reference[clock.last_drawn * roster + i]) > 0.0001 or gear.drift >= 0.001:
		return _check(false, "held grip")
	motion_error = maxf(motion_error, tip.distance_to(exact))
	if view.camera.is_position_behind(tip) or view.camera.is_position_behind(exact):
		return _check(false, "camera alignment")
	var pixels := view.camera.unproject_position(tip).distance_to(view.camera.unproject_position(exact))
	screen_error = maxf(screen_error, pixels * 720.0 / root.get_visible_rect().size.y)
	return true


func _loop() -> bool:
	if not await _fresh():
		return false
	for tick in range(1, team.guards.tracks[0].period + 1):
		if not _ticks(1):
			return false
		for i in roster:
			if not _compare(i, tick):
				return false
	return _check(fired == 0 and not events and crossings > 0 and drawn > 0 and deferred > 0 and
			motion_error < 0.01 and screen_error < 1.0, "idle pose limits")


func _far() -> bool:
	if not await _fresh():
		return false
	# The normal play area does not put all rows in the furthest band.
	# Exercise that band on the same actual gear, outside the combat clock.
	var original := view.camera.global_transform
	view.camera.global_position += Vector3.BACK * 12
	var before := deferred
	for tick in team.guards.tracks[0].period + 1:
		for i in roster:
			var track := team.guards.tracks[i]
			if not track.cycle(tick, tick * team.STEP, 24.0) or track.schedule.spacing != 4:
				return _check(false, "far idle")
			if tick and not _compare(i, tick):
				return false
	view.camera.global_transform = original
	return _check(longest_gap == 3 and deferred > before and motion_error < 0.01 and
			screen_error < 1.0 and team.clock == 0 and not fired, "far poses and deadlines")


func _lens() -> bool:
	if not await _fresh():
		return false
	var target := team.guns[0].gear.wearer.body.global_position + Clock.CHEST
	var original := view.camera.global_transform
	var field := view.camera.fov
	view.camera.global_position = target + Vector3.BACK * 14
	view.camera.look_at(target)
	view.camera.fov = 14
	for i in 7:
		if not _ticks(1):
			return false
		var track := team.guards.tracks[0]
		if not _check(track.schedule.spacing == 1 and track.schedule.last_drawn == team.clock and
				track.displayed == track.phase, "zoom in"):
			return false
	view.camera.global_transform = original
	view.camera.fov = field
	if not _ticks(1):
		return false
	var clock := schedules[0]
	return _check(clock.last_drawn == team.clock and clock.spacing > 1, "wide again")


func _order() -> bool:
	if not await _fresh() or not _ticks(1):
		return false
	var marks := PackedVector3Array()
	var behind := 0
	var lead := 0
	for i in roster:
		marks.append(_marker(i))
		behind += int(schedules[i].last_drawn < team.clock)
		lead = maxi(lead, deadlines[roster + i])
	if not _check(behind > 0 and lead > 0 and team.start(&"rush") and team.lead == lead, "shared start"):
		return false
	for i in roster:
		if not _check(_marker(i).distance_to(marks[i]) < 0.0001, "unchanged order frame"):
			return false
	if not _pause() or not _guarded(lead):
		return false
	for track in team.guards.tracks:
		if not _check(track.phase in [0.0, 1.0] and track.displayed == track.phase, "on time at hold"):
			return false
	return true


func _loss() -> bool:
	if not await _fresh():
		return false
	# The final row must still be inspected on a tick it could have skipped.
	var track := team.guards.tracks[-1]
	var clock := track.schedule
	if (clock.row + 1) % clock.spacing == 0 and not _ticks(1):
		return false
	var next := team.clock + 1
	if not _check((next + clock.row) % clock.spacing != 0 and
			(track.seed + next * track.rate) % track.period != 0, "gap before fault"):
		return false
	var rig := track.gear.stance.rig
	var hand := track.gear.joints[1]
	var wrist := rig.get_bone_pose_position(hand)
	rig.set_bone_pose_position(hand, wrist + Vector3.RIGHT)
	var accepted := track.cycle(next, next * team.STEP, team._distance(roster - 1))
	rig.set_bone_pose_position(hand, wrist)
	if not _check(not accepted and clock.last_drawn < next and track.gear.drift > 0.001,
			"support loss detected without seeking"):
		return false
	track.motion.player.free()
	return _check(not team.step() and not team.active and not team.stage.visible and not fired, "loss on skipped tick")


func _run() -> void:
	var ok := _open() and team.guards.ready
	if ok:
		roster = team.guns.size()
		team.game.invincible = true
		view.camera.global_position = anchor.global_position + Vector3(0, 1.94, 16.5)
		view.camera.look_at(anchor.global_position + Vector3(0, 1.75, 2.0))
		view.camera.set_perspective(86.0, 0.05, 105.0)
		view.camera.make_current()
		ok = await _capture() and await _loop() and await _far() and await _lens()
		ok = ok and await _order() and await _loss()
	team.close()
	world.free()
	await process_frame
	var stats := "checks=%d samples=%d deferred=%d gap=%d seams=%d error_mm=%.4f pixels_720=%.4f" % [
			checks, drawn, deferred, longest_gap, crossings, motion_error * 1000, screen_error]
	if ok:
		print("PASS guard schedule | ", stats)
	else:
		push_error("Use a guarded encounter with MUTANT_LAB_PROFILE=mobile. " + stats)
	quit(0 if ok else 1)
