extends "res://tests/mutant_lab/post_duel_witness.gd"
## Miss, pause and retirement of live targets in a separate disposable world.


func _miss(i: int) -> bool:
	if not await _spawn(i):
		return false
	var host := team.game
	var count := _stock()
	var xp: int = host.progress.xp
	var tick := team.ticks
	var tree := host.get_tree()
	tree.paused = true
	_test(not team.order(i) and team.step() and team.ticks == tick, "paused post")
	tree.paused = false
	var eye := host.player.camera
	eye.rotation.x = 1.1
	_test(host.aim(60) not in host.targets, "clear aim above actor")
	duel.facets.contact.connect(_surface)
	duel.received.connect(_replied)
	_test(host.shoot() and not duel.facets.pending, "real miss")
	eye.rotation.x = 0
	if not await _wait_ticks(host.delay) or not await _drain():
		return _test(false, "settle after miss")
	_test(_stock() == count - 1 and xp == host.progress.xp, "shot spent without reward")
	_test(delivered == 0 and classified.is_empty(), "no speculative response, spark or surface cue")
	return failures.is_empty()


func run(host: Session, path: String, pin: String, parents: Array, paths: Array, i: int = 0) -> bool:
	team = duel
	var targets := host.targets.duplicate()
	var records := host.enemies.duplicate(true)
	var parent := host.get_parent()
	var children := parent.get_children()
	var start: Dictionary = host.saves.snapshot()
	var on_fire: int = host.armory.fired.get_connections().size()
	var on_hit: int = host.armory.struck.get_connections().size()
	var points := [[[1, 3], [8, 9]]]
	var decoded: Array = JSON.parse_string(JSON.stringify(points))
	_test(Layout.same_routes(decoded, points), "integer and JSON routes")
	for changed in [[[[8, 9], [1, 3]]], [[[1.000000001, 3], [8, 9]]],
			[[[true, 3], [8, 9]]], [[[1, 3]]], [[null, [8, 9]]], [], [null]]:
		_test(not Layout.same_routes(decoded, changed), "reject changed route")
	for invalid in [[[]], [[[1, 2]]], [[[1, 2], [1, 2]]]]:
		_test(not Layout.same_routes(invalid, invalid), "reject degenerate paths")
	if not Layout.valid_routes(paths):
		return _test(false, "host routes before witness")
	var moved := paths.duplicate(true)
	moved[0][0][0] += 0.125
	_test(not team.deploy(host, path, pin, parents, moved), "moved path before spawn")
	_test(not team.deploy(host, path, "0".repeat(64), parents, paths), "stale plan pin")
	_test(not team.ready and host.targets == targets and host.enemies == records, "early rollback")
	if not team.deploy(host, path, pin, parents, paths):
		return _test(false, "deploy " + team.issue)
	_test(host.saves.snapshot() == start, "no persistence fields added")
	_test(host.targets.slice(0, targets.size()) == targets, "existing targets retain order")
	if not await _miss(i):
		team.close()
		return false
	var now: Dictionary = host.saves.snapshot()
	_test(start.runtime.sector_deltas == now.runtime.sector_deltas, "no sector edits")
	_test("lab_mutant_" not in JSON.stringify(now), "no temporary identifiers in snapshot")
	var other := (i + 1) % team.guns.size()
	var external := duel.roster.rows[other].profile.duplicate(true)
	host.enemies[external.id] = external
	_test(not duel.roster.intact(other) and not team.order(other), "replaced profile")
	var key := duel.roster.rows[i].id
	var count := host.targets.size()
	team.bodies[i].free()
	_test(host.targets.size() == count - 1 and key not in host.enemies, "unlink before deletion")
	_test(not team.step() and not team.ready, "abort after retiring a live actor")
	team.close()
	_test(is_same(host.enemies.get(external.id), external), "foreign replacement survives teardown")
	host.enemies.erase(external.id)
	_test(host.targets == targets and host.enemies == records, "retain unrelated targets and profiles")
	_test(parent.get_children() == children and host.saves.snapshot() == now, "no orphans or save changes")
	_test(on_fire == host.armory.fired.get_connections().size(), "no fire listeners left")
	_test(on_hit == host.armory.struck.get_connections().size(), "no strike listeners left")
	print("Post retirement | checks=", checks, " failures=", failures)
	return failures.is_empty()
