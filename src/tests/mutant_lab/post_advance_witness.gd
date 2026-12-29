extends "res://tests/mutant_lab/post_falls_witness.gd"
## Exercise the whole gate sequence and keep the original damage, XP,
## impact and landing assertions. Only the braced posts may advance.

const Advance = preload("res://tests/mutant_lab/post_advance.gd")
const Controls = preload("res://tests/mutant_lab/advance_controls.gd")
var evidence := {}
var gate := Advance.new()
var steps := 0
var boots := 0
var arrivals := 0
var peak := 0.0
var last_at := Vector3.ZERO


func _init() -> void:
	posts = gate
	duel = gate
	gate.landed.connect(_landed)
	gate.footfall.connect(_foot)


func _foot(i: int, side: String, at: Vector3) -> void:
	var move := gate.moves[i]
	var tick := move.path.since * 8
	var cue: Dictionary = move.cues[move.cue - 1]
	_test(i == shooting and move.moving and not move.hit, "footfall belongs to active stride")
	_test(cue.foot == side and cue.tick <= tick and cue.tick > tick - 8, "footfall at first eligible tick")
	_test(at.is_finite() and at.distance_to(gate.bodies[i].global_position) < 1.5, "live foot")
	last_at = at
	steps += 1


func _sound(tick: int, i: int, slot: String, clip: String, at: Vector3, speed: float) -> void:
	super._sound(tick, i, slot, clip, at, speed)
	if slot == "footstep.caliche":
		_test(i == shooting and clip == "boot" and at == last_at, "footstep sound")
		boots += 1


func _block(i: int) -> bool:
	var move := gate.moves[i]
	var player := gate.game.player
	var tree := player.get_tree()
	var tick := gate.ticks
	var root := gate.bodies[i].global_position
	var phase := move.path.since
	var held := gate.guns[i].gear.carrier.global_transform
	tree.paused = true
	var ok := gate.step() and not gate.order(i) and gate.ticks == tick
	tree.paused = false
	if not _test(ok and move.path.since == phase, "pause during stride"):
		return false
	var original := player.global_transform
	player.global_position = gate.layout.roots[i] - gate.layout.axes[i] * 2.0 + Vector3.UP * 0.09
	ok = await _wait_ticks(2)
	player.global_transform = original
	if not _test(ok and move.waiting and phase == move.path.since, "occupied step lane"):
		return false
	_test(gate.bodies[i].global_position == root and gate.guns[i].gear.carrier.global_transform == held, "no creep")
	var body := gate.bodies[i]
	var local := body.transform
	body.position.x += 0.03
	_test(not gate._planted(i), "reject displaced capsule")
	body.transform = local
	if not await _wait_ticks(1):
		return false
	return _test(not move.waiting and move.path.since == phase + 1, "resume without skipping")


func _incoming(i: int) -> bool:
	var move := gate.moves[i]
	if not move:
		return await super._incoming(i)
	var gun := gate.guns[i]
	var hp := gate.game.hp
	var remaining := gun.rounds
	var start := gate.layout.roots[i]
	var count := hits
	var old := steps
	if not _test(gate.order(i) and not gate.order(i), "one approach order"):
		return false
	var arrived := -1
	var blocked := false
	for j in 240:
		if not await _wait_ticks(1):
			return false
		var body := gate.bodies[i]
		var delta := body.global_position - start
		var along := delta.dot(gate.layout.axes[i])
		_test(delta.distance_to(along * gate.layout.axes[i]) < 0.0001, "straight advance")
		if move.moving:
			_test(gun.rounds == remaining and gun.state == &"idle" and not gate.trigger, "no firing while walking")
			_test(not gate.order(i) and gate.game.hp == hp and gate._planted(i), "no repeat or early damage")
			_test(gun.gear.drift < 0.001 and gun.gear.twist < 0.003, "both grips while walking")
			peak = maxf(peak, gun.gear.drift)
			if not blocked and move.path.since == 24:
				if not await _block(i):
					return false
				blocked = true
		elif move.path and arrived < 0:
			_test(blocked and steps == old + 4 and move.cue == 4, "all four plants")
			_test(absf(along - move.stride.forward[-1]) < 0.0001, "arrived at measured endpoint")
			_test(remaining == gun.rounds and gate.trigger and gate.active == i, "commit after planting")
			arrived = gate.ticks
		if hits > count:
			arrivals += 1
			return _test(arrived >= 0 and gate.ticks - arrived >= gun.windup, "full tell after step")
	return _test(false, "timed out waiting for step and tell")


func _goal() -> void:
	_test(arrivals == gate.braced.size() and steps == 4 * arrivals, "all braced guards advanced")


func _drill() -> bool:
	if not Controls.exercise(gate, evidence, _test) or not failures.is_empty():
		return false
	var ok := await super._drill()
	_goal()
	_test(not gate.sound or boots == steps, "all boot sounds")
	print("Gate approach | arrivals=", arrivals, " feet=", steps, " audio=", boots, " drift_mm=", peak * 1000,
			" checks=", checks, " failures=", failures)
	return ok and failures.is_empty()


func run(host: Session, path: String, pin: String, layers: Array, paths: Array, i: int = 0) -> bool:
	var layout := Take.read(path, pin)
	if not Layout.valid(layout):
		return _test(false, "expected current layout")
	evidence = Advance.Proof.read(layout.encounter)
	return await super.run(host, path, pin, layers, paths, i)
