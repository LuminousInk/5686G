extends "res://tests/mutant_lab/clash_witness.gd"
## A visible winding cue must track the actual controller even on the tick
## before a shot. A hit, pause or equipment change cannot grant ammunition.

const Item = preload("res://tests/mutant_lab/held.gd")
const Finish = preload("res://tests/mutant_lab/equipment_finish.gd")
const Falls = preload("res://tests/mutant_lab/fall_set.gd")
var pixels := 0
var signals := 0
var interrupted := 0
var coated := 0


func _budget(data: Dictionary) -> bool:
	var trial := data.duplicate()
	trial.rows = []
	for index in 4:
		var row: Dictionary = data.rows[0].duplicate()
		row.index = index
		row.edge = 512
		row.delay = 0.0
		trial.rows.append(row)
	if not _check(Finish.cost(trial) == Finish.PIXELS, "at pixel ceiling"):
		return false
	var extra: Dictionary = trial.rows[-1].duplicate()
	extra.index = 4
	extra.edge = 64
	trial.rows.append(extra)
	if not _check(Finish.cost(trial) == 0, "over pixel ceiling"):
		return false
	trial.rows.pop_back()
	for row in trial.rows:
		row.delay = -1.0
	return _check(Finish.cost(trial) == 0, "no active surface")


func _inputs() -> bool:
	var args := OS.get_cmdline_user_args()
	var plan := Take.read(args[0], args[1])
	var row := Take.read(plan.landing.path, plan.landing.sha256)
	for invalid in [[], null, [{}], "missing"]:
		var wrong := row.duplicate()
		wrong.finishes = invalid
		if not _check(not Falls.valid(wrong), "invalid finish list"):
			return false
	for ref in row.get("finishes", []):
		var item := Take.read(ref.path, ref.sha256)
		var cost := Finish.cost(item)
		if not _check(cost > 0, "response fields") or not _budget(item):
			return false
		pixels += cost
		for pair in [["rows", []], ["loadout", ""], ["tint", [2, 0, 0]], ["diameter", -1],
				["travel", INF], ["other", null], ["rows", [item.rows[0], item.rows[0]]]]:
			var wrong := item.duplicate()
			wrong[pair[0]] = pair[1]
			if not _check(Finish.cost(wrong) == 0, "invalid " + str(pair[0])):
				return false
		for pair in [["index", 0.5], ["edge", 513], ["name", 0], ["mask", {}],
				["delay", 0.9], ["roughness", 0], ["metallic", NAN]]:
			var wrong := item.duplicate(true)
			wrong.rows[0][pair[0]] = pair[1]
			if not _check(Finish.cost(wrong) == 0, "invalid surface " + str(pair[0])):
				return false
		for gear in team.arsenal.items:
			if gear.loadout_pin == item.loadout and not _restore(gear, item):
				return false
	return _check(coated == team.falls.coated.size() and pixels <= Finish.PIXELS, "arrangement budget")


func _restore(gear: Item, data: Dictionary) -> bool:
	var finish := gear.finish
	if not finish or not finish.intact() or finish.pixels != Finish.cost(data):
		return false
	var pieces := finish.parts.duplicate()
	for k in pieces.size():
		var part := finish.parts[k]
		var base := part.mesh.surface_get_material(0) as StandardMaterial3D
		var shown := finish.paints[k].get_shader_parameter("enamel") as Texture2D
		if not base or not shown or base.albedo_texture != shown:
			return _check(false, "original color texture")
	finish.detach()
	for k in 3:
		var wrong := data.duplicate(true)
		match k:
			0:
				wrong.loadout = "0".repeat(64)
			1:
				wrong.rows[-1].name += "_changed"
			2:
				wrong.rows[-1].mask.sha256 = "0".repeat(64)
		if not _check(not finish.attach(gear.item, gear.emitter, gear.loadout_pin, wrong) and
				finish.parts.is_empty() and not is_instance_valid(finish.flare), "rollback"):
			return false
		for part in pieces:
			if part.material_override or part.get_active_material(0) != part.mesh.surface_get_material(0):
				return _check(false, "restored material")
	coated += 1
	return _check(finish.attach(gear.item, gear.emitter, gear.loadout_pin, data) and gear.intact(), "remount")


func _level(i: int, power: float, flash := 0.0) -> bool:
	var gun := team.guns[i]
	var gear := gun.gear
	if not gear.meter or absf(gear.meter.warning - power) > 0.0001:
		return false
	if gear.meter.reading != float(gun.rounds) / gun.capacity:
		return false
	if not gear.finish:
		return true
	var finish := gear.finish
	if not finish.intact() or absf(finish.strength - power) > 0.0001 or absf(finish.pulse - flash) > 0.0001:
		return false
	if finish.halo:
		if finish.flare.visible != (power > 0.0):
			return false
		if team.surface.ready and finish.flare in team.surface.parts[i]:
			return false
		if finish.flare.global_position.distance_to(gear.emitter.global_position) > finish.travel + 0.001:
			return false
	for j in finish.lamps.size():
		var surface := finish.lamps[j]
		var expected := smoothstep(finish.offsets[j], 1.0, power)
		if absf(surface.get_shader_parameter("power") - expected) > 0.0001 or \
				absf(surface.get_shader_parameter("pulse") - flash) > 0.0001:
			return false
	return true


func _hold(i: int) -> bool:
	var gun := team.guns[i]
	var before := gun.tick
	var at := gun.gear.emitter.global_transform
	var shots := shot_count
	team.game.modal = "pause"
	for k in 3:
		await physics_frame
		if not team.step() or gun.tick != before or shot_count != shots or \
				gun.gear.emitter.global_transform != at or not _level(i, 1.0):
			return false
	team.game.modal = ""
	return true


func _prepare(i: int) -> bool:
	if not await _begin(i, &"rush"):
		return false
	var gun := team.guns[i]
	var shots := shot_count
	for k in 620:
		if not await _step():
			return false
		if gun.state == &"windup":
			break
		if not _level(i, 0.0):
			return false
	if not _check(gun.state == &"windup" and gun.elapsed == 0, "begin warning"):
		return false
	for k in gun.windup:
		if k > 0 and not await _step():
			return false
		if gun.rounds != gun.capacity or shot_count != shots or not _level(i, float(k + 1) / gun.windup):
			return _check(false, "warning progress")
		signals += 1
	for j in team.guns.size():
		if i != j and not _level(j, 0.0):
			return _check(false, "other equipment")
	return _check(await _hold(i), "pause before first round")


func _burst(i: int) -> bool:
	var gun := team.guns[i]
	var prior := shot_count
	var health := team.game.hp
	for k in gun.interval * gun.burst + 1:
		if not await _step():
			return false
		var count := mini(1 + k / gun.interval, gun.burst)
		if shot_count != prior + count or gun.rounds != gun.capacity - count or team.game.hp != health - count * gun.damage:
			return _check(false, "discharge accounting")
		var age := k % gun.interval
		var last := k == gun.interval * gun.burst
		var flash := 0.0 if last else 1.0 - smoothstep(0.0, 7.0, age)
		var level := 0.0 if count == gun.burst else 0.82 * age / gun.interval
		if not _level(i, level, flash):
			return _check(false, "between shots")
		if k == 0 and not _check(gun.tick == gun.fired_at, "first shot"):
			return false
	return _check(gun.state == &"recover" and _level(i, 0.0), "end of burst")


func _cancel(i: int, terminal: bool) -> bool:
	var gun := team.guns[i]
	var prior := shot_count
	var before := team.game.hp
	var damage := int(team.shooters[i].get_meta("hp")) if terminal else team.contact_amount
	if not team.receive(i, damage) or not _level(i, 0.0):
		return _check(false, "immediate stop")
	for j in 12:
		if not await _step() or gun.rounds != gun.capacity or shot_count != prior or team.game.hp != before:
			return _check(false, "interrupted discharge")
		if not _level(i, 0.0):
			return _check(false, "cancelled light")
	interrupted += 1
	return _check(team.game.progress.xp == (20 if terminal else 0), "interrupt reward")


func _test() -> bool:
	if not _open() or not _inputs():
		return false
	for i in team.guns.size():
		if not await _prepare(i) or not await _burst(i):
			return false
		for terminal in [false, true]:
			if not await _prepare(i) or not await _cancel(i, terminal):
				return false
		bouts += 3
	return _check(shot_count == landed and not faults and interrupted == team.guns.size() * 2, "final accounting")


func _run() -> void:
	var ok := await _test()
	team.close()
	level.free()
	await process_frame
	var data := "checks=%d bouts=%d ticks=%d warnings=%d cancelled=%d shots=%d finishes=%d pixels=%d" % [
			checks, bouts, steps, signals, interrupted, shot_count, coated, pixels]
	if ok:
		print("PASS equipped charge | ", data)
	else:
		push_error("Signal check interrupted " + data)
	quit(0 if ok else 1)
