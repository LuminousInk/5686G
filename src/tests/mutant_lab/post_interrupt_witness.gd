extends "res://tests/mutant_lab/post_advance_witness.gd"
## Interrupt a moving post through GameSession.shoot. The six-order exercise
## also covers a miss before spin-up and a fatal follow-up during the brake.

var interruptions := 0
var inherited := 0
var evaded := 0
var reacted := 0
var handoff := 0


func _until_ready(i: int) -> bool:
	for t in 240:
		if gate.active < 0 and not gate.layers[i].engaged and not gate.layers[i].returning and gate.game.delay <= 0:
			return true
		if not await _wait_ticks(1):
			return false
	return _test(false, "unreleased previous action")


func _begin(i: int, tick: int) -> bool:
	if not await _until_ready(i) or not _test(gate.order(i), "accepted moving order"):
		return false
	var move := gate.moves[i]
	for j in 200:
		if not await _wait_ticks(1):
			return false
		if move.moving and move.path.since == tick:
			return true
	return _test(false, "could not intercept advancing post")


func _evade(i: int) -> bool:
	if not await _begin(i, 18):
		return false
	var start := gate.game.player.global_position
	var count := hits + misses
	var gun := gate.guns[i]
	var before := gun.rounds
	gate.game.player.move(Vector2.RIGHT)
	if not await _wait_ticks(16):
		return false
	gate.game.player.move(Vector2.ZERO)
	_test(start.distance_to(gate.game.player.global_position) > 0.65, "physical sidestep")
	if not await _until_ready(i):
		return false
	var move := gate.moves[i]
	_test(move.cue == 4 and not move.moving and not gate.trigger, "recheck after feet plant")
	_test(before == gun.rounds and count == hits + misses, "no shot after lane lost")
	evaded += 1
	return failures.is_empty()


func _preload_damage(i: int, count: int) -> bool:
	for j in count:
		if not await _reload_player() or not await _fire_player(i, j) or not await _wait_ticks(23):
			return false
	return await _reload_player()


func _break(i: int, pre: int, tick: int) -> bool:
	if not await _preload_damage(i, pre) or not await _begin(i, tick):
		return false
	var move := gate.moves[i]
	var gun := gate.guns[i]
	var path := move.path
	var before := gun.rounds
	var prior := steps
	var end := path.frames
	var window := move.bank.choose(tick)
	var target := move.stride.forward[-1]
	if tick == 0:
		target = 0.0
		end = 0
	elif window:
		end = window.entry + window.duration()
		target = window.forward[-1]
	var hit_at := gate.ticks
	if not await _fire_player(i, pre):
		return false
	interruptions += 1
	_test(not gate.trigger and not gate.order(i), "shot cancels order")
	if pre == 3:
		while gate.game.delay > 0:
			if not await _wait_ticks(1):
				return false
		var age := path.since
		if not _test(move.moving and move.hit == 2 and age < path.frames - 1, "still braking on follow-up"):
			return false
		if not await _fire_player(i, 4):
			return false
		_test(gate.entries[i] == path and path.since == age + 1, "no brake restart on lethal hit")
		handoff += 1
	for t in 32:
		if path.since >= path.frames:
			break
		if not await _wait_ticks(1):
			return false
	var elapsed := gate.ticks - hit_at
	_test(elapsed == maxi(1, end - tick) and elapsed <= 26, "brake timing")
	_test(not move.moving and steps == prior and before == gun.rounds, "no late step or discharge")
	var expected := gate.layout.roots[i] + gate.layout.axes[i] * target
	_test(gate.bodies[i].global_position.distance_to(expected) < 0.0001, "verified brake endpoint")
	if pre >= 3:
		_test(gate.entries[i] == path and gun.state == &"defeat" and gate.active < 0, "moving defeat")
		inherited += 1
	else:
		_test(gun.state == &"stagger" and gun.reaction.current != null, "reaction after brake")
		reacted += 1
		if not await _until_ready(i) or not await _incoming(i):
			return false
		_test(move.path == path and steps == prior and not move.moving, "second order holds ground")
		for j in range(pre + 1, 5):
			if not await _reload_player() or not await _fire_player(i, j):
				return false
			if j < 4 and not await _wait_ticks(23):
				return false
	if not await _wait_ticks(70):
		return false
	return await _landing_case(i)


func _incoming(i: int) -> bool:
	# A second order after the pre-commit dodge uses the planted stance.
	var count := hits
	if not _test(gate.order(i), "retake lane"):
		return false
	for j in 150:
		if not await _wait_ticks(1):
			return false
		if hits > count:
			return true
	return _test(false, "unavailable line after dodge")


func _one(i: int) -> bool:
	if not gate.moves[i]:
		return await super._one(i)
	marks.clear()
	audible = 0
	shooting = i
	if not await _spawn(i):
		return false
	var total := (gate.moves[i].stride.forward.size() - 1) / 2
	match i % 6:
		0:
			return await _break(i, 0, 33)
		1:
			return await _break(i, 4, 44)
		2:
			return await _break(i, 3, 31)
		3:
			if not await _evade(i):
				return false
			return await super._one(i)
		4:
			return await _break(i, 0, 0)
		_:
			return await _break(i, 4, total - 3)


func _goal() -> void:
	_test(interruptions + evaded == gate.braced.size(), "exercised every mover")
	_test(reacted + inherited == interruptions and handoff > 0, "inherited and recovered")
	print("Gate interruption | stopped=", interruptions, " retained=", inherited, " reactions=", reacted,
			" handoffs=", handoff, " dodges=", evaded)
