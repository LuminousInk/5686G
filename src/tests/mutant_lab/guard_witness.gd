extends SceneTree
## Every possible measured idle sample can be interrupted. Also check starts
## and terminal counters on the real station with the session in charge.

const Fight = preload("res://tests/mutant_lab/clash_line.gd")
const Guards = preload("res://tests/mutant_lab/guard_set.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var level := Node3D.new()
var team := Fight.new()
var cases := 0
var joins := 0
var frames := 0
var peak := 0.0
var drift := 0.0
var angular := 0.0
var lead := 0
var counters := 0
var faults := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> bool:
	if ok:
		cases += 1
	else:
		push_error("Armed idle failed at " + message)
	return ok


func _mount() -> bool:
	var args := OS.get_cmdline_user_args()
	root.add_child(level)
	if args.size() != 2:
		return false
	var data := Take.read(args[0], args[1])
	if not Fight.paired(data) or not data.has("guard"):
		return false
	var row: Dictionary = data.guard
	var proof := Take.read(row.report.path, row.report.sha256)
	for invalid in [null, 1, {}, {"take": {}, "report": {}}, {"report": row.report}]:
		var wrong := data.duplicate()
		wrong.guard = invalid
		if not _check(not Fight.paired(wrong), "bad pair"):
			return false
	for pair in [["take_sha256", null], ["donor_action", "Walk"], ["action", "sweep"],
			["donor", "other"], ["source", []], ["calibration", "x"], ["raw_motion", null],
			["graphical", false], ["result", 1], ["hold_sha256", ""]]:
		var wrong := proof.duplicate()
		wrong[pair[0]] = pair[1]
		if not _check(Guards._period(wrong, row.take.sha256) == 0, str(pair[0])):
			return false
	for pair in [["poses", 3], ["poses", INF], ["relative_hand_error", 0.001], ["loop", {}],
			["relative_hand_error", -0.05], ["bake_ticks", []], ["contact", {"hz": 480, "ticks": 481}],
			["contact", {"hz": 30}], ["display", {"bakes": 0}]]:
		var wrong := proof.duplicate(true)
		wrong.result[pair[0]] = pair[1]
		if not _check(Guards._period(wrong, row.take.sha256) == 0, str(pair[0])):
			return false
	if not team.open(level, args[0], args[1]) or not team.guards.ready:
		return false
	team.shot.connect(func(_i, _a, _b, _key, _hit): faults += 1)
	team.cue.connect(func(_i, name, _at):
		if name in [&"sweep_warn", &"sweep_hit", &"combat.reload"]:
			faults += 1)
	return true


func _transition(track: Guards.Track, base: Array[Transform3D], rest: Vector3) -> bool:
	var gear := track.gear
	var rig := track.motion.rig
	var before := gear.emitter.global_position
	var steps := track.begin_return()
	lead = maxi(lead, steps)
	if steps > 0:
		if not track.return_to_hold(0.0, 0, 4.0) or before.distance_to(gear.emitter.global_position) > 0.0001:
			return _check(false, "start continuity")
		for j in steps:
			var prior := Bridge.capture(rig)
			if not track.return_to_hold(float(j + 1) / steps, (j + 1) * team.STEP, 4.0):
				return false
			var marker := gear.emitter.global_position
			peak = maxf(peak, before.distance_to(marker))
			drift = maxf(drift, gear.drift)
			for k in prior.size():
				var q := prior[k].basis.get_rotation_quaternion()
				angular = maxf(angular, q.angle_to(rig.get_bone_pose_rotation(k)))
			before = marker
			frames += 1
	joins += 1
	return before.distance_to(rest) < 0.0001 and Bridge.matches(rig, base)


func _samples(i: int) -> bool:
	var track := team.guards.tracks[i]
	var gear := track.gear
	var rig := track.motion.rig
	if not _check(not track.cycle(-1, 0, 4) and not track.pose(NAN, 0, 4), "invalid sample"):
		return false
	gear.stance.begin()
	if not gear.sample(0, 0, 4):
		return false
	var base := Bridge.capture(rig)
	var rest := gear.emitter.global_position
	var positions := PackedVector3Array()
	track.motion.begin()
	for k in track.period + 1:
		if not track.pose(float(k) / track.period, 0, 4.0):
			return false
		var at := gear.emitter.global_position
		positions.append(at)
		if k > 0 and at.distance_to(positions[-2]) > 0.005:
			return _check(false, "gun discontinuity")
		if not _transition(track, base, rest):
			return _check(false, "return %d / %d" % [i, k])
	var excursion := 0.0
	for p in positions:
		excursion = maxf(excursion, rest.distance_to(p))
	return _check(excursion > 0.001 and positions[0].distance_to(positions[-1]) < 0.0001, "closed cycle")


func _passive() -> bool:
	if not team.reset():
		return false
	var phases := {}
	var marks := PackedVector3Array()
	for track in team.guards.tracks:
		phases[track.phase] = true
		marks.append(track.gear.emitter.global_position)
	if not _check(phases.size() == marks.size(), "phase spacing"):
		return false
	for tick in 60:
		await physics_frame
		if not team.step() or team.game.progress.xp != 0:
			return false
	for i in marks.size():
		var gun := team.guns[i]
		if not _check(gun.tick == 60 and gun.rounds == gun.capacity and
				gun.gear.emitter.global_position.distance_to(marks[i]) > 0.0001, "passive movement"):
			return false
	return true


func _seed(i: int) -> bool:
	if not team.reset() or not team.focus(i):
		return false
	await physics_frame
	await physics_frame
	var track := team.guards.tracks[i]
	if not track.pose(0.5, 0, 4.0):
		return false
	var before := track.gear.emitter.global_position
	if not team.start(&"rush" if i % 2 == 0 else &"patrol", i):
		return false
	return before.distance_to(track.gear.emitter.global_position) < 0.0001


func _finish(i: int, count: int) -> bool:
	var gun := team.guns[i]
	for tick in count:
		var start := gun.gear.emitter.global_position
		await physics_frame
		if not team.step() or team.blocked:
			return false
		var now := gun.gear.emitter.global_position
		peak = maxf(peak, start.distance_to(now))
		drift = maxf(drift, gun.gear.drift)
		if team.shooters[i].global_position.distance_to(team.lanes[i].start) > 0.0001:
			return false
	return true


func _counter(i: int) -> bool:
	if not await _seed(i) or team.lead < 1 or team.lead > 12:
		return false
	var span := team.lead
	for age in span + 1:
		if age and not await _seed(i):
			return false
		if not await _finish(i, age):
			return false
		var hp := int(team.shooters[i].get_meta("hp"))
		if not team.receive(i, hp):
			return false
		var entry := team.entries[i]
		if not entry or entry.stride or not await _finish(i, entry.frames):
			return false
		if entry.tick > 0 or team.game.progress.xp != 20:
			return false
		if not await _finish(i, 1) or entry.tick <= 0 or entry.waiting:
			return false
		counters += 1
	return true


func _test() -> bool:
	if not _check(_mount(), "open") or not await _passive():
		return false
	for i in team.guards.tracks.size():
		if not _samples(i) or not _check(await _counter(i), "opening hit on %d" % i):
			return false
	var track := team.guards.tracks[team.opponent]
	if not team.reset():
		return false
	track.motion.player.free()
	if not _check(not team.step() and not team.active, "missing animation"):
		return false
	return _check(joins > 0 and counters > 0 and frames > 0 and faults == 0 and lead <= 12
			and drift < 0.001 and peak < 0.061 and angular < deg_to_rad(4.0), "bounds")


func _run() -> void:
	var ok := await _test()
	team.close()
	level.free()
	await process_frame
	var data := "checks=%d joins=%d frames=%d counters=%d longest=%d step_mm=%.4f angle_deg=%.4f drift_mm=%.6f" % [
			cases, joins, frames, counters, lead, peak * 1000, rad_to_deg(angular), drift * 1000]
	if ok:
		print("PASS equipped idle | ", data)
	else:
		push_error("Interrupted " + data)
	quit(0 if ok else 1)
