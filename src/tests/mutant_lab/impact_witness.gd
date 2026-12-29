extends SceneTree
## Exercises the incoming hit on occupied hands without pulling in a world or save.

const Line = preload("res://tests/mutant_lab/reactive_line.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Reaction = preload("res://tests/mutant_lab/armed_reaction.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Sweep = preload("res://tests/mutant_lab/interrupt_sweep.gd")

var team := Line.new()
var world := Node3D.new()
var parent := Node3D.new()
var checks := 0
var shots := 0
var responses := 0
var samples := 0
var drift := 0.0
var valid := true


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Armed reaction failure at " + note)
		return false
	checks += 1
	return true


func _fired(i: int, from: Vector3, _to: Vector3, _kind: String, hit: bool) -> void:
	shots += 1
	var gun := team.guns[i]
	valid = valid and hit and gun.state == &"burst" and not gun.reaction.current
	valid = valid and gun.gear.emitter.global_position.distance_to(from) < 0.001


func _setup() -> bool:
	root.add_child(world)
	world.add_child(parent)
	parent.position = View.MARK
	var args := OS.get_cmdline_user_args()
	var exhaustive := args.size() == 3 and args[2] == "--phases"
	if (args.size() != 2 and not exhaustive) or not team.open(parent, args[0], args[1]):
		return false
	var data := Take.read(args[0], args[1])
	for bad in [null, data.stagger, {}, {"path": "", "sha256": data.stance}]:
		var copy := data.duplicate(true)
		copy.flinch = bad
		if not _check(not Line.valid(copy), "bad source"):
			return false
	View.new().prepare(world)
	team.shot.connect(_fired)
	team.reacted.connect(func(_i, _strong, _tick): responses += 1)
	team.game.invincible = true
	return team.guns.size() >= 2


func _ticks(n: int) -> bool:
	for k in n:
		if not team.step() or not valid:
			return false
		for gun in team.guns:
			var gear := gun.gear
			if not gear.emitter.is_visible_in_tree() or not gear.wearer.display.visible_on_rig():
				return false
			if gear.meter and not is_equal_approx(gear.meter.reading, float(gun.rounds) / gun.capacity):
				return false
			drift = maxf(drift, gear.drift)
	return true


func _sweep(i: int, motion: Take) -> bool:
	var gear := team.guns[i].gear
	var stance := Bridge.capture(gear.stance.rig)
	var home := gear.emitter.global_position
	var travel := 0.0
	var last := roundi(motion.animation.length * Take.RATE) * 4
	motion.begin()
	for k in last + 1:
		var t := k / float(last)
		if not gear._sample(motion, t * motion.animation.length, t, 5.0):
			return false
		drift = maxf(drift, gear.drift)
		travel = maxf(travel, home.distance_to(gear.emitter.global_position))
		samples += 1
	if not _check(Bridge.matches(gear.stance.rig, stance) and travel > 0.025 and
			home.distance_to(gear.emitter.global_position) < 0.001, "return to equipped hold"):
		return false
	gear.stance.begin()
	return gear.sample(0.0, 0.0, 5.0)


func _windup() -> bool:
	if not _check(team.start(&"rush") and not team.respond(0, false), "planted only"):
		return false
	if not _check(_ticks(team.ends) and team.mode == &"arrived" and _ticks(3), "approach and warn"):
		return false
	for i in team.guns.size():
		if not _check(team.respond(i, false) and team.pending[i] == -1, "cancel pending shot"):
			return false
	var sample := team.responses[0]
	if not _check(_ticks(4) and not team.order(), "no firing during reaction"):
		return false
	var left := sample.remaining
	team.game.modal = "pause"
	if not _check(_ticks(5) and sample.remaining == left and not team.respond(0, true), "paused"):
		return false
	team.game.modal = ""
	if not _check(team.respond(0, false) and sample.remaining == left, "no restart"):
		return false
	if not _check(team.respond(0, true) and sample.escalate, "escalation"):
		return false
	var total := left + Reaction.duration(sample.long)
	if not _check(team.respond(0, true) and sample.remaining == total, "bounded escalation"):
		return false
	if not _check(_ticks(total - 1) and not team.order(), "still reacting"):
		return false
	return _check(_ticks(1) and team.can_order() and shots == 0, "clean windup interruption")

func _burst() -> bool:
	if not team.order():
		return false
	for j in 90:
		if not _ticks(1):
			return false
		if shots:
			break
	if not _check(shots == team.guns.size() and _ticks(2), "first rounds"):
		return false
	var longest := 0
	for i in team.guns.size():
		var reaction := team.responses[i]
		if not _check(team.respond(i, i % 2 == 0) and reaction.lead > 0, "return from recoil"):
			return false
		if i == 1:
			if not _check(team.respond(i, true) and reaction.current == reaction.long, "upgrade before entry"):
				return false
		longest = maxi(longest, reaction.remaining)
	if not _check(_ticks(longest) and team.can_order() and shots == team.guns.size(), "break burst"):
		return false
	for gun in team.guns:
		if not _check(gun.rounds == gun.capacity - 1 and not gun.reaction.current, "one round spent"):
			return false
	return true


func _reload() -> bool:
	# After the first interruption a single-round burst can empty a magazine
	# before its neighbors. Verify the early reload without ordering that row
	# to shoot again while trying to empty the others.
	if not team.order() or not _ticks(255):
		return false
	for gun in team.guns:
		var early := gun.burst == 1
		var expected := gun.capacity if early else gun.burst - 1
		if not _check(gun.cycles == int(early) and gun.rounds == expected, "individual refill"):
			return false
	var total := shots
	if not _check(team.reset() and team.start(&"patrol") and _ticks(team.ends), "fresh magazines"):
		return false
	for gun in team.guns:
		total += gun.capacity
		if not gun.gear.reload_take:
			return false
	for n in 2:
		if n > 0 and not team.order():
			return false
		for k in 250:
			if not _ticks(1):
				return false
			if (n == 0 and team.can_order()) or (n == 1 and team.guns.all(func(g): return g.state == &"reload")):
				break
	if not _check(shots == total and _ticks(36), "empty"):
		return false
	var longest := 0
	for i in team.guns.size():
		var gun := team.guns[i]
		if not _check(gun.state == &"reload" and gun.reload_phase > 0.0 and team.respond(i, true), "interrupt refill"):
			return false
		if not _check(gun.return_ticks > 0 and gun.cooldown == gun.return_ticks + gun.reaction.remaining, "clock"):
			return false
		longest = maxi(longest, gun.cooldown)
	for k in longest:
		if not _ticks(1):
			return false
		for gun in team.guns:
			if gun.cycles or gun.rounds or shots != total:
				return false
	if not _check(_ticks(Fire.RELOAD + 1) and team.can_order(), "fresh reload"):
		return false
	var warning := 0
	for gun in team.guns:
		warning = maxi(warning, gun.windup)
		if not _check(gun.cycles == 1 and gun.rounds == gun.capacity, "one credit"):
			return false
	return _check(team.order() and _ticks(warning + 1) and shots == total + team.guns.size(), "resume fire")


func _reset() -> bool:
	if not _check(team.respond(0, true) and _ticks(4) and team.reset(), "reset mid-hit"):
		return false
	for gun in team.guns:
		if not _check(not gun.reaction.current and gun.rounds == gun.capacity and gun.tick == 0, "clear response"):
			return false
	team.guns[0].interrupt(true)
	if not _check(not team.respond(0, false) and _ticks(1) and team.guns[0].state == &"defeat", "defeat lock"):
		return false
	team.responses.back().long.player.free()
	return _check(not team.step() and not team.active and not team.stage.visible and not team.reset(), "lost player")


func _run() -> void:
	var ok := _check(_setup(), "mount")
	await physics_frame
	await physics_frame
	if ok:
		ok = _check(not team.respond(-1, true) and not team.respond(team.guns.size(), false), "invalid row")
	if ok:
		for i in team.guns.size():
			var response := team.responses[i]
			if not _sweep(i, response.short) or not _sweep(i, response.long):
				ok = false
				break
	if ok:
		ok = _check(team.reset(), "restore") and _windup() and _burst() and _reload()
	if ok and OS.get_cmdline_user_args().size() == 3:
		var sweep := Sweep.new()
		var before := shots
		ok = _check(team.reset(), "prepare sweep")
		for gun in team.guns:
			ok = ok and _check(sweep.run(gun), "phase sweep")
		drift = maxf(drift, sweep.peak_drift)
		ok = ok and _check(sweep.limit() and shots == before, "no shot from interruption")
	if ok:
		ok = _reset()
	world.remove_child(parent)
	team.close()
	ok = ok and valid and _check(team.responses.is_empty() and parent.get_child_count() == 0, "released")
	parent.free()
	world.free()
	await process_frame
	if ok:
		print("PASS armed reactions | checks=%d poses=%d shots=%d hits=%d drift_mm=%.6f" % [
			checks, samples, shots, responses, drift * 1000.0])
	else:
		push_error("Interrupted after %d checks, %d samples and %d shots" % [checks, samples, shots])
	quit(0 if ok else 1)
