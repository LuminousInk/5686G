extends "res://tests/mutant_lab/terminal_witness.gd"
## The drill can change selection after a rush. Check that waiting opponents
## join the next burst on the same tick as those already on the firing line.

var first := {}
var rounds := 0
var samples := 0
var drift := 0.0
var peak := 0.0
var roster := 0


func _bullet(i: int, from: Vector3, _end: Vector3, _kind: String, _hit: bool) -> void:
	rounds += 1
	if not first.has(i):
		first[i] = team.clock
	var gun := team.guns[i]
	valid = valid and gun.gear.emitter.global_position.distance_to(from) < 0.0001
	valid = valid and not team.posts[i].occupied and gun.state == &"burst"


func _marker(i: int) -> Vector3:
	var gear := team.arsenal.items[i]
	return gear.carrier.transform * gear.emitter.position


func _guarded(count: int) -> bool:
	for frame in count:
		var before: Array[Vector3] = []
		for i in roster:
			before.append(_marker(i))
		if not _ticks(1):
			return false
		for i in roster:
			var gear := team.arsenal.items[i]
			var step := before[i].distance_to(_marker(i))
			peak = maxf(peak, step)
			drift = maxf(drift, gear.drift)
			if not is_finite(peak) or peak > 0.0601 or drift >= 0.001:
				return _check(false, "grip continuity")
			samples += 1
	return true


func _quiet() -> bool:
	var starts: Array[Vector3] = []
	for i in roster:
		starts.append(_marker(i))
	if not _guarded(42):
		return false
	for i in roster:
		var track := team.guards.tracks[i]
		var expected := (track.seed + track.rate * 42) % track.period
		if not _check(team.posts[i].occupied and not team.posts[i].left and
				absf(track.phase * track.period - expected) < 0.001 and
				starts[i].distance_to(_marker(i)) > 0.00001, "staggered loop"):
			return false
	return true


func _pause() -> bool:
	var snapshot: Array[Vector3] = []
	var left := []
	for i in roster:
		snapshot.append(_marker(i))
		left.append(team.posts[i].left)
	var stamp := team.clock
	team.game.modal = "pause"
	if not _ticks(3) or team.clock != stamp:
		return false
	team.game.modal = ""
	for i in roster:
		if snapshot[i] != _marker(i) or left[i] != team.posts[i].left:
			return false
	return true


func _waiting() -> bool:
	var i := roster / 2
	if not _quiet() or not team.receive(i, 1):
		return false
	var count := team.posts[i].left
	if not _check(count > 0 and team.guns[i].state == &"stagger" and _pause(), "hold before response"):
		return false
	if not _guarded(1) or not team.receive(i, 1, true):
		return false
	if not _check(not team.start(&"rush") and team.active, "no movement during flinch"):
		return false
	if not _guarded(team.posts[i].left) or not _ticks(73):
		return false
	if not _check(team.posts[i].occupied and team.guns[i].state == &"idle" and not fired, "rejoin guard"):
		return false
	if not team.receive(i, health):
		return false
	var entry := team.entries[i]
	if not _check(entry.previous == team.guards.tracks[i].motion and not team.posts[i].occupied, "resting fall"):
		return false
	return _check(_ticks(179) and _settled(i) and not fired, "resting release")


func _brace() -> bool:
	if not await _fresh() or not _guarded(27):
		return false
	var starts: Array[Vector3] = []
	for i in roster:
		starts.append(_marker(i))
	if not _check(team.start(&"patrol") and team.lead > 1 and _pause(), "group order"):
		return false
	for i in roster:
		if not _check(_marker(i).distance_to(starts[i]) < 0.0001, "start pose"):
			return false
	if not _guarded(1):
		return false
	for i in roster:
		if not team.receive(i, health):
			return false
		var entry := team.entries[i]
		if not _check(entry.previous == team.guards.tracks[i].motion and not entry.stride, "cancel first step"):
			return false
	if not _ticks(team.ends + 186):
		return false
	for i in roster:
		if not _check(_settled(i), "simultaneous landing"):
			return false
	return _check(not fired and team.game.progress.xp == 20 * roster, "no posthumous orders")


func _same_time(except := -1) -> bool:
	if first.size() != roster - int(except >= 0) or first.has(except):
		return false
	return first.values().all(func(tick): return tick == first.values()[0])


func _advance_one() -> bool:
	if not await _fresh() or not _guarded(15):
		return false
	var i := roster / 2
	if not team.start(&"rush", i) or not _guarded(team.lead) or not _ticks(31):
		return false
	if not team.receive(0, 1) or not _ticks(team.ends - team.elapsed):
		return false
	if not _check(team.guns[0].state == &"stagger" and team.mode == &"arrived",
			"waiting nonparticipant responds on arrival"):
		return false
	await physics_frame
	await physics_frame
	if not _ticks(160):
		return false
	if not _check(first.keys() == [i] and rounds == team.guns[i].burst, "only the chosen row fires"):
		return false
	for j in roster:
		if not _check(team.posts[j].occupied and team.guns[j].state == &"idle", "return after burst"):
			return false
	first.clear()
	var prior := rounds
	if not team.order() or not _pause():
		return false
	var steps := team._longest(-1)
	if not _guarded(steps) or rounds != prior:
		return false
	if not _ticks(120):
		return false
	return _check(_same_time(), "rejoin at first shot")


func _interrupt() -> bool:
	if not _ticks(150) or not team.can_order() or not team.order():
		return false
	first.clear()
	var i := roster - 1
	if not _ticks(1) or not team.receive(i, 1, true) or not _ticks(110):
		return false
	return _check(_same_time(i) and not team.receivers[i].stopped, "independent cancellation")


func _fault() -> bool:
	if not await _fresh() or not team.start(&"rush"):
		return false
	if not _ticks(team.ends):
		return false
	await physics_frame
	await physics_frame
	var longest := 0
	for gun in team.guns:
		longest = maxi(longest, gun.windup)
	var previous := fired
	if not _ticks(longest) or previous != fired:
		return false
	for gun in team.guns:
		if not _check(gun.state == &"windup" and gun.elapsed + 1 == gun.windup, "last safe frame"):
			return false
	team.guards.tracks[-1].motion.player.free()
	return _check(not team.step() and not team.active and not team.stage.visible and fired == previous,
			"no earlier shot after loss of last guard")


func _run() -> void:
	var ok := _check(_open() and team.guards.ready, "guarded formation")
	if ok:
		roster = team.guns.size()
		team.game.invincible = true
		team.shot.connect(_bullet)
		await physics_frame
		await physics_frame
		ok = _check(_waiting(), "waiting") and _check(await _brace(), "first step")
	if ok:
		ok = _check(await _advance_one(), "reinforce") and _check(_interrupt(), "interrupt")
	if ok:
		ok = _check(await _fault(), "lost guard")
	team.close()
	world.free()
	await process_frame
	var stats := "checks=%d samples=%d rounds=%d events=%d peak_mm=%.5f drift_mm=%.6f" % [
			checks, samples, rounds, events, peak * 1000.0, drift * 1000.0]
	if ok and valid and team.posts.is_empty() and team.guards.tracks.is_empty():
		print("PASS guarded formation | ", stats)
	else:
		push_error("Formation failed " + stats)
		ok = false
	quit(0 if ok else 1)
