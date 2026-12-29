extends SceneTree
## Standalone proof on the actual terminal scene. Observe the weapon and the
## resulting voices separately. No clock, ammo, invincibility or damage edits.

const Stage = preload("res://tests/mutant_lab/terminal_range.gd")
const Scene = preload("res://tests/mutant_lab/terminal_range.tscn")
const Team = preload("res://tests/mutant_lab/terminal_line.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const Sound = preload("res://tests/mutant_lab/encounter_audio.gd")
const Controls = preload("res://tests/mutant_lab/range_mixer_controls.gd")
const SHOT := "combat.gunshot"
const WARNING := "combat.turret_spinup"
const RELOAD := "combat.reload"
var stage: Stage
var team: Team
var mix: Sound
var index := -1
var gun: Fire
var checks := 0
var steps := 0
var individual := 0
var released := 0
var heard := 0
var errors := 0
var arrivals := {}
var logbook: Array = []
var cuts: Array = []


func _initialize() -> void:
	root.disable_3d = true
	call_deferred("_run")


func _check(valid: bool, note: String) -> bool:
	if valid:
		checks += 1
	else:
		printerr("FAIL encounter audio | ", note, " row=", index, " step=", steps)
	return valid


func _voice(tick: int, i: int, slot: String, id: String, at: Vector3, pitch: float) -> void:
	logbook.append([tick, i, slot])
	if tick != team.clock or not at.is_finite() or not is_finite(pitch) or pitch <= 0.0:
		errors += 1
	if slot == SHOT:
		heard += 1
		if not arrivals.has(i) or arrivals[i] != at or id != "shot/" + team.arsenal.patterns[i]:
			errors += 1
		arrivals.erase(i)


func _shot(i: int, at: Vector3, _end: Vector3, _kind: String, _hit: bool) -> void:
	var gear := team.guns[i].gear
	if i in arrivals or (index >= 0 and i != index) or at.distance_to(gear.emitter.global_position) > 0.0001:
		errors += 1
	released += 1
	arrivals[i] = at


func _drive(count: int) -> bool:
	for k in count:
		await physics_frame
		var before := team.clock
		stage._physics_process(1.0 / Fire.HZ)
		steps += 1
		if not stage.available or team.blocked or not team.active or team.clock != before + 1:
			return _check(false, "live clock")
		if errors or (index >= 0 and not arrivals.is_empty()):
			return _check(false, "every solo report follows a real shot")
		arrivals.clear()
	return true


func _until(state: StringName) -> bool:
	for k in 480:
		if gun.state == state:
			return true
		if not await _drive(1):
			return false
	return _check(false, "state " + String(state))


func _fresh(i: int) -> bool:
	stage.act("reset")
	await physics_frame
	await physics_frame
	if not _check(stage.available and team.active and not mix.paused and mix.queued.is_empty() and
			not mix.voices.any(func(v): return v.current or v.source.playing), "stop voices on reset"):
		return false
	index = i
	stage.selected = i
	stage._frame()
	stage._refresh()
	gun = team.guns[maxi(0, i)]
	logbook.clear()
	cuts.clear()
	stage.act("rush")
	return team._moving() and await _until(&"windup")


func _count(slot: String) -> int:
	return logbook.filter(func(row): return row[2] == slot).size()


func _playing(state: StringName) -> bool:
	return mix.voices.any(func(lane): return lane.current and lane.current.state == state)


func _pause() -> bool:
	stage.act("pause")
	var stamp := team.clock
	var size := logbook.size()
	for k in 4:
		await physics_frame
		stage._physics_process(1.0 / Fire.HZ)
		if not _check(stage.paused and mix.paused and team.clock == stamp and size == logbook.size()
				and not mix.voices.any(func(v): return v.current and not v.source.stream_paused), "hold voice"):
			return false
	stage.act("pause")
	return not mix.paused and await _drive(1)


func _interrupt() -> bool:
	if not await _fresh(0) or not await _drive(9) or not await _pause():
		return false
	if not _playing(&"windup") or not team.receive(index, 1, true) or not await _drive(1):
		return false
	if not _check(not _playing(&"windup") and cuts.has([team.clock, index, WARNING]), "charge cancelled"):
		return false
	return await _drive(86) and _check(gun.rounds == gun.capacity and gun.state == &"idle" and
			released == 0 and heard == 0, "no phantom shot")


func _refill(cancel: bool) -> bool:
	if not await _until(&"idle") or not team.can_order(index) or not team.order(index):
		return false
	if not await _until(&"reload") or not await _drive(20):
		return false
	if not _check(_playing(&"reload") and _count(RELOAD) == 1, "reload started") or not await _pause():
		return false
	if cancel:
		if not team.receive(index, 1) or not await _drive(1):
			return false
		if not _check(gun.rounds == 0 and not _playing(&"reload") and
				cuts.has([team.clock, index, RELOAD]), "reload interrupted"):
			return false
		if not await _until(&"reload") or not await _drive(1) or _count(RELOAD) != 2:
			return false
	return await _until(&"idle") and _check(not _playing(&"reload") and _count(SHOT) == gun.capacity and
			gun.rounds == gun.capacity and gun.cycles == 1 and _count(WARNING) == 2, "one refill")


func _solo(i: int) -> bool:
	if not await _fresh(i) or not await _drive(5):
		return false
	if not _check(_playing(&"windup") and _count(WARNING) == 1 and _count("footstep.caliche") > 0,
			"boot and charge"):
		return false
	if not await _until(&"burst") or _playing(&"windup") or not await _until(&"recover"):
		return false
	if not _check(_count(SHOT) == gun.burst and not mix.skipped, "full burst"):
		return false
	return i > 1 or await _refill(i == 0)


func _group() -> bool:
	individual = heard
	if not await _fresh(-1) or not await _drive(90):
		return false
	var rounds := 0
	for weapon in team.guns:
		rounds += weapon.burst
	var per_tick := {}
	for row in logbook:
		if row[2] == SHOT:
			per_tick[row[0]] = per_tick.get(row[0], 0) + 1
	if not _check(released - individual == rounds and not per_tick.is_empty() and
			per_tick.values().max() == mix.rules[SHOT][2] and heard < released, "simultaneous voice limit"):
		return false
	if not await _fresh(0) or not await _drive(6):
		return false
	stage.act("pause")
	return _check(mix.paused and _playing(&"windup") and not errors, "exit during charge")


func _exercise() -> bool:
	stage = Scene.instantiate()
	root.add_child(stage)
	stage.set_physics_process(false)
	stage.set_process_unhandled_input(false)
	team = stage.live
	mix = stage.sound
	if not _check(stage.available and mix and team.active and team.guns.size() == 6, "armed group with sound"):
		return false
	mix.performed.connect(_voice)
	mix.cut.connect(func(t, actor, slot): cuts.append([t, actor, slot]))
	team.shot.connect(_shot)
	if not await _interrupt():
		return false
	for i in team.guns.size():
		if not await _solo(i):
			return false
	return await _group()


func _run() -> void:
	var ok := await _exercise()
	var refs := Controls.watch(mix.bank if mix else {})
	stage.free()
	ok = _check(await Controls.drained(self, refs), "released bank") and ok
	var stats := "checks=%d steps=%d solo=%d group_shots=%d group_reports=%d faults=%d" % [
			checks, steps, individual, released - individual, heard - individual, errors]
	if ok:
		print("PASS encounter sound | ", stats)
	else:
		push_error("Use MUTANT_LAB_SOUND=procedural with the six-row guarded encounter. " + stats)
	quit(0 if ok else 1)
