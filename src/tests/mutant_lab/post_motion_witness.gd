extends "res://tests/mutant_lab/post_fire_witness.gd"
## Run only in a fresh 60 Hz sector. This moves the test spawn and consumes
## real session HP. Impact requests exercise the animation hook directly.

const Motion = preload("res://tests/mutant_lab/post_motion.gd")
var motion := Motion.new()
var peak_grip := 0.0
var peak_twist := 0.0


func _sheets(doc: Dictionary) -> void:
	_test(not Motion.sheets(doc).is_empty(), "available tracks")
	var copy := doc.duplicate(true)
	copy.sets.append(copy.sets[0])
	_test(Motion.sheets(copy).is_empty(), "repeated set")
	copy = doc.duplicate(true)
	copy.sets[0].flinch = copy.sets[0].stagger
	_test(Motion.sheets(copy).is_empty(), "repeated reaction")
	copy = doc.duplicate(true)
	copy.sets[0].idle.erase("report")
	_test(Motion.sheets(copy).is_empty(), "missing proof")


func _evidence(doc: Dictionary, index: int) -> void:
	var item := team.guns[index].gear
	var row: Dictionary = Motion.sheets(doc)[item.stance_pin]
	_test(Motion.Tracks._proof(item, row, "idle", false) == 0, "no fallback to standard hold")
	var swapped := row.duplicate(true)
	swapped.flinch.report = row.stagger.report
	_test(Motion.Tracks._proof(item, swapped, "flinch", true) == 0, "wrong report")
	var ref: Dictionary = row.flinch.report
	var proof := Take.read(ref.path, ref.sha256)
	var contact: Dictionary = proof.result.contact
	var count := int(proof.result.poses)
	var copy := contact.duplicate(true)
	copy.feet.l.min_y_mm = [0, 1]
	_test(not Motion.Tracks._planted(copy, count), "lost sole")
	copy = contact.duplicate(true)
	copy.new_deforming_pair_ticks = 1
	_test(not Motion.Tracks._planted(copy, count), "new deformation")
	copy = contact.duplicate(true)
	copy.feet.r.contact_ranges[0][1] -= 1
	_test(not Motion.Tracks._planted(copy, count), "missing last frame")


func _next(i: int) -> bool:
	await team.game.get_tree().physics_frame
	if not team.step():
		return _test(false, "lost layer " + team.issue)
	var gear := team.guns[i].gear
	peak_grip = maxf(peak_grip, gear.drift)
	peak_twist = maxf(peak_twist, gear.twist)
	return true


func _recall(i: int) -> bool:
	var track := motion.layers[i]
	var gun := team.guns[i]
	var rounds := gun.rounds
	var hp := team.game.hp
	if not _test(team.order(i), "recall from current breath"):
		return false
	if not _test(motion.respond(i, false) and not team.order(i), "hit preempts recall"):
		return false
	var seen := false
	var strong := false
	for j in 200:
		if not await _next(i):
			return false
		if track.impact.current == track.impact.short and track.impact.age == 3:
			seen = true
			var tick := team.ticks
			var tree := team.game.get_tree()
			tree.paused = true
			var ok := team.step() and not motion.respond(i, true) and team.ticks == tick
			tree.paused = false
			_test(ok and track.impact.age == 3, "paused reaction")
			_test(motion.respond(i, true) and motion.respond(i, false), "escalate once")
		strong = strong or track.impact.current == track.impact.long
		if team.active < 0:
			break
	_test(seen and strong and team.active == -1 and not track.engaged, "response chain ends")
	_test(team.game.hp == hp and gun.rounds == rounds, "no queued shot or free ammunition")
	if not await _next(i):
		return false
	return _test(track.idle.phase > 0 and not track.returning, "breathing resumed")


func _burst(i: int, stop: bool) -> bool:
	var gun := team.guns[i]
	var track := motion.layers[i]
	var hp := team.game.hp
	var rounds := gun.rounds
	var contact := false
	fired_at.clear()
	if not _test(team.order(i), "ordered from idle"):
		return false
	for j in 330:
		if not await _next(i):
			return false
		if stop and not contact and fired_at.size() == 1 and gun.tick == fired_at[0] + 2:
			contact = motion.respond(i, true)
			_test(contact and track.impact.lead > 0 and not team.trigger, "react during recoil")
		if team.active < 0:
			break
	var count := 1 if stop else gun.burst
	_test(stop == contact and team.active < 0 and gun.state == &"idle", "completed firing order")
	_test(fired_at.size() == count and gun.rounds == rounds - count, "rounds after interruption")
	_test(hp - team.game.hp == count * gun.damage, "session HP")
	_test(not gun.gear.rotor or gun.gear.rotor.drive == 0.0, "stopped barrels")
	return failures.is_empty()


func _windup(i: int) -> bool:
	var gun := team.guns[i]
	var other := (i + 1) % team.guns.size()
	var rounds := gun.rounds
	var hp := team.game.hp
	if not _test(team.order(i), "start spin-up"):
		return false
	var interrupted := false
	var overlap := false
	for j in 160:
		if not await _next(i):
			return false
		if not interrupted and gun.state == &"windup" and gun.elapsed == 5:
			interrupted = motion.respond(other, false) and motion.respond(i, true)
		overlap = overlap or (team.guns[other].state == &"stagger" and gun.state == &"stagger")
		if team.active < 0 and not motion.layers[other].engaged:
			break
	_test(interrupted and overlap and team.active == -1, "independent responses during spin-up")
	return _test(hp == team.game.hp and rounds == gun.rounds, "cancel before discharge")


func _actors(index: int) -> bool:
	if not _test(index in team.braced and team.guns.size() > 1, "braced role"):
		return false
	_test(not motion.respond(-1, true) and not motion.respond(team.guns.size(), false), "invalid row")
	if team.sound:
		team.sound.performed.connect(_sound)
	for i in team.guns.size():
		team.guns[i].fired.connect(_shot.bind(i))
	for i in team.guns.size():
		if not await _spawn(i) or not await _recall(i):
			return false
		if i == index and not await _windup(i):
			return false
		if not await _burst(i, i == index):
			return false
	if team.sound:
		_test(hits == reports and tells == team.guns.size() + 1, "no stale reports")
	var held := 0
	for track in motion.layers:
		if track.idle.schedule:
			held += track.idle.schedule.held
	if OS.get_environment("MUTANT_LAB_PROFILE") == "mobile":
		_test(held > 0, "distant breathing cadence")
	_test(peak_grip < 0.001 and peak_twist < 0.003, "continuous two-hand attachment")
	team.bodies[index].position.x += 0.2
	return _test(not team.step() and not motion.respond(index, false), "unload on displacement")


func run(host: Session, path: String, pin: String, layers: Array, paths: Array, dodge_index: int) -> bool:
	team = motion
	var plan := Take.read(path, pin)
	if not _test(Layout.valid(plan), "sector"):
		return false
	var doc := Take.read(plan.encounter.path, plan.encounter.sha256)
	if not _test(not Motion.sheets(doc).is_empty(), "pinned clips"):
		return false
	_sheets(doc)
	var targets := host.targets.duplicate()
	var old := host.get_parent().get_children()
	var xp: int = host.progress.xp
	if not team.deploy(host, path, pin, layers, paths):
		return _test(false, "deploy " + team.issue)
	var braced := team.braced.size()
	if dodge_index in team.braced:
		_evidence(doc, dodge_index)
	var ok := await _actors(dodge_index)
	host.player.move(Vector2.ZERO)
	team.close()
	_test(host.get_parent().get_children() == old and host.targets == targets and host.progress.xp == xp, "teardown")
	print("Post motion | braced=", braced, " hits=", hits, " reports=", reports, " checks=", checks,
			" peak grip mm=", peak_grip * 1000, " peak twist=", peak_twist, " failures=", failures)
	return ok and failures.is_empty()
