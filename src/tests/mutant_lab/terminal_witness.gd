extends SceneTree
## Drive the same live targets, damage callback, depot colliders and floor
## checks as the opt-in scene. Never instantiate a saved world or player gun.

const Line = preload("res://tests/mutant_lab/formation_line.gd")
const RangeScene = preload("res://tests/mutant_lab/terminal_range.gd")
const View = preload("res://tests/mutant_lab/lineup_view.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const CONTACTS := [&"release", &"equipment_floor", &"body_floor"]
var world := Node3D.new()
var anchor := Node3D.new()
var view := View.new()
var team := Line.new()
var checks := 0
var events := 0
var cue_count := 0
var fired := 0
var health := 0
var valid := true
var seen: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> bool:
	if not ok:
		push_error("Terminal drill failed at " + note)
		return false
	checks += 1
	return true


func _cue(i: int, event: StringName, at: Vector3) -> void:
	if event not in CONTACTS:
		return
	var entry := team.entries[i]
	var track := entry.track
	var stamps := [track.release, track.impact, track.landing]
	var tick: int = stamps[CONTACTS.find(event)]
	valid = valid and not seen[i].has(event) and entry.tick >= tick and entry.tick - tick < track.STRIDE
	valid = valid and at.is_finite() and track.parts.separated and team.receivers[i].stopped
	var floor_y := track.gear.wearer.body.global_position.y
	if event == &"release":
		valid = valid and at.y > floor_y + 0.2
	else:
		valid = valid and absf(at.y - floor_y) < 0.001
	if event == &"equipment_floor" and track.ground.is_finite():
		var expected := track.gear.wearer.visual.global_transform * track.ground
		valid = valid and at.distance_to(expected) < 0.0031
	seen[i][event] = at
	cue_count += 1


func _changed(i: int, hp: int, terminal: bool, when: int) -> void:
	events += 1
	if terminal:
		var body := team.shooters[i]
		valid = valid and hp == 0 and when <= team.clock and not team.game.targets.has(body)
		valid = valid and body.collision_layer == 0 and team.guns[i].state == &"defeat"


func _open() -> bool:
	root.add_child(world)
	world.add_child(anchor)
	anchor.position = RangeScene.ORIGIN
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not team.open(anchor, args[0], args[1]) or not team.surface.ready:
		return false
	view.prepare(world)
	health = team.game.opponent.max_hp
	team.shot.connect(func(_i, _a, _b, _k, _hit): fired += 1)
	team.health_changed.connect(_changed)
	team.cue.connect(_cue)
	for i in team.guns.size():
		seen.append({})
	return team.guns.size() >= 2


func _ticks(count: int, axis := 0.0) -> bool:
	for k in count:
		if not team.step(axis) or not valid:
			return false
	return true


func _fresh() -> bool:
	if not team.reset():
		return false
	await physics_frame
	await physics_frame
	for i in seen.size():
		seen[i].clear()
		var track := team.falls.tracks[i]
		if not _check(not team.entries[i] and track.parts.original.visible and not track.parts.separated and
				track.gear.wearer.heat.holder.visible and team.shooters[i].get_meta("hp") == health and
				team.guns[i].rounds == team.guns[i].capacity, "restore equipment"):
			return false
	return _check(team.game.progress.xp == 0 and team.next_contact == 0 and
			team.game.targets.size() == seen.size(), "restore roster")


func _settled(i: int) -> bool:
	var entry := team.entries[i]
	if not entry or not entry.settled or entry.waiting or not seen[i].has_all(CONTACTS):
		return false
	var track := entry.track
	var gun := team.guns[i]
	return track.parts.separated and track.parts.intact(track.gear) and not track.gear.wearer.heat.holder.visible and \
		gun.state == &"defeat" and team.pending[i] == -1 and not team.can_order(i) and \
		(not track.gear.rotor or track.gear.rotor.drive == 0.0)


func _tap(i: int) -> bool:
	var before := fired
	var gun := team.guns[i]
	if not _check(team.start(&"rush", i) and _ticks(team.ends), "approach"):
		return false
	await physics_frame
	if not _check(_ticks(gun.windup + 2) and fired == before + 1, "visible shot"):
		return false
	var start := team.player.camera.global_position
	var end := start.lerp(team.shooters[i].global_position + Vector3.UP * 1.6, 1.35)
	var required := ceili(float(health) / team.contact_amount)
	var prior := events
	for k in required:
		if not _check(team.point(start, end, false) and not team.point(start, end, true), "tap cadence"):
			return false
		if not _check(_ticks(team.contact_delay) and events == prior + k + 1, "one hurt per contact"):
			return false
	var entry := team.entries[i]
	if not _check(entry and not team.order(i) and team.game.progress.xp == 20, "terminal contact"):
		return false
	var time := entry.since
	team.game.modal = "pause"
	if not _check(_ticks(7) and entry.since == time, "pause"):
		return false
	team.game.modal = ""
	if not _check(_ticks(164) and _settled(i), "settled"):
		return false
	var last := gun.gear.carrier.transform
	var pose := Bridge.capture(gun.gear.stance.rig)
	team.game.hurt(team.shooters[i], health)
	return _check(_ticks(30) and last.is_equal_approx(gun.gear.carrier.transform) and
		Bridge.matches(gun.gear.stance.rig, pose) and team.game.progress.xp == 20 and
		fired == before + 1 and gun.rounds == gun.capacity - 1, "terminal hold")


func _wall(i: int) -> bool:
	var body := team.shooters[i]
	var area := team._reserve(i)
	var obstacle := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, 0.7, 1.3)
	collision.shape = box
	obstacle.add_child(collision)
	world.add_child(obstacle)
	obstacle.global_position = body.global_position - area.axis * 3.0 + Vector3.UP * 0.35
	await physics_frame
	await physics_frame
	if not _check(not area.clear_path() and not team.start(&"rush") and team.blocked, "rear obstacle"):
		return false
	team.game.hurt(body, health)
	if not _check(_ticks(8) and team.entries[i].waiting and team.entries[i].since == 0 and
			seen[i].is_empty() and not body.collision_layer, "immediate cancellation"):
		return false
	# Lower than the overhead box. The feet still need a level floor.
	obstacle.position.y -= 0.69
	await physics_frame
	await physics_frame
	if not _check(area.clear_path() and not area.supported() and _ticks(2) and
			team.entries[i].waiting, "uneven landing"):
		return false
	obstacle.free()
	await physics_frame
	await physics_frame
	if not _check(_ticks(150) and _settled(i), "landing resumes"):
		return false
	var before := fired
	if not _check(team.start(&"patrol") and _ticks(team.ends), "survivors advance"):
		return false
	await physics_frame
	if not _check(_ticks(160) and fired > before and team.guns[i].rounds == team.guns[i].capacity,
			"survivor burst"):
		return false
	return true


func _midstep() -> bool:
	if not team.start(&"rush") or not _ticks(44):
		return false
	for i in seen.size():
		if not team.receive(i, health):
			return false
	var prior := fired
	if not _check(_ticks(team.ends + 166) and team.game.targets.is_empty() and fired == prior, "no late fire"):
		return false
	for i in seen.size():
		if not _check(_settled(i), "all settled after stride"):
			return false
	return _check(team.game.progress.xp == 20 * seen.size(), "one session reward per target")


func _turn(axis: float) -> bool:
	if not team.start(&"rush") or not _ticks(team.ends, axis):
		return false
	await physics_frame
	await physics_frame
	if not _check(_ticks(32, axis) and team.mode == &"arrived" and absf(team.player.position.x) > 4.0,
			"track sidestep"):
		return false
	for i in seen.size():
		var area := team._reserve(i)
		if not _check(area and area.clear_path() and area.supported() and team._separate(i, area),
				"turned landing area"):
			return false
		if i % 2 == 0 and not team.receive(i, health):
			return false
	if not _ticks(174, -axis):
		return false
	await physics_frame
	for i in seen.size():
		if not _check(team._separate(i, team._reserve(i)), "respect removed neighbor"):
			return false
		if i % 2 == 1 and not team.receive(i, health):
			return false
	if not _ticks(175):
		return false
	for i in seen.size():
		if not _check(_settled(i), "settled at extremes"):
			return false
	return true


func _run() -> void:
	var ok := _check(_open(), "mount")
	await physics_frame
	await physics_frame
	if ok:
		team.game.invincible = true
		ok = await _tap(team.guns.size() >> 1)
	if ok and await _fresh():
		ok = await _wall(0)
	else:
		ok = false
	if ok and await _fresh():
		ok = _midstep()
	else:
		ok = false
	for side in [-1.0, 1.0]:
		if not ok or not await _fresh() or not await _turn(side):
			ok = false
			break
	if ok and await _fresh():
		ok = _check(team.receive(0, health) and _ticks(39) and team.reset() and not team.entries[0]
			and team.falls.tracks[0].parts.original.visible, "reset during release")
		var parts := team.falls.tracks[0].parts
		if parts.whole:
			parts.original.free()
		else:
			parts.pieces[0].free()
		ok = ok and _check(not team.step() and not team.active and not team.reset(), "lost release mesh")
	else:
		ok = false
	team.close()
	world.free()
	await process_frame
	if ok and valid and team.entries.is_empty() and team.falls.tracks.is_empty():
		print("PASS terminal drill | checks=%d events=%d cues=%d shots=%d" % [checks, events, cue_count, fired])
		quit(0)
	else:
		push_error("Terminal drill stopped after %d checks and %d cues" % [checks, cue_count])
		quit(1)
