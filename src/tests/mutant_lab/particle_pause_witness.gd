extends "res://tests/mutant_lab/formation_profile.gd"
## Stop during real gunfire. Hold beyond the smoke lifetime, then resume
## and reset during the next volley. No readback or extra effects assets.

var checks := 0
var plume: CPUParticles3D
var emitters: Array[CPUParticles3D] = []
var speeds := PackedFloat32Array()
var peak := 0


func _check(ok: bool, note: String) -> bool:
	if ok:
		checks += 1
	else:
		printerr("FAIL particles | ", note)
	return ok


func _sample() -> Array:
	var pool := team.pool
	var state := [team.clock, team.game.hp, line.panel.shots, pool.flash_left, pool.flare.visible,
			pool.flash.light_energy, pool.left.duplicate()]
	for shot in pool.rounds:
		if shot.live:
			state.append([shot.from, shot.gone, shot.node.visible])
	for p in emitters:
		state.append([p.visible, p.emitting, p.global_transform])
	return state


func _rates(frozen: bool) -> bool:
	for i in emitters.size():
		if emitters[i].speed_scale != (0.0 if frozen else speeds[i]):
			return false
	return true


func _hold() -> bool:
	var pool := team.pool
	for child in pool.get_children():
		if child is CPUParticles3D:
			emitters.append(child)
			if child.emitting:
				peak += 1
	if not _check(pool.impact.visible and pool.impact.emitting and peak >= 2 and pool.flash_left > 0.0,
			"real contact and smoke"):
		return false
	plume = pool.smokes[0]
	plume.speed_scale = 0.75
	for p in emitters:
		speeds.append(p.speed_scale)
	var start := _sample()
	line.act("pause")
	pool.hold_particles(true)
	if not _check(line.paused and _rates(true) and pool.saved_speeds.size() == emitters.size(), "pause twice"):
		return false
	for i in 90:
		await process_frame
		line._physics_process(STEP)
		if not _rates(true) or _sample() != start:
			return _check(false, "state advanced while paused at frame %d" % i)
	line.act("pause")
	if not _check(not line.paused and _rates(false) and pool.saved_speeds.is_empty(), "restore individual rates"):
		return false
	for i in 8:
		await physics_frame
		line._physics_process(STEP)
	return _check(team.clock == start[0] + 8 and line.panel.shots > start[2] and pool.flare.visible, "next rounds")


func _reset() -> bool:
	var pool := team.pool
	line.act("pause")
	line.act("reset")
	await physics_frame
	if not _check(line.available and not line.paused and team.clock == 0 and line.panel.shots == 0 and
			not pool.flare.visible and pool.flash_left == 0.0 and _rates(false) and pool.saved_speeds.is_empty(),
			"reset from pause"):
		return false
	for p in emitters:
		if not _check(not p.visible and not p.emitting, "no old particles on reset"):
			return false
	# Existing particle objects must wake again. A new burst uses the
	# restored settings, even if the previous one was still in flight.
	line.act("rush")
	for i in 600:
		await physics_frame
		line._physics_process(STEP)
		if line.panel.shots > 0:
			break
	return _check(line.panel.shots == team.guns.size() and pool.impact.visible and pool.impact.emitting and
			plume.visible and plume.emitting and _rates(false), "reuse on following order")


func _exercise() -> bool:
	if not await super._exercise():
		return false
	team.shot.disconnect(_shot)
	return await _hold() and await _reset()


func _run() -> void:
	root.disable_3d = true
	var ok := await _exercise()
	if line:
		line.free()
	await process_frame
	if ok:
		print("PASS particle pause | checks=", checks, " emitters=", emitters.size(), " live=", peak, " held=90")
	else:
		push_error("Use a guarded six-shooter encounter at fixed 60 Hz.")
	quit(0 if ok else 1)
