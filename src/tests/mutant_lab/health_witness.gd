extends SceneTree
## Isolated targets call the real session API. No saves, shared AI, player
## weapons, world launch or global state. This checks the transition to defeat.

const Line = preload("res://tests/mutant_lab/health_line.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")

var team := Line.new()
var world := Node3D.new()
var checks := 0
var valid := true
var events := 0
var terminal := 0
var health := 0
var damage := 0
var cooldown := 0
var rounds := PackedInt32Array()
var contacts := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Health response failure at " + note)
		return false
	checks += 1
	return true


func _changed(i: int, hp: int, dead: bool, tick: int) -> void:
	var body := team.shooters[i]
	events += 1
	valid = valid and tick <= team.clock and hp >= 0 and dead == (hp == 0)
	if dead:
		terminal += 1
		valid = valid and not team.game.targets.has(body) and body.collision_layer == 0
		valid = valid and team.guns[i].state == &"defeat" and body.get_meta("state") == "dead"


func _setup() -> bool:
	root.add_child(world)
	world.position = View.MARK
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not team.open(world, args[0], args[1]) or not team.surface.ready:
		return false
	team.shot.connect(func(i, _a, _b, _kind, _hit): rounds[i] += 1)
	team.health_changed.connect(_changed)
	team.contacted.connect(func(_i, _p, _n, _k, _m): contacts += 1)
	rounds.resize(team.guns.size())
	health = team.game.opponent.max_hp
	var spec: Dictionary = team.game.data("items/weapons").weapons[0]
	damage = spec.game_damage
	cooldown = spec.cooldown_ticks
	return health > damage and damage > 0 and cooldown > 0


func _step(n: int) -> bool:
	for k in n:
		if not team.step() or not valid:
			return false
	return true


func _fresh() -> bool:
	# Simulate a session that uses physics exceptions on a defeated target.
	# Every reset must also be safe on the original session implementation.
	var first := team.shooters[0]
	if team.game.car not in first.get_collision_exceptions():
		first.add_collision_exception_with(team.game.car)
	team.receivers[0].open = 1.5
	first.remove_meta("enemy")
	if not team.reset() or team.game.targets.size() != rounds.size():
		return false
	await physics_frame
	await physics_frame
	for i in team.guns.size():
		var body := team.shooters[i]
		if not _check(team.game.targets.count(body) == 1 and body.get_meta("hp") == health and
				body.get_meta("enemy") == team.game.opponent.id and team.receivers[i].open == 1.0 and
				team.game.car not in body.get_collision_exceptions() and
				body.collision_layer == team.receivers[i].layer and not team.receivers[i].stopped and
				not team.receivers[i].waiting and not team.responses[i].current, "reset actor"):
			return false
	return _check(team.game.progress.xp == 0 and team.game.message.is_empty() and
		team.game.hp == team.game.progress.max_hp() and team.notices.is_empty(), "reset session")


func _incoming(i: int) -> bool:
	var initial := rounds[i]
	var body := team.shooters[i]
	var gun := team.guns[i]
	if not team.start(&"rush", i) or not _step(team.ends):
		return false
	await physics_frame
	if not _check(_step(gun.windup + 2) and rounds[i] == initial + 1, "one live discharge"):
		return false
	var start := team.player.camera.global_position
	var end := start.lerp(body.global_position + Vector3.UP * 1.65, 1.3)
	var required := ceili(float(health) / damage)
	var prior := contacts
	for k in required:
		if not _check(team.receive_ray(start, end, damage), "camera contact"):
			return false
		var left := maxi(0, health - damage * (k + 1))
		if not _check(body.get_meta("hp") == left and team.pending[i] < 0, "session damage"):
			return false
		if not _check(gun.state == (&"stagger" if left else &"defeat") and _step(cooldown), "interrupt"):
			return false
		if k == 0 and not _check(team.responses[i].current == team.responses[i].short, "light"):
			return false
		if k == 1 and left and not _check(team.responses[i].escalate or
				team.responses[i].current == team.responses[i].long, "follow-up"):
			return false
	if not _check(contacts == prior + required and team.game.progress.xp == 20, "one reward"):
		return false
	var before := events
	team.game.hurt(body, damage)
	team.game.hurt(body, damage)
	if not _check(not team.receive_ray(start, end, damage) and not team.order(i) and
			not team.receive(i, damage) and _step(120), "terminal lock"):
		return false
	if gun.gear.rotor and not _check(gun.gear.rotor.drive == 0.0, "spin down"):
		return false
	return _check(before == events and team.game.progress.xp == 20 and rounds[i] == initial + 1 and
			gun.rounds == gun.capacity - 1 and not team.responses[i].current, "no phantom burst")


func _formation() -> bool:
	team.game.invincible = true
	var before := rounds.duplicate()
	if not _check(team.start(&"patrol") and _step(22), "patrol"):
		return false
	var sink := team.receivers[0]
	await physics_frame
	var start := team.player.camera.global_position
	var end := start.lerp(team.shooters[0].global_position + Vector3.UP * 1.5, 1.3)
	if not _check(team.receive_ray(start, end, damage) and sink.waiting and not team.responses[0].current,
			"defer during walk"):
		return false
	if not _check(team.receive(0, damage) and sink.queued_heavy, "deferred escalation"):
		return false
	var dead := team.shooters[1]
	var xp := team.game.progress.xp
	var prior := events
	team.game.hurt(dead, health + 1)
	if not _check(events == prior and team.guns[1].state == &"defeat" and
			dead.collision_layer == 0 and team.game.progress.xp == xp + 20, "synchronous stop"):
		return false
	if not _check(_step(team.ends - 22) and team.mode == &"arrived" and events == prior + 1, "finish course"):
		return false
	if not _check(team.responses[0].current == team.responses[0].long and team.pending[0] < 0 and
			team.pending[1] < 0, "deferred hit before volley"):
		return false
	await physics_frame
	if not _step(155):
		return false
	for i in team.guns.size():
		var count := 0 if i < 2 else team.guns[i].burst
		if not _check(rounds[i] == before[i] + count, "squad response"):
			return false
	if not _check(team.order() and not team.can_order(1) and _step(155), "survivors"):
		return false
	if not _check(rounds[1] == before[1] and rounds[0] == before[0] + team.guns[0].burst, "resume"):
		return false
	for i in team.guns.size():
		if i != 1 and not team.receive(i, health + 1):
			return false
	return _check(not team.order() and team.game.targets.is_empty() and
			team.game.progress.xp == 20 * rounds.size(), "empty roster")


func _refill(i: int) -> bool:
	var gun := team.guns[i]
	var before := rounds[i]
	if not _check(team.start(&"rush", i) and _step(team.ends), "reload approach"):
		return false
	await physics_frame
	if not _check(_step(165) and team.order(i), "next magazine"):
		return false
	for k in 210:
		if not _step(1):
			return false
		if gun.state == &"reload" and gun.reload_phase >= 0.5:
			break
	if not _check(gun.state == &"reload" and gun.rounds == 0 and gun.cycles == 0, "mid-reload"):
		return false
	if not _check(team.receive(i, health) and _step(150) and gun.state == &"defeat", "reload lock"):
		return false
	return _check(rounds[i] == before + gun.capacity and gun.rounds == 0 and gun.cycles == 0 and
			team.game.progress.xp == 20, "no refill or extra shot")


func _last_one() -> bool:
	var last := rounds.size() - 1
	if not _check(team.start(&"rush", last) and _step(12), "single profile"):
		return false
	var prior := rounds.duplicate()
	if not _check(team.receive(last, health) and _step(team.ends + 110), "no arrival order"):
		return false
	return _check(prior == rounds and team.active and not team.order(last), "silent after removal")


func _run() -> void:
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var ok := _check(_setup(), "mount")
	await physics_frame
	await physics_frame
	if ok:
		var parked: StaticBody3D = team.game.car
		ok = _check(parked.is_inside_tree() and parked.collision_layer == 0 and parked.collision_mask == 0 and
				parked.get_shape_owners().is_empty(), "inert session body")
	if ok:
		team.game.modal = "pause"
		ok = _check(not team.receive(0, damage), "modal")
		team.game.modal = ""
		ok = ok and _check(not team.receive(-1, 1) and not team.receive(0, 0) and
				not team.receive(0, -1) and not team.receive(rounds.size(), damage), "invalid damage")
	if ok:
		ok = await _incoming(rounds.size() >> 1)
	if ok:
		ok = await _fresh()
	if ok:
		ok = await _formation()
	if ok:
		ok = await _fresh()
	if ok:
		ok = _last_one()
	if ok:
		ok = await _fresh()
	if ok:
		ok = await _refill(0)
	if ok:
		ok = await _fresh()
	if ok:
		ok = await _refill(rounds.size() >> 1)
	if ok:
		ok = await _fresh()
	if ok:
		team.receivers[0].free()
		ok = _check(not team.step() and not team.active and not team.reset(), "lost receiver")
	team.close()
	world.free()
	await process_frame
	# The world itself was unparented when this witness started.
	ok = ok and _check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) < orphans, "helper cleanup")
	if ok and valid and _check(team.receivers.is_empty() and team.notices.is_empty(), "released"):
		var total := 0
		for n in rounds:
			total += n
		print("PASS target response | checks=%d events=%d terminal=%d contacts=%d shots=%d" % [
			checks, events, terminal, contacts, total])
		quit(0)
	else:
		push_error("Target response interrupted after %d checks, %d events" % [checks, events])
		quit(1)
