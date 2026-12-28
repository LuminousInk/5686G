extends SceneTree
## One standing contact, one real sidestep, and interruptions on both sides
## of contact for every loadout. Exercise the ordinary session and firing verb.

const Line = preload("res://tests/mutant_lab/terminal_line.gd")
const Arcs = preload("res://tests/mutant_lab/sweep_set.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")

var arcs := Arcs.new()
var team := Line.new()
var world := Node3D.new()
var checks := 0
var warnings := 0
var hits := 0
var misses := 0
var fired := 0
var faults := 0
var entered := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("Close attack test at " + message)
		return false
	checks += 1
	return true


func _cue(i: int, event: StringName, at: Vector3) -> void:
	if event not in [&"sweep_warn", &"sweep_hit", &"sweep_miss"]:
		return
	var track := arcs.tracks[i]
	var gun := team.guns[i]
	if not at.is_finite() or at.distance_to(track.point()) > 0.00001 or gun.state != &"sweep":
		faults += 1
	if event == &"sweep_warn":
		entered = gun.tick
		warnings += 1
		return
	if gun.tick - entered != track.impact / track.STEP:
		faults += 1
	hits += int(event == &"sweep_hit")
	misses += int(event == &"sweep_miss")


func _open() -> bool:
	var args := OS.get_cmdline_user_args()
	root.add_child(world)
	if args.size() != 4 or not team.open(world, args[0], args[1]):
		return false
	var plan := Take.read(args[2], args[3])
	if not arcs.mount(team.arsenal, team.course.arsenal.sha256, plan):
		return false
	team.cue.connect(_cue)
	team.shot.connect(func(_i, _a, _b, _k, _hit): fired += 1)
	return true


func _steps(gun: Fire, count: int, trigger := false) -> bool:
	for n in count:
		if not gun.advance(trigger):
			return false
	return true


func _stage(i: int) -> bool:
	if not team.reset():
		return false
	var gun := team.guns[i]
	var track := arcs.tracks[i]
	var hero := team.player
	hero.global_basis = gun.gear.wearer.visual.global_basis.orthonormalized()
	hero.global_position = track.target()
	await physics_frame
	await physics_frame
	var before := warnings
	if not _check(not gun.swing(arcs.tracks[(i + 1) % arcs.tracks.size()]), "wrong item"):
		return false
	return _check(gun.swing(track) and not gun.swing(track) and warnings == before + 1, "single warning")


func _standing(i: int, evade: bool) -> bool:
	if not await _stage(i):
		return false
	var gun := team.guns[i]
	var hp := team.game.hp
	var slot := gun.melee.warning
	var lock := gun.melee.finish
	var contact := hits
	var escaped := misses
	var before := fired
	var hero := team.player
	if not _check(_steps(gun, slot - 3, true) and fired == before and hp == team.game.hp, "tell"):
		return false
	if evade:
		var start := hero.global_position
		hero.move(Vector2.RIGHT)
		for n in 2:
			await physics_frame
			hero._physics_process(1.0 / 60)
			if not gun.advance(false):
				return false
		hero.move(Vector2.ZERO)
		await physics_frame
		if not _check(start.distance_to(hero.global_position) > 0.08, "player sidestep"):
			return false
	elif not _steps(gun, 2):
		return false
	team.game.modal = "pause"
	var instant := gun.tick
	if not _check(_steps(gun, 6, true) and gun.tick == instant and team.game.hp == hp, "paused warning"):
		return false
	team.game.modal = ""
	if not gun.advance(true):
		return false
	var loss := 0 if evade else int(team.game.opponent.game_damage)
	if not _check(hits == contact + int(not evade) and misses == escaped + int(evade) and
			team.game.hp == hp - loss and gun.rounds == gun.capacity and gun.cycles == 0, "one contact"):
		return false
	if not _check(gun.melee.resolve(team.game, gun.shooter, gun.damage, gun.elapsed).is_empty()
			and team.game.hp == hp - loss and not gun.swing(arcs.tracks[i]), "reject duplicate"):
		return false
	if not _check(_steps(gun, lock - slot - 1, true) and gun.state == &"sweep" and fired == before,
			"no early order"):
		return false
	return _check(gun.advance(true) and gun.state == &"idle" and not gun.melee.track and
			gun.rounds == gun.capacity and team.game.hp == hp - loss and not faults, "recover")


func _counter(i: int, offset: int) -> bool:
	if not await _stage(i):
		return false
	var gun := team.guns[i]
	var track := arcs.tracks[i]
	var hp := team.game.hp
	var expected := int(offset >= 0)
	var contact := hits
	var escaped := misses
	var count := gun.melee.warning + offset
	var health := int(gun.shooter.get_meta("hp"))
	if not _steps(gun, count) or not team.receive(i, 1, offset < 0):
		return false
	var retained := gun.return_ticks
	var deadline := entered + count - offset + Fire.Sweep.COOLDOWN
	if not _check(retained > 0 and gun.melee.returning and gun.state == &"stagger" and
			gun.shooter.get_meta("hp") == health - 1, "interrupt"):
		return false
	var last := gun.melee.phase
	for j in retained:
		if not gun.advance(true):
			return false
		if gun.melee.track:
			var change := gun.melee.phase - last
			if (offset < 0 and change > 0.00001) or (offset >= 0 and change < -0.00001):
				return _check(false, "turnaround direction")
			last = gun.melee.phase
	if not _check(not gun.melee.track and gun.reload_phase == 0.0, "hand back"):
		return false
	for k in 200:
		if gun.state == &"idle":
			break
		if not gun.advance(true):
			return false
	if not _check(gun.state == &"idle" and not gun.reaction.current and gun.rounds == gun.capacity and
			hits == contact + expected and misses == escaped and team.game.hp == hp - expected * gun.damage and
			(not expected or gun.tick >= deadline), "return and cooldown"):
		return false
	if not gun.swing(track):
		return false
	if not _steps(gun, 15) or not team.receive(i, health):
		return false
	var xp := team.game.progress.xp
	return _check(_steps(gun, 120, true) and xp == 20 and gun.state == &"defeat" and
			not gun.melee.track and not gun.shooter.collision_layer and hits == contact + expected, "stop")


func _burst(i: int) -> bool:
	if not await _stage(i):
		return false
	var gun := team.guns[i]
	if not _steps(gun, gun.melee.finish) or gun.state != &"idle":
		return false
	# Return to the original firing station in the fixture. Check the actual
	# subsequent shot against the usual target and capsule.
	team.player.global_basis = Basis.IDENTITY
	team.player.position = Vector3(0, 0, team.LANE)
	await physics_frame
	await physics_frame
	var before := fired
	if not _steps(gun, gun.windup + 1, true):
		return false
	return _check(fired == before + 1 and gun.rounds == gun.capacity - 1 and
			not gun.swing(arcs.tracks[i]), "resume ranged")


func _run() -> void:
	var ok := _check(_open(), "mount")
	if ok:
		for i in team.guns.size():
			if not await _standing(i, false) or not await _standing(i, true) or \
					not await _counter(i, -1) or not await _counter(i, 1) or not await _burst(i):
				ok = false
				break
	if ok:
		ok = _check(faults == 0 and hits == 3 * fired and misses == fired and fired == team.guns.size()
				and warnings == 7 * fired, "counts")
	arcs.close()
	team.close()
	world.free()
	await process_frame
	var data := "checks=%d warnings=%d hits=%d misses=%d shots=%d faults=%d" % [
		checks, warnings, hits, misses, fired, faults]
	if ok:
		print("PASS close attack | ", data)
	else:
		push_error("Interrupted " + data)
	quit(0 if ok else 1)
