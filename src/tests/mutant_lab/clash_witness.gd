extends SceneTree
## One physics update per step. In particular the retreat must reach the
## collision world before the next check from the actual emitter.

const Fight = preload("res://tests/mutant_lab/clash_line.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var team := Fight.new()
var level := Node3D.new()
var checks := 0
var steps := 0
var bouts := 0
var shot_count := 0
var landed := 0
var warnings := 0
var hits := 0
var misses := 0
var faults := 0
var last_warning := 0
var peak := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("Close quarters at %s on row %d, tick %d, %s" % [label, team.opponent, team.clock, team.phase])
		return false
	checks += 1
	return true


func _cue(i: int, event: StringName, at: Vector3) -> void:
	if i != team.opponent or not at.is_finite():
		faults += 1
	if event == &"sweep_warn":
		warnings += 1
		last_warning = team.clock
	if event in [&"sweep_hit", &"sweep_miss"]:
		if team.clock - last_warning != team.guns[i].melee.warning:
			faults += 1
		hits += int(event == &"sweep_hit")
		misses += int(event == &"sweep_miss")


func _shot(i: int, origin: Vector3, end: Vector3, _kind: String, hit: bool) -> void:
	var marker := team.guns[i].gear.emitter
	if i != team.opponent or not team.foot.arrived() or team.phase != &"ranged":
		faults += 1
	if marker.global_position.distance_to(origin) > 0.0001 or not end.is_finite():
		faults += 1
	shot_count += 1
	landed += int(hit)


func _open() -> bool:
	var args := OS.get_cmdline_user_args()
	root.add_child(level)
	if args.size() != 2:
		return false
	var plan := Take.read(args[0], args[1])
	if not _check(Fight.paired(plan), "paired input"):
		return false
	for pair in [["format", 0], ["landing", {}], ["sweeps", 3], ["other", []]]:
		var test := plan.duplicate()
		test[pair[0]] = pair[1]
		if not _check(not Fight.paired(test), "reject " + str(pair[0])):
			return false
	if not team.open(level, args[0], args[1]):
		return false
	team.shot.connect(_shot)
	team.cue.connect(_cue)
	return _check(not team.focus(-1) and not team.focus(team.guns.size()) and not team.start(&"rush"), "selection")


func _begin(i: int, route: StringName) -> bool:
	if not team.reset() or not team.focus(i):
		return false
	await physics_frame
	await physics_frame
	if not _check(team.start(route, i) and not team.focus(i) and not team.start(route, i), "single route"):
		return false
	return _check(not team.can_order(i) and not team.order() and team.accepts_pointer(), "commands")


func _step(axis := 0.0) -> bool:
	var before := team.player.global_position
	await physics_frame
	if not team.step(axis) or team.blocked:
		return _check(false, "movement")
	var distance := team.player.global_position.distance_to(before)
	peak = maxf(peak, distance)
	steps += 1
	if distance > team.player.WALK * team.STEP + 0.0001 or faults > 0:
		return _check(false, "continuity")
	return true


func _bout(i: int, route: StringName, evade: bool) -> bool:
	if not await _begin(i, route):
		return false
	var gun := team.guns[i]
	var health := team.game.hp
	var sent := shot_count
	var before := landed
	var contact := hits
	var dodged := misses
	var announced := warnings
	for tick in 720:
		var axis := 0.0
		if evade and gun.state == &"sweep" and gun.elapsed >= gun.melee.warning - 6:
			axis = 1.0
		if evade and gun.state == &"windup" and gun.elapsed >= gun.windup - 13:
			axis = -1.0
		if not await _step(axis):
			return false
		if shot_count - sent == gun.burst:
			break
	var loss := 0 if evade else gun.damage * (1 + gun.burst)
	if not _check(shot_count - sent == gun.burst and landed - before == (0 if evade else gun.burst)
			and gun.rounds == gun.capacity - gun.burst and team.game.hp == health - loss, "bullets and HP"):
		return false
	if not _check(warnings == announced + 1 and hits - contact == int(not evade)
			and misses - dodged == int(evade), "swing"):
		return false
	bouts += 1
	return true


func _point() -> bool:
	var eye := team.player.camera.global_position
	var aim := team.shooters[team.opponent].global_position + Vector3.UP * 1.5
	return team.point(eye, eye + eye.direction_to(aim) * 50.0, false)


func _pause(index: int) -> bool:
	var time := team.clock
	var gun := team.guns[index]
	var before := gun.gear.carrier.global_transform
	var place := team.player.global_position
	team.game.modal = "pause"
	for j in 6:
		if not await _step(1.0):
			return false
	var holds := team.clock == time and gun.gear.carrier.global_transform == before
	team.game.modal = ""
	return _check(holds and team.player.global_position == place, "pause")


func _counter(i: int, when: StringName) -> bool:
	if not await _begin(i, &"rush"):
		return false
	var initial := hits
	var sent := shot_count
	var gun := team.guns[i]
	var ready := false
	for tick in 550:
		if not await _step():
			return false
		if when == &"advance" and team.clock > team.duration / 2:
			ready = true
		if when == &"close" and gun.state == &"sweep" and gun.elapsed == gun.melee.warning - 2:
			ready = true
		if when == &"retreat" and team.phase == &"retreat":
			ready = true
		if when == &"burst" and shot_count > sent:
			ready = true
		if ready:
			break
	if not _check(ready, "counter opening") or not await _pause(i):
		return false
	var expected := int(team.shooters[i].get_meta("hp"))
	var after := shot_count
	for k in 16:
		if not _check(_point() and not _point(), "one ray"):
			return false
		expected = maxi(0, expected - team.contact_amount)
		if not _check(int(team.shooters[i].get_meta("hp")) <= expected, "health"):
			return false
		if expected == 0:
			break
		for tick in team.contact_delay:
			if not await _step():
				return false
	for tick in 240:
		if not await _step():
			return false
		if team.entries[i] and team.entries[i].settled:
			break
	if not _check(team.entries[i] and team.entries[i].settled and team.phase == &"down"
			and shot_count == after and not _point() and team.game.progress.xp == 20, "terminal"):
		return false
	return _check(hits == initial + int(when in [&"burst", &"retreat"]), "interrupt contact")


func _wall(at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 1.0, 0.3)
	shape.shape = box
	wall.add_child(shape)
	level.add_child(wall)
	wall.global_position = at
	return wall


func _barrier(i: int) -> bool:
	if not await _begin(i, &"patrol"):
		return false
	var bystander := team.shooters[(i + 1) % team.shooters.size()]
	var eye := team.player.camera.global_position
	var aim := bystander.global_position + Vector3.UP * 1.5
	if not _check(team.game.ray(eye, aim, [team.player.get_rid()]).get("collider") == bystander and
			not team.point(eye, aim, false) and team.next_contact == 0, "exclude bystander"):
		return false
	var wall := _wall(team.foot.frame.origin + Vector3.UP)
	await physics_frame
	await physics_frame
	var time := team.clock
	var ok := team.step(1.0) and team.blocked and team.clock == time
	wall.free()
	await physics_frame
	return _check(ok and await _step(), "obstacle and resume")


func _reload(i: int) -> bool:
	if not await _begin(i, &"rush"):
		return false
	var gun := team.guns[i]
	var shots := shot_count
	var health := team.game.hp
	for n in 500:
		if not await _step():
			return false
		if team.phase == &"ranged":
			break
	var wall := _wall(team.foot.frame * Vector3(0, 1, -1.5))
	for n in 12:
		if not await _step() or not _check(gun.state == &"idle" and team.pending[i] == -1, "blocked turn"):
			return false
	wall.free()
	var reload_start := -1
	var reload_end := -1
	for tick in 1050:
		if not await _step():
			return false
		if gun.state == &"reload":
			if reload_start == -1:
				reload_start = team.clock
			if shot_count != shots + gun.capacity or gun.rounds != 0:
				return _check(false, "closed magazine")
		elif gun.cycles > 0 and reload_end < 0:
			reload_end = team.clock
		if shot_count > shots + gun.capacity:
			break
	if not _check(reload_start >= 0 and reload_end - reload_start == gun.RELOAD and gun.cycles == 1,
			"one full reload"):
		return false
	return _check(shot_count == shots + gun.capacity + 1 and gun.rounds == gun.capacity - 1
			and team.game.hp == health - (gun.capacity + 2) * gun.damage, "resumed fire")


func _exercise() -> bool:
	for i in team.guns.size():
		for route in [&"rush", &"patrol"]:
			for evade in [false, true]:
				if not await _bout(i, route, evade):
					return false
	var center := (team.guns.size() - 1) / 2
	for timing in [&"advance", &"close", &"retreat", &"burst"]:
		if not await _counter(center, timing):
			return false
	if not await _reload(center) or not await _barrier(center):
		return false
	team.arcs.tracks[center].motion.player.free()
	return _check(not team.step() and not team.active and not team.stage.visible, "broken motion")


func _run() -> void:
	var ok := _check(_open(), "mount")
	if ok:
		ok = await _exercise()
	team.close()
	level.free()
	await process_frame
	var data := "checks=%d steps=%d bouts=%d warnings=%d hits=%d dodges=%d shots=%d landed=%d peak_mm=%.4f faults=%d" % [
			checks, steps, bouts, warnings, hits, misses, shot_count, landed, peak * 1000, faults]
	if ok:
		print("PASS close quarters | ", data)
	else:
		push_error("Interrupted " + data)
	quit(0 if ok else 1)
