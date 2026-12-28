extends RefCounted
## Disposable 60 Hz rehearsal only. The host has already loaded the sector,
## disabled manual player input and staged its approved environment layers.
## This witness moves that player's test spawn and spends real session HP.

const Watch = preload("res://tests/mutant_lab/post_fire.gd")
const Layout = preload("res://tests/mutant_lab/post_layout.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Session = preload("res://gameplay/session.gd")
var team := Watch.new()
var checks := 0
var failures := PackedStringArray()
var hits := 0
var misses := 0
var reloads := 0
var fired_at := PackedInt32Array()
var avoid := false
var reports := 0
var tells := 0
var loads := 0


func _sound(tick: int, i: int, slot: String, clip: String, _where: Vector3, _speed: float) -> void:
	_test(tick == team.ticks, "simulation audio clock")
	var gun := team.guns[i]
	match slot:
		"combat.gunshot":
			_test(clip == "shot/" + team.cast.patterns[i] and gun.fired_at == gun.tick, "report")
			reports += 1
		"combat.turret_spinup":
			_test(clip == "warn/" + team.cast.patterns[i] and gun.state == &"windup", "spin cue")
			tells += 1
		"combat.reload":
			_test(clip == "load" and gun.state == &"reload", "ammo cue")
			loads += 1


func _test(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
	return ok


func _controls(doc: Dictionary) -> void:
	var rear := Vector3(-1, 2, 0)
	var front := Vector3(0, 1, 1)
	var tip := Vector3(0, 0, 2)
	_test(Watch.braced_grips([rear, front], tip), "high rear grip")
	_test(not Watch.braced_grips([front, rear], tip), "swapped grips")
	_test(not Watch.braced_grips([rear, front + Vector3.UP], tip), "level hands")
	_test(not Watch.braced_grips([rear, front], tip - Vector3.BACK), "short reach")
	_test(not Watch.braced_grips([rear, Vector3.INF], tip), "invalid support")
	for bad in [null, {}, [1, 3, -1, 1], [1, 3, 1, INF], [1, 3, 1, 1, 1]]:
		var copy := doc.duplicate(true)
		copy.bounds = bad
		_test(not Watch.valid(copy), "invalid bounds")
	var row := doc.duplicate(true)
	row.brace_sha256 = "hold"
	_test(not Watch.valid(row), "invalid stance pin")
	row = doc.duplicate(true)
	row.actor = "unexpected"
	_test(not Watch.valid(row), "extra field")


func _shot(from: Vector3, to: Vector3, kind: String, hit: bool, i: int) -> void:
	var gun := team.guns[i]
	var tip := gun.gear.emitter
	_test(gun.gear.drift < 0.001 and gun.gear.twist < 0.003, "both grips during discharge")
	_test(team.active == i and gun.state == &"burst", "only the ordered shooter")
	_test(from.distance_to(tip.global_position) < 0.0001, "live muzzle")
	_test(from.direction_to(to).dot(tip.global_basis.z.normalized()) > 0.99999, "barrel direction")
	_test(hit != avoid and (not hit or kind == "blood"), "sidestep or capsule")
	if gun.gear.rotor:
		_test(gun.gear.rotor.drive > 0.99, "spin-up")
	fired_at.append(gun.tick)
	hits += int(hit)
	misses += int(not hit)


func _spawn(i: int) -> bool:
	var player := team.game.player
	var aim := team.layout.axes[i]
	var mark := team.layout.marks[i]
	player.global_position = mark + Vector3.UP * 0.09
	player.velocity = Vector3.ZERO
	player.move(Vector2.ZERO)
	player.global_rotation = Vector3(0, atan2(aim.x, aim.z), 0)
	player.camera.rotation = Vector3.ZERO
	player.camera.make_current()
	for j in 32:
		await player.get_tree().physics_frame
		if not team.step():
			return _test(false, "lost watch while settling " + team.issue)
	var delta := player.global_position - mark
	return _test(player.is_on_floor() and Vector2(delta.x, delta.z).length() < 0.002, "settled mark")


func _round(i: int, dodge: bool) -> bool:
	if not await _spawn(i):
		return false
	var gun := team.guns[i]
	var player := team.game.player
	var before := team.game.hp
	var rounds := gun.rounds
	var cycles := gun.cycles
	var start := gun.tick
	var mark := player.global_position
	avoid = dodge
	fired_at.clear()
	if not _test(team.order(i) and not team.order(i), "single order %d" % i):
		return false
	for j in 360:
		player.move(Vector2.RIGHT if dodge and j >= 9 and j < 23 else Vector2.ZERO)
		await player.get_tree().physics_frame
		if not team.step():
			return _test(false, "lost watch during fire " + team.issue)
		if j == 0:
			_test(gun.state == &"windup" and fired_at.is_empty(), "tell before shot")
		if j == 8 and dodge:
			var tree := player.get_tree()
			var tick := team.ticks
			var phase := gun.gear.rotor.phase
			tree.paused = true
			var held := team.step() and team.ticks == tick and gun.gear.rotor.phase == phase
			var quiet: bool = not team.sound or team.sound.paused
			tree.paused = false
			_test(held and quiet, "paused during windup")
		if team.active < 0:
			break
	player.move(Vector2.ZERO)
	var damage := 0 if dodge else gun.damage * gun.burst
	var empty := rounds == gun.burst
	_test(team.active == -1 and gun.state == &"idle" and gun.gear.intact(), "returned to hold")
	_test(gun.rounds == (gun.capacity if empty else rounds - gun.burst), "ammo after recovery")
	_test(gun.cycles == cycles + int(empty), "reload count")
	_test(before - team.game.hp == damage, "actual session damage")
	_test(player.is_on_floor() and (not dodge or player.global_position.distance_to(mark) > 0.8), "real strafe")
	_test(fired_at.size() == gun.burst, "shot count")
	for j in fired_at.size():
		_test(fired_at[j] == start + gun.windup + 1 + j * gun.interval, "burst timing")
	if dodge:
		_test(not team.order(i), "no off-axis rearm")
	reloads += gun.cycles - cycles
	print("Post fire | row=", i, " dodge=", dodge, " fired=", fired_at, " damage=", before - team.game.hp)
	return failures.is_empty()


func _exercise(dodge_index: int) -> bool:
	if not _test(team.braced.has(dodge_index), "choose a braced role"):
		return false
	_test(not team.order(-1) and not team.order(team.guns.size()), "invalid row")
	if team.sound:
		team.sound.performed.connect(_sound)
	for i in team.guns.size():
		team.guns[i].fired.connect(_shot.bind(i))
	if not await _round(dodge_index, true):
		return false
	for i in team.guns.size():
		if not await _round(i, false):
			return false
	_test(reloads == 1 and misses == team.guns[dodge_index].burst, "one reload after dodge")
	var throttled := 0
	for schedule in team.schedules:
		throttled += schedule.held
	_test(throttled > 0, "held distant poses")
	if team.sound:
		_test(reports == hits + misses and tells == team.guns.size() + 1 and loads == reloads, "audio totals")
	var stale := team.bodies[dodge_index]
	stale.position.x += 0.1
	return _test(not team.step() and not team.ready, "close on displaced actor")


func run(host: Session, path: String, pin: String, layers: Array, paths: Array, dodge_index: int) -> bool:
	var plan := Take.read(path, pin)
	if not _test(Layout.valid(plan), "pinned layout"):
		return false
	var doc := Take.read(plan.encounter.path, plan.encounter.sha256)
	if not _test(Watch.valid(doc), "pinned fire plan"):
		return false
	_controls(doc)
	var old := host.get_parent().get_children()
	var targets := host.targets.duplicate()
	var xp: int = host.progress.xp
	if not _test(team.deploy(host, path, pin, layers, paths), "deploy " + team.issue):
		return false
	var braced := team.braced.size()
	var actors := team.guns.size()
	var work := await _exercise(dodge_index)
	host.player.move(Vector2.ZERO)
	team.close()
	_test(host.get_parent().get_children() == old and host.targets == targets and host.progress.xp == xp, "teardown")
	print("Post fire | actors=", actors, " braced=", braced, " hits=", hits, " misses=", misses,
			" reloads=", reloads, " reports=", reports, " checks=", checks, " failures=", failures)
	return work and failures.is_empty()
