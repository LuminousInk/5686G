extends SceneTree
## Native group regression. Uses the same review yard and action as the scene.
## Pass a mismatched but correctly pinned companion file to test rollback.

const Volley = preload("res://tests/mutant_lab/volley.gd")
const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var world := Node3D.new()
var parent := Node3D.new()
var team := Volley.new()
var checks := 0
var shots: Array[Array] = []
var reloads := 0
var front := 0
var last := 0
var expected := 0
var total := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Failed volley check " + note)
		return false
	checks += 1
	return true


func _data(path: String, digest: String) -> bool:
	var original := Take.read(path, digest)
	if not _check(Arsenal.valid(original), "arsenal"):
		return false
	var copy := original.duplicate(true)
	copy.loadouts[0].pattern = "unknown"
	if not _check(not Arsenal.valid(copy), "unknown pattern"):
		return false
	copy = original.duplicate(true)
	copy.loadouts[1].ref = copy.loadouts[0].ref
	if not _check(not Arsenal.valid(copy), "duplicate loadout"):
		return false
	copy = original.duplicate(true)
	copy.loadouts[0].source = "unexpected"
	return _check(not Arsenal.valid(copy), "actor substitution")


func _setup(args: PackedStringArray) -> bool:
	root.add_child(world)
	world.add_child(parent)
	parent.position = View.MARK
	if args.size() not in [2, 4] or not _data(args[0], args[1]):
		return false
	if args.size() == 4:
		if not _check(_data(args[2], args[3]) and not team.open(parent, args[2], args[3]) and \
				team.arsenal.items.is_empty() and team.arsenal.roster.members.is_empty() and \
				parent.get_child_count() == 0, "rollback"):
			return false
	if not _check(team.open(parent, args[0], args[1]), "open"):
		return false
	View.new().prepare(world)
	team.shot.connect(_shot)
	team.cue.connect(_cue)
	var people := team.arsenal.roster.members
	var rigs := {}
	var lookup := {}
	var data := Take.read(args[0], args[1])
	var count := 0
	for i in people.size():
		var actor := people[i]
		var gun := team.guns[i]
		var first := people[0]
		if not actor._showing_detail() or not actor.holding or rigs.has(actor.actor.skeleton):
			return false
		if actor.display.digest != first.display.digest or actor.surfaces != first.surfaces:
			return false
		rigs[actor.actor.skeleton] = true
		front = maxi(front, gun.windup + 1)
		last = maxi(last, gun.burst * gun.interval)
		expected += gun.burst
		var entry: Dictionary = data.loadouts[i].ref
		var record := Take.read(entry.path, entry.sha256)
		for key in ["item", "support", "meter"]:
			if not record.has(key):
				continue
			var piece: Node3D = gun.gear.meter.root if key == "meter" else gun.gear.get(key)
			var mesh := piece.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var source: String = record[key].path
			if lookup.has(source) and lookup[source][0] == record[key]:
				if lookup[source][1] == mesh or lookup[source][1].mesh != mesh.mesh:
					return false
				count += 1
			lookup[source] = [record[key], mesh]
	return _check(team.arsenal.reused == count and people.size() == rigs.size(), "mesh sharing")


func _shot(i: int, start: Vector3, end: Vector3, kind: String, hit: bool) -> void:
	var tip := team.guns[i].gear.emitter
	shots.append([i, team.clock, start, end, kind, hit, tip.global_position, tip.global_basis.z.normalized()])
	total += 1


func _cue(_index: int, name: StringName, _at: Vector3) -> void:
	if name == &"combat.reload":
		reloads += 1


func _steps(count: int, axis := 0.0) -> bool:
	for i in count:
		if not team.step(axis):
			return false
	return true


func _group() -> bool:
	var n := team.guns.size()
	var hp := team.game.hp
	var damage := team.guns[0].damage
	if not _check(not team.order(n) and team.order() and not team.order(), "one order only"):
		return false
	if not _check(_steps(front - 1) and shots.is_empty(), "windups"):
		return false
	if not _check(_steps(1) and shots.size() == n and team.game.hp == hp - n * damage, "volley"):
		return false
	if not _check(team.pool.flare.visible and team.pool.extras.size() == n - 1, "muzzle pool"):
		return false
	for i in n:
		var flare := team.pool.flare if i == n - 1 else team.pool.extras[i]
		if not flare.visible or flare.global_position.distance_to(shots[i][2]) > 0.001:
			return false
	if expected * damage >= hp:
		team.game.invincible = true
	if not _steps(1):
		return false
	for i in n:
		var flash := team.pool.flare if i == n - 1 else team.pool.extras[i]
		var emitter := team.guns[i].gear.emitter
		if not flash.visible or flash.global_position.distance_to(emitter.global_position) > 0.001 or \
				team.pool.rounds[i].from.distance_to(shots[i][2]) > 0.001:
			return false
	if not _check(team.pool.flash.global_position.distance_to(team.pool.flare.global_position) < 0.001,
			"flashes follow each grip while tracers stay on the fired line"):
		return false
	if not _check(_steps(last + Volley.Fire.RECOVER - 1) and shots.size() == expected, "burst size"):
		return false
	var damage_events := n if team.game.invincible else expected
	if not _check(team.game.hp == hp - damage_events * damage, "session HP"):
		return false
	var counts := PackedInt32Array()
	counts.resize(n)
	for shot in shots:
		var i: int = shot[0]
		var gun := team.guns[i]
		var start: Vector3 = shot[2]
		var end: Vector3 = shot[3]
		if shot[1] != front + counts[i] * gun.interval or shot[4] != "blood" or not shot[5]:
			return false
		if start.distance_to(shot[6]) > 0.001 or start.direction_to(end).dot(shot[7]) < 0.99999:
			return false
		counts[i] += 1
	for i in n:
		var gun := team.guns[i]
		if counts[i] != gun.burst or gun.rounds != gun.burst or gun.state != &"idle":
			return false
	team.game.invincible = true
	var protected_hp := team.game.hp
	if not _check(team.order() and _steps(front + last + Volley.Fire.RECOVER + 1), "second volley"):
		return false
	if not _check(shots.size() == expected * 2 and team.game.hp == protected_hp, "protected"):
		return false
	if not _check(reloads == n and not team.order(), "reload lockout"):
		return false
	if not _steps(Volley.Fire.RELOAD):
		return false
	for gun in team.guns:
		if gun.state != &"idle" or gun.rounds != gun.capacity:
			return false
	team.game.invincible = false
	return _check(team.reset(), "reset")


func _dodge() -> bool:
	var hp := team.game.hp
	shots.clear()
	team.game.modal = "review"
	if not _check(not team.order() and _steps(2) and team.clock == 0, "modal"):
		return false
	team.game.modal = ""
	if not _check(team.order() and _steps(front - 12), "move after lock"):
		return false
	# Let Jolt synchronize the moving capsule across real physics ticks.
	for i in 12:
		await physics_frame
		if not team.step(1.0):
			return false
	await physics_frame
	if not _steps(last):
		return false
	print("PRIVATE dodge x=", team.player.position.x, " hp=", team.game.hp, " shots=", shots.size())
	if not _check(team.game.hp == hp and team.player.position.x > 0.6 and shots.size() == expected, "dodge"):
		return false
	for shot in shots:
		if shot[5]:
			return false
	return _check(team.reset(), "reset after sidestep")


func _single() -> bool:
	shots.clear()
	var gun := team.guns[0]
	if not _check(team.order(0) and _steps(gun.windup + 1 + last) and shots.size() == gun.burst, "selected row"):
		return false
	for shot in shots:
		if shot[0] != 0 or not shot[5]:
			return false
	team.game.hp = 0
	var stop := team.clock
	if not _check(not team.order() and _steps(12) and team.clock == stop, "down"):
		return false
	if not _check(team.reset(), "restart"):
		return false
	if not _check(team.order() and _steps(front - 1), "preflight"):
		return false
	var previous := total
	team.arsenal.items[-1].support.free()
	return _check(not team.step() and not team.active and not team.stage.visible and total == previous, "lost prop")


func _run() -> void:
	var ok := _setup(OS.get_cmdline_user_args())
	var count := team.guns.size()
	var shared := team.arsenal.reused
	await physics_frame
	await physics_frame
	if ok:
		ok = _group() and await _dodge()
	await physics_frame
	if ok:
		ok = _single()
	# Reproduce main scene shutdown, where PREDELETE can run after exit.
	world.remove_child(parent)
	team.close()
	if ok:
		ok = _check(parent.get_child_count() == 0, "cleanup")
	parent.free()
	world.free()
	await process_frame
	if ok:
		print("PASS volley | checks=%d actors=%d shots=%d shared=%d | formation, timing, aim, dodge, reload, stop" % [
			checks, count, total, shared])
	else:
		push_error("Volley stopped after %d checks" % checks)
	quit(0 if ok else 1)
