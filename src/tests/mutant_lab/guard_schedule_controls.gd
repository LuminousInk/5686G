extends SceneTree
## Touch neither actor data nor a saved camera. Check intervals on the
## active viewport, including zooming in on a physically distant wearer.

const Clock = preload("res://tests/mutant_lab/guard_schedule.gd")
const Track = preload("res://tests/mutant_lab/guard_track.gd")
const FallEntry = preload("res://tests/mutant_lab/fall_entry.gd")
const Formation = preload("res://tests/mutant_lab/formation_line.gd")
var stage := Node3D.new()
var body := Node3D.new()
var eye := Camera3D.new()
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if ok:
		checks += 1
	else:
		printerr("FAIL idle schedule ", note)
	return ok


func _distances() -> bool:
	for pair in [[0, 1], [6.99, 1], [7, 2], [10.99, 2], [11, 3], [15.99, 3], [16, 4], [30, 4]]:
		if not _check(Clock.interval(pair[0]) == pair[1], "boundary"):
			return false
	for i in 4:
		var cadence := Clock.new()
		cadence.row = i
		for tick in 33:
			var due := cadence.due(tick, 0, 24.0, body, false)
			if due != (tick == 0 or (i + tick) % 4 == 0) or tick - cadence.last_drawn >= 4:
				return _check(false, "row offset")
		if not _check(cadence.held == 24 and cadence.sampled == 9, "bounded far rate"):
			return false
	return true


func _camera() -> bool:
	var clock := Clock.new()
	if not _check(clock.due(0, 0, 30, body, false) and not clock.due(1, 0, 30, body, false), "first gap"):
		return false
	var other := Camera3D.new()
	stage.add_child(other)
	other.global_transform = eye.global_transform
	other.fov = eye.fov
	other.make_current()
	if not _check(clock.due(2, 0, 30, body, false) and clock.spacing == 4, "cut between far cameras"):
		return false
	other.fov = 17
	if not _check(clock.due(3, 0, 30, body, false) and clock.spacing == 1, "telephoto"):
		return false
	other.fov = 90
	other.global_position = body.global_position + Clock.CHEST + Vector3.BACK * 8
	if not _check(clock.due(4, 0, 30, body, false) and clock.spacing == 2, "observer nearer than player"):
		return false
	if not _check(clock.due(5, 0, 3, body, false) and clock.spacing == 1, "player nearer than observer"):
		return false
	other.global_position = eye.global_position
	other.keep_aspect = Camera3D.KEEP_WIDTH
	other.fov = 2
	if not _check(clock.due(6, 0, 30, body, false) and clock.spacing == 1, "horizontal zoom"):
		return false
	other.set_orthogonal(4.0, 0.05, 100)
	if not _check(clock.due(7, 0, 30, body, false) and clock.spacing == 1, "orthographic"):
		return false
	eye.make_current()
	return _check(clock.due(8, 0, 30, body, false) and clock.spacing == 4, "back to perspective")


func _changes() -> bool:
	var clock := Clock.new()
	if not _check(clock.due(0, 0, 22, body, false) and clock.due(1, 1, 22, body, false), "loop change"):
		return false
	if not _check(clock.due(2, 1, 22, body, true) and not clock.due(3, 1, 22, body, false), "hold at seam"):
		return false
	if not _check(clock.due(17, 1, 22, body, false) and clock.due(17, 1, 22, body, false), "time jump"):
		return false
	return _check(clock.due(0, 0, 22, body, false) and clock.last_drawn == 0, "reset")


func _return(visible: float, logical: float) -> bool:
	# Exercise just the measured path and deadlines. No rig or costume.
	var track := Track.new()
	track.schedule = Clock.new()
	track.schedule.last = 3
	track.displayed = visible
	track.phase = logical
	for position in [0.0, 0.015, 0.04, 0.015, 0.0]:
		track.path.add(Vector3.UP * position)
	var deadline := track.steps_to_hold()
	if not _check(track.begin_return() == deadline and track.schedule.last == -1, "unchanged deadline"):
		return false
	for tick in deadline + 1:
		var t := float(tick) / deadline if deadline else 1.0
		var expected := track.path.retract(visible, t)
		var clock := track.path.retract(logical, t)
		track.displayed = track._advance_return(t)
		if not _check(is_equal_approx(track.phase, clock), "logical return clock"):
			return false
		# Both ends are the hold. During the turn, follow the visible arc.
		if tick == deadline:
			if not _check(track.displayed == track.phase and track.phase in [0.0, 1.0], "on-time hold"):
				return false
		elif not _check(is_equal_approx(track.displayed, expected), "visible return path"):
			return false
		var entry := FallEntry.new()
		entry.frames = 2
		entry.from_guard(track, deadline - tick)
		if not _check(entry.phase == track.displayed and entry.frames == maxi(2, deadline - tick) and
				entry.previous == track.motion and entry.path == track.path, "interrupt at visible pose"):
			return false
	return true


func _repeat_hit() -> bool:
	var track := Track.new()
	for position in [0.0, 0.015, 0.04, 0.015, 0.0]:
		track.path.add(Vector3.UP * position)
	track.phase = 0.48
	track.displayed = 0.45
	var post := Formation.Post.new()
	post.brace(track)
	if not _check(post.left == 10, "initial brace"):
		return false
	for tick in range(1, 10):
		post.left -= 1
		track.displayed = track._advance_return(1.0 - float(post.left) / post.total)
		post.brace(track)
		if not _check(post.left == 10 - tick and post.total == 10 and track.origin == 0.48 and
				track.visible_origin == 0.45, "repeat hit preserves ongoing return"):
			return false
	post.start(0)
	post.brace(track)
	return _check(not post.occupied and post.left == 0, "no guard restart after handoff")


func _interruptions() -> bool:
	# One to three skipped poses, either side of the turn and across the seam.
	for start in [0.0, 0.21, 0.48, 0.66, 0.985]:
		for lag in 4:
			if not _return(start, fposmod(start + lag / 60.0, 1.0)):
				return false
	return true


func _run() -> void:
	root.add_child(stage)
	stage.add_child(body)
	stage.add_child(eye)
	eye.global_position = body.global_position + Clock.CHEST + Vector3.BACK * 20
	eye.set_perspective(70, 0.05, 100)
	eye.make_current()
	await process_frame
	var ok := _distances() and _camera() and _changes() and _interruptions() and _repeat_hit()
	stage.free()
	if ok:
		print("PASS idle schedule | checks=", checks)
	quit(0 if ok else 1)
