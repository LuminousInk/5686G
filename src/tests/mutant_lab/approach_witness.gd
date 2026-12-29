extends SceneTree
## Jolt-backed handoff from measured boot contacts to the ordinary NPC burst.
## Dynamic cover must suspend the whole row, including its ammunition clock.

const Line = preload("res://tests/mutant_lab/approach.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Scene = preload("res://tests/mutant_lab/approach_range.tscn")

var team := Line.new()
var world := Node3D.new()
var parent := Node3D.new()
var checks := 0
var landings: Array[Array] = []
var shots: Array[Array] = []
var steps := 0
var total := 0
var cover: StaticBody3D
var valid := true


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if ok:
		checks += 1
	else:
		push_error("Approach failed at " + note)
	return ok


func _step(count: int) -> bool:
	for i in count:
		if not team.step():
			return false
	return true


func _landing(i: int, foot: String, at: Vector3) -> void:
	landings.append([i, foot, at, team.clock])
	valid = valid and at.is_finite() and team.guns[i].state == &"idle" and shots.is_empty()
	steps += 1


func _fired(i: int, from: Vector3, _to: Vector3, _kind: String, hit: bool) -> void:
	shots.append([i, hit, team.clock])
	valid = valid and team.mode == &"arrived" and team.guns[i].gear.emitter.global_position.distance_to(from) < 0.001
	total += 1


func _inputs(args: PackedStringArray) -> bool:
	if args.size() != 2:
		return false
	var discarded := Scene.instantiate()
	var untouched := discarded.get("panel") == null and discarded.get("anchor") == null
	discarded.free()
	if not _check(untouched, "discarded preview"):
		return false
	var data := Line.Take.read(args[0], args[1])
	if not _check(Line.Lane.valid(data) and not team.open(parent, args[0], ""), "pin"):
		return false
	for pair in [["format", 1], ["spacing", NAN], ["radius", -1], ["envelope", [1, 2, 0, 4]],
			["arsenal", {}], ["patrol", null], ["rush", false], ["extra", 1]]:
		var bad := data.duplicate(true)
		bad[pair[0]] = pair[1]
		if not _check(not Line.Lane.valid(bad), "bad " + str(pair[0])):
			return false
	for field in ["tick", "foot"]:
		var bad := data.duplicate(true)
		bad.rush.footfalls[1][field] = bad.rush.footfalls[0][field]
		if not _check(not Line.Lane.valid(bad), "invalid contact " + field):
			return false
	if not _check(not Line.Lane.separate(data, 2, data.radius), "crossing lanes"):
		return false
	if not _check(team.open(parent, args[0], args[1]) and not team.open(parent, args[0], args[1]), "open"):
		return false
	team.footfall.connect(_landing)
	team.shot.connect(_fired)
	View.new().prepare(world)
	return true


func _wall(index: int) -> void:
	cover = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.22, 0.22, 0.22)
	shape.shape = box
	cover.add_child(shape)
	world.add_child(cover)
	# High and out beyond the first step. A body-only line test would miss this.
	var gear := team.guns[index].gear
	var forward := gear.wearer.visual.global_basis.z.normalized()
	var high := float(team.course.envelope[1]) - 0.2
	var far := team.runs[index].forward[-1] + float(team.course.envelope[3]) - 0.3
	cover.global_position = gear.wearer.body.global_position + Vector3.UP * high + forward * far


func _block() -> bool:
	if not _check(not team.start(&"fly") and not team.order() and not team.start(&"rush", -2), "invalid start"):
		return false
	var floating := CharacterBody3D.new()
	world.add_child(floating)
	floating.position = Vector3.UP * 25
	var empty := Line.Lane.new()
	var unsupported := empty.prepare(floating, Vector3.BACK, 1.0, team.course.envelope) and not empty.level()
	floating.free()
	if not _check(unsupported, "missing floor"):
		return false
	_wall(team.guns.size() - 1)
	await physics_frame
	if not _check(not team.start(&"rush") and team.blocked and team.mode == &"ready", "last lane blocks all"):
		return false
	cover.free()
	await physics_frame
	if not _check(team.start(&"rush") and not team.blocked and not team.start(&"rush"), "resume"):
		return false
	if not _check(_step(team.duration / 3) and not team.order() and shots.is_empty(), "no early shot"):
		return false
	_wall(0)
	await physics_frame
	var pos := team.shooters[0].global_position
	var clock := team.clock
	var tick := team.guns[0].tick
	var rounds := team.guns[0].rounds
	if not _check(_step(4) and team.blocked and team.clock == clock and team.guns[0].tick == tick and
			team.shooters[0].global_position == pos and shots.is_empty() and
			team.guns[0].rounds == rounds, "new obstruction"):
		return false
	cover.free()
	await physics_frame
	team.game.modal = "review"
	if not _check(_step(6) and team.clock == clock, "modal"):
		return false
	team.game.modal = ""
	return _check(_step(2) and not team.blocked and team.clock == clock + 2, "resume from pose")


func _arrive() -> bool:
	var remaining := team.ends - team.elapsed
	if not _check(_step(remaining) and team.mode == &"arrived" and shots.is_empty(), "arrive"):
		return false
	var cues: Array = team.course.rush.footfalls
	for i in team.guns.size():
		var lane := team.lanes[i]
		var goal := lane.start + lane.axis * lane.length
		if not _check(goal.distance_to(team.shooters[i].global_position) < 0.001, "distance"):
			return false
		var j := 0
		for entry in landings:
			if entry[0] != i:
				continue
			if j >= cues.size() or entry[1] != cues[j].foot:
				return false
			var expected := ceili(float(cues[j].tick) / 8.0) + team._delay(i)
			if entry[3] != expected:
				return false
			j += 1
		if not _check(j == cues.size() and team.guns[i].gear.intact(), "steps and grip"):
			return false
	return true


func _burst() -> bool:
	var longest := 0
	var expected := 0
	var damage := 0
	for gun in team.guns:
		longest = maxi(longest, gun.windup)
		expected += gun.burst
		damage += gun.damage * gun.burst
	var hp := team.game.hp
	if not _check(_step(longest) and shots.is_empty(), "full warning"):
		return false
	if not _check(_step(1) and shots.size() == team.guns.size(), "synchronized volley"):
		return false
	if not _check(_step(130) and shots.size() == expected and team.game.hp == max(0, hp - damage), "damage"):
		return false
	print("PRIVATE group ", landings.size(), " contacts ", shots.size(), " shots hp=", team.game.hp)
	return _check(not team.start(&"patrol") and team.reset() and team.mode == &"ready", "one approach")


func _dodge() -> bool:
	shots.clear()
	landings.clear()
	var front := team.guns.size() / 2
	var gun := team.guns[front]
	var side := team.shooters[0].global_position
	var hp := team.game.hp
	if not _check(team.start(&"patrol", front) and _step(team.ends), "solo patrol"):
		return false
	if not _check(landings.size() == team.course.patrol.footfalls.size() and team.shooters[0].global_position == side,
			"other rows stay"):
		return false
	await physics_frame
	if not _step(gun.windup - 12):
		return false
	for i in 12:
		await physics_frame
		if not team.step(1.0):
			return false
	await physics_frame
	if not _check(_step(120) and shots.size() == gun.burst and team.game.hp == hp, "evade"):
		return false
	for shot in shots:
		if shot[0] != front or shot[1]:
			return false
	return _check(team.reset() and team.start(&"rush") and _step(3) and team.reset(), "cut and reset")


func _run() -> void:
	root.add_child(world)
	world.add_child(parent)
	parent.position = View.MARK
	var ok := _inputs(OS.get_cmdline_user_args())
	await physics_frame
	await physics_frame
	if ok:
		ok = await _block()
	if ok:
		ok = _arrive()
	await physics_frame
	if ok:
		ok = _burst()
	await physics_frame
	if ok:
		ok = await _dodge()
	if ok:
		team.guns[0].gear.wearer.body.position.x += 0.5
		ok = _check(not team.start(&"rush") and not team.active, "formation displaced")
		if ok:
			team.stage.show()
			ok = _check(team.reset(), "restore formation")
	if ok:
		team.guns.back().gear.emitter.free()
		ok = _check(not team.start(&"rush") and not team.active and not team.stage.visible and not team.reset(),
				"lost emitter")
	# A real scene quit exits the tree before the notification that releases the drill.
	world.remove_child(parent)
	if ok:
		ok = _check(not team.runs.front().restore(0.0, 2.0), "no global pose after exit")
	team.close()
	ok = ok and valid and _check(parent.get_child_count() == 0 and team.runs.is_empty(), "cleanup")
	parent.free()
	world.free()
	await process_frame
	if ok:
		print("PASS approach | checks=%d contacts=%d shots=%d | cover, stop, move, grip, warn, dodge" % [
			checks, steps, total])
	else:
		push_error("Approach stopped after %d checks" % checks)
	quit(0 if ok else 1)
