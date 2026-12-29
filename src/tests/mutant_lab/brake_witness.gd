extends SceneTree
## Every stride tick is a possible impact. Independently verify continuity
## across the route, indexed stop, equipped hold and first falling frame.

const Line = preload("res://tests/mutant_lab/terminal_line.gd")
const Area = preload("res://tests/mutant_lab/landing_area.gd")
const Entry = preload("res://tests/mutant_lab/fall_entry.gd")
const RangeScene = preload("res://tests/mutant_lab/terminal_range.gd")
const Bank = preload("res://tests/mutant_lab/brake_bank.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")

var team := Line.new()
var world := Node3D.new()
var stage := Node3D.new()
var view := View.new()
var checks := 0
var cases := 0
var total := 0
var longest := 0
var spent := 0
var events := 0
var maximum := 0.0
var drift := 0.0
var phase_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Stop witness failed at " + note)
		return false
	checks += 1
	return true


func _open(args: PackedStringArray) -> bool:
	root.add_child(world)
	world.add_child(stage)
	stage.position = RangeScene.ORIGIN
	if args.size() != 2 or not team.open(stage, args[0], args[1]) or not team.stops.ready:
		return false
	view.prepare(world)
	team.shot.connect(func(_i, _a, _b, _k, _hit): spent += 1)
	team.health_changed.connect(func(_i, _hp, _dead, _when): events += 1)
	team.game.invincible = true
	return team.surface.ready


func _inputs(args: PackedStringArray) -> bool:
	var plan := Take.read(args[0], args[1])
	var trial := plan.duplicate(false)
	trial.format = Line.FallSet.BRACED_FORMAT
	if not _check(Line.FallSet.valid(trial) and not Line.FallSet.valid(trial, true), "braced drill only"):
		return false
	trial.erase("stops")
	if not _check(not Line.FallSet.valid(trial), "braced drill requires both stop banks"):
		return false
	if plan.format == Line.FallSet.BRACED_FORMAT:
		for fall in team.falls.tracks:
			if not _check(fall.parts.whole and is_instance_valid(fall.gear.rotor), "complete assembly"):
				return false
	var ref: Dictionary = plan.stops.patrol
	var data := Take.read(ref.path, ref.sha256)
	var pin: String = team.course.patrol.track.sha256
	var walk := team.walks[0]
	if not _check(Bank.valid(data, walk, pin) and not Bank.valid(data, team.runs[0], pin), "gait identity"):
		return false
	for pair in [["format", 1], ["rows", []], ["rows", [{}]], ["stride", ref.sha256],
			["stance", pin], ["extra", true], ["take", []]]:
		var wrong := data.duplicate(false)
		wrong[pair[0]] = pair[1]
		if not _check(not Bank.valid(wrong, walk, pin), str(pair[0])):
			return false
	for pair in [["support", ""], ["entry", 1], ["entry", 0], ["frame", 1],
			["forward", []], ["forward", [0.0, NAN, 0.0]], ["forward", [0.1, 0.2, 0.3]]]:
		var wrong := data.duplicate(true)
		wrong.rows[0][pair[0]] = pair[1]
		if not _check(not Bank.valid(wrong, walk, pin), str(pair[0])):
			return false
	var test := team.stops.patrol[0]
	var slot := test.windows[0]
	return _check(not test.sample(slot, -1, 0, 1) and not test.sample(slot, slot.duration() + 1, 0, 1)
			and not test.sample(team.stops.rush[0].windows[0], 0, 0, 1), "window isolation")


func _trajectory(i: int, bank: Bank, area: Area, frame: int, duration: int, hold: Array[Transform3D]) -> bool:
	var gun := team.guns[i]
	var stride := bank.stride
	var gear := stride.gear
	var body := gear.wearer.body
	var seconds := minf(frame / 60.0, stride.motion.animation.length)
	var start := stride.offset(seconds)
	body.global_position = area.start + area.axis * start
	stride.motion.begin()
	if not stride.sample(seconds, seconds, 8.0):
		return false
	var prior := gear.emitter.global_position
	var entry := Entry.new()
	entry.start(team.falls.tracks[i], gun)
	entry.coast(stride, area, frame, duration, bank)
	if entry.frames < 0 or entry.frames > duration - frame:
		return false
	if entry.segment:
		phase_count += 1
	longest = maxi(longest, entry.frames)
	for k in entry.frames:
		if not entry.advance((frame + k + 1) / 60.0, 8.0) or entry.tick != 0:
			return false
		var shift := body.global_position - area.start
		var depth := shift.dot(area.axis)
		if depth < -Bank.MARGIN or depth > area.length + Bank.MARGIN or (shift - area.axis * depth).length() > 0.0001:
			return false
		var at := gear.emitter.global_position
		maximum = maxf(maximum, prior.distance_to(at))
		drift = maxf(drift, gear.drift)
		prior = at
		total += 1
	if not Bridge.matches(gear.stance.rig, hold):
		return false
	if not entry.advance(0, 8.0) or entry.tick != entry.track.STRIDE or not entry.track.restore(0, 8.0):
		return false
	body.global_position = area.start
	cases += 1
	return Bridge.matches(gear.stance.rig, hold)


func _sweep(i: int, bank: Bank) -> bool:
	var area := team._reserve(i, 0, bank.stride.forward[-1])
	if not area or not area.clear_path() or not area.supported():
		return false
	var hold := Bridge.capture(bank.stride.gear.stance.rig)
	var duration := (bank.stride.forward.size() - 1) / Bank.STEP
	for frame in duration + 1:
		if not _trajectory(i, bank, area, frame, duration, hold):
			return _check(false, "%s row %d at %d" % [bank.stride.motion.action, i, frame])
	return _check(true, "seeded exits")


func _advance(n: int) -> bool:
	for k in n:
		if not team.step():
			return false
	return true


func _hit(action: StringName, i: int) -> bool:
	if not team.reset():
		return false
	await physics_frame
	await physics_frame
	if not team.start(action, i) or not _advance(33) or not team._moving():
		return false
	var actor := team.shooters[i]
	var before := events
	var prior := spent
	var required := ceili(float(team.game.opponent.max_hp) / team.contact_amount)
	for k in required:
		await physics_frame
		var eye := team.player.camera.global_position
		var end := eye.lerp(actor.global_position + Vector3.UP * 1.6, 1.35)
		if not _check(team.point(eye, end, false) and not team.point(eye, end, false), "moving hit"):
			return false
		if k < required - 1 and (not team.receivers[i].waiting or not _advance(team.contact_delay)):
			return false
	var entry := team.entries[i]
	if not _check(entry and entry.segment and team.guns[i].state == &"defeat" and not actor.collision_layer
			and events == before + required and team.game.progress.xp == 20, "immediate cancellation"):
		return false
	var start := actor.global_position
	team.game.modal = "pause"
	if not _check(_advance(5) and entry.since == 0 and actor.global_position == start, "hold on pause"):
		return false
	team.game.modal = ""
	if not _check(_advance(entry.frames) and not entry.waiting and entry.tick == 0 and
			actor.global_position.distance_to(start) < 1.0, "plant"):
		return false
	if not _check(_advance(1) and entry.tick == entry.track.STRIDE and team._moving(), "early fall"):
		return false
	return _check(_advance(team.ends + 80) and entry.settled and prior == spent and
			team.game.progress.xp == 20 and not team.can_order(i), "silent target")


func _obstruct() -> bool:
	# Introduce a barrier at the original rear limit after the target has
	# moved. A box fitted only around its current position would miss it.
	if not team.reset():
		return false
	await physics_frame
	await physics_frame
	var i := team.guns.size() >> 1
	if not team.start(&"rush") or not _advance(57):
		return false
	var actor := team.shooters[i]
	var lane := team.lanes[i]
	var here := team._reserve(i)
	var prior := spent
	if not team.receive(i, int(team.game.opponent.max_hp)):
		return false
	var entry := team.entries[i]
	if not entry or not entry.segment or not _advance(2):
		return false
	var obstacle := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 0.4, 0.2)
	collider.shape = box
	obstacle.add_child(collider)
	world.add_child(obstacle)
	var edge := float(team.course.envelope[2]) - 0.2
	obstacle.global_position = lane.start - lane.axis * edge + Vector3.UP * 0.3
	await physics_frame
	await physics_frame
	var mark := actor.global_position
	var gone := entry.since
	if not _check(here.clear_path() and not team._reserve(i).clear_path(), "rollback space"):
		return false
	if not _check(_advance(7) and entry.waiting and entry.since == gone and
			actor.global_position == mark and team.elapsed == 66 and not team.blocked, "local hold"):
		return false
	obstacle.free()
	await physics_frame
	await physics_frame
	if not _check(_advance(entry.frames - gone) and not entry.waiting and entry.tick == 0, "resume stop"):
		return false
	if not _check(_advance(team.ends + 170) and entry.settled and spent > prior and
			team.guns[i].rounds == team.guns[i].capacity, "independent survivors"):
		return false
	return _check(not team.receive(i, 1) and team.game.progress.xp == 20, "single reward")


func _grazed() -> bool:
	if not team.reset():
		return false
	await physics_frame
	await physics_frame
	var i := team.guns.size() - 1
	var before := spent
	if not team.start(&"patrol", i) or not _advance(19) or not team.receive(i, 1, true):
		return false
	if not _check(team.receivers[i].waiting and not team.entries[i] and _advance(team.ends - 19),
			"finish checked step"):
		return false
	if not _check(team.mode == &"arrived" and team.pending[i] < 0 and not team.receivers[i].waiting and
			team.responses[i].current == team.responses[i].long, "queued interruption"):
		return false
	return _check(_advance(160) and spent == before and team.can_order(i) and
			team.game.progress.xp == 0, "survivor can take next order")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ok := _check(_open(args), "load")
	await physics_frame
	await physics_frame
	if ok:
		ok = _inputs(args)
	if ok:
		for i in team.guns.size():
			if not _sweep(i, team.stops.patrol[i]) or not _sweep(i, team.stops.rush[i]):
				ok = false
				break
	if ok:
		ok = _check(cases > 0 and phase_count > 0 and maximum < 0.1 and drift < 0.001 and
				longest < 30 and not spent, "continuity and time")
	if ok:
		ok = await _hit(&"patrol", 0)
	if ok:
		ok = await _hit(&"rush", team.guns.size() >> 1)
	if ok:
		ok = await _obstruct()
	if ok:
		ok = await _grazed()
	if ok:
		ok = _check(team.reset(), "reset cast")
		team.stops.rush[0].motion.player.free()
		ok = ok and _check(not team.step() and not team.active and not team.reset(), "lost stop player")
	team.close()
	world.free()
	await process_frame
	var detail := "checks=%d cases=%d windows=%d ticks=%d longest=%d step_mm=%.3f drift_mm=%.6f" % [
		checks, cases, phase_count, total, longest, maximum * 1000, drift * 1000]
	if ok:
		print("PASS equipped stops | ", detail)
	else:
		push_error("Interrupted " + detail)
	quit(0 if ok else 1)
