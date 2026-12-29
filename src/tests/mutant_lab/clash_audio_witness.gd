extends "res://tests/mutant_lab/encounter_audio_witness.gd"
## Match spatial contacts to their original physics marks. A duplicate ray
## on the same tick is rejected by the existing game session.

const Close = preload("res://tests/mutant_lab/clash_range.tscn")
const Fight = preload("res://tests/mutant_lab/clash_line.gd")
const MARKS := {
	&"sweep_warn": "sweep.draw", &"sweep_hit": "sweep.pass", &"sweep_miss": "sweep.pass",
	&"release": "kit.release", &"equipment_floor": "kit.ground", &"body_floor": "body.ground",
}
var fight: Fight
var marks := {}
var contacts := 0
var strikes := 0
var missed := 0
var matched := 0


func _mark(i: int, tag: StringName, at: Vector3) -> void:
	if tag in MARKS:
		if index != i or marks.has(MARKS[tag]):
			errors += 1
		marks[MARKS[tag]] = at
		if tag == &"sweep_hit":
			strikes += 1
		if tag == &"sweep_miss":
			missed += 1


func _surface(i: int, at: Vector3, _normal: Vector3, _category: StringName, metal: bool) -> void:
	if i != index or marks.has("kit.contact"):
		errors += 1
	marks["kit.contact"] = at
	marks["material"] = "plate" if metal else "knock"
	contacts += 1


func _listen(tick: int, i: int, slot: String, id: String, at: Vector3, pitch: float) -> void:
	_voice(tick, i, slot, id, at, pitch)
	if slot == "kit.contact" or slot in MARKS.values():
		if marks.get(slot) != at:
			errors += 1
		marks.erase(slot)
		if slot == "kit.contact":
			if marks.get("material") != id:
				errors += 1
			marks.erase("material")
		matched += 1


func _trace() -> bool:
	var eye := team.player.camera.global_position
	var target := team.shooters[index].global_position + Vector3.UP * 1.5
	return team.point(eye, eye + eye.direction_to(target) * 50.0, false)


func _stop_early() -> bool:
	if not await _until(&"sweep") or not await _drive(4) or not await _pause():
		return false
	for k in 16:
		if not _check(_trace() and not _trace(), "only one accepted counter"):
			return false
		if not await _drive(team.contact_delay):
			return false
		if team.receivers[index].stopped:
			break
	if not _check(not released and contacts > 0 and contacts == _count("kit.contact")
			and _count("combat.hit_confirm") in range(1, contacts + 1), "contact limit"):
		return false
	if not await _drive(204):
		return false
	return _check(marks.is_empty() and _count("sweep.draw") == 1 and _count("sweep.pass") == 0
			and _count("kit.release") == 1 and _count("kit.ground") == 1 and _count("body.ground") == 1
			and not heard and team.game.progress.xp == 20 and fight.phase == &"down", "separate contacts")


func _swing(evade: bool) -> bool:
	stage.act("reset")
	await physics_frame
	await physics_frame
	logbook.clear()
	gun = team.guns[index]
	var before := heard
	var health := team.game.hp
	stage.act("rush")
	for k in 600:
		stage.contacts.clear()
		if evade and gun.state == &"sweep" and gun.elapsed >= gun.melee.warning - 6:
			stage.contacts[0] = 1.0
		if evade and gun.state == &"windup" and gun.elapsed >= gun.windup - 13:
			stage.contacts[0] = -1.0
		if not await _drive(1):
			return false
		if heard - before == gun.burst:
			break
	var hits := 0 if evade else gun.burst + 1
	return _check(heard - before == gun.burst and marks.is_empty() and _count("sweep.draw") == 1
			and _count("sweep.pass") == 1 and _count("round.received") == hits
			and team.game.hp == health - hits * gun.damage, "swing and incoming fire")


func _exercise() -> bool:
	stage = Close.instantiate()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process_unhandled_input(false)
	team = stage.live
	fight = team as Fight
	mix = stage.sound
	if not _check(stage.available and mix and team.active and fight, "solo session with sound"):
		return false
	index = fight.opponent
	gun = team.guns[index]
	mix.performed.connect(_listen)
	team.cue.connect(_mark)
	team.contacted.connect(_surface)
	team.shot.connect(_shot)
	await physics_frame
	await physics_frame
	stage.act("rush")
	return await _stop_early() and await _swing(false) and await _swing(true)


func _run() -> void:
	var ok := await _exercise()
	var refs := Controls.watch(mix.bank if mix else {})
	stage.free()
	ok = _check(await Controls.drained(self, refs), "released bank") and ok
	ok = _check(not errors and released == heard and missed == 1 and strikes == 1, "all marks") and ok
	var stats := "checks=%d steps=%d counters=%d positional=%d shots=%d faults=%d" % [
			checks, steps, contacts, matched, heard, errors]
	if ok:
		print("PASS solo sound | ", stats)
	else:
		push_error("Use the guarded close encounter with MUTANT_LAB_SOUND=procedural. " + stats)
	quit(0 if ok else 1)
