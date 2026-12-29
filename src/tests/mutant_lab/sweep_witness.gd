extends SceneTree
## Replay the same equipped motion through all native subframes. No damage.
## Use the actual player capsule and world rays on the physics thread.

const Line = preload("res://tests/mutant_lab/volley.gd")
const SetOfSweeps = preload("res://tests/mutant_lab/sweep_set.gd")
const Track = preload("res://tests/mutant_lab/sweep_track.gd")
const Contact = preload("res://tests/mutant_lab/sweep_contact.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var team := Line.new()
var sweeps := SetOfSweeps.new()
var level := Node3D.new()
var plan := {}
var cases := 0
var samples := 0
var hits := 0
var closest := INF
var farthest := 0.0
var drift := 0.0
var travel := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> bool:
	if not ok:
		push_error("Sweep witness failed at " + name)
		return false
	cases += 1
	return true


func _open() -> bool:
	root.add_child(level)
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		return false
	plan = Take.read(args[0], args[1])
	if not _check(SetOfSweeps.valid(plan), "index"):
		return false
	if not _check(team.open(level, plan.arsenal.path, plan.arsenal.sha256), "lineup"):
		return false
	if not _check(not sweeps.mount(team.arsenal, plan.stance, plan), "arsenal pin"):
		return false
	return _check(sweeps.mount(team.arsenal, plan.arsenal.sha256, plan), "mount")


func _inputs() -> bool:
	for pair in [["rows", []], ["rows", [{}, {}]], ["rows", [plan.rows[0], plan.rows[0]]],
			["stance", 2], ["take", {}], ["report", null], ["extra", 2], ["format", 1]]:
		var wrong := plan.duplicate(false)
		wrong[pair[0]] = pair[1]
		if not _check(not SetOfSweeps.valid(wrong), str(pair[0])):
			return false
	var row: Dictionary = plan.rows[0]
	var gear := team.arsenal.items[0]
	var track := sweeps.tracks[0]
	var ticks := track.duration
	var hold := Bridge.capture(track.motion.rig)
	var marker := track.point()
	for pair in [["tick", 0], ["tick", ticks], ["station", [-1, 1]], ["station", [1, 4]],
			["gap_mm", INF], ["edge", [0, 0]], ["edge", ["a", 1]], ["edge", [0, -1]],
			["position", []], ["carrier", [NAN, 0, 0]], ["weight", 1.001], ["surface", 3]]:
		var wrong := row.duplicate(false)
		wrong[pair[0]] = pair[1]
		if not _check(not Track.valid(wrong, gear.loadout_pin, ticks), "format " + str(pair[0])):
			return false
	for pair in [["position", [0, 0, 0]], ["carrier", [0, 0, 0]], ["station", [1, 1]],
			["surface", plan.stance], ["loadout", plan.rows[1].loadout], ["edge", [202000, 202001]]]:
		var wrong := row.duplicate(false)
		wrong[pair[0]] = pair[1]
		if not _check(not Track.new().attach(gear, wrong, plan.take, ticks), "binding " + str(pair[0])):
			return false
		if not _check(Bridge.matches(gear.stance.rig, hold) and marker.distance_to(track.point()) < 0.00001,
				"restore after rejected " + str(pair[0])):
			return false
	return _check(not track.sample(-1, 0, 1) and not track.sample(ticks + 1, 0, 1), "duration")


func _obstruction(i: int, track: Track) -> bool:
	var actor := team.shooters[i]
	var hero := team.player
	var place := track.target()
	hero.global_position = place + track.gear.wearer.visual.global_basis.x.normalized() * 0.15
	await physics_frame
	await physics_frame
	if not _check(Contact.probe(team.game, actor, track).is_empty(), "sidestep"):
		return false
	hero.global_position = place
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.8, 0.6)
	collider.shape = box
	wall.add_child(collider)
	level.add_child(wall)
	wall.global_position = place.lerp(actor.global_position, 0.5) + Vector3.UP * 0.9
	await physics_frame
	await physics_frame
	if not _check(Contact.probe(team.game, actor, track).is_empty(), "cover"):
		return false
	wall.free()
	await physics_frame
	await physics_frame
	team.game.modal = "pause"
	if not _check(Contact.probe(team.game, actor, track).is_empty(), "pause"):
		return false
	team.game.modal = ""
	return _check(not Contact.probe(team.game, actor, track).is_empty(), "clear again")


func _motion(i: int) -> bool:
	var track := sweeps.tracks[i]
	var gear := track.gear
	var hero := team.player
	hero.global_position = track.target()
	await physics_frame
	await physics_frame
	var actor := team.shooters[i]
	var distance := hero.global_position.distance_to(actor.global_position)
	var hold := Bridge.capture(track.motion.rig)
	var before := track.point()
	var min_gap := INF
	var best := -1
	for t in track.duration + 1:
		if not track.sample(t, float(t) / Track.RATE, distance):
			return _check(false, "sample %d on %d" % [t, i])
		var point := track.point()
		if before.distance_to(point) > 0.05:
			return _check(false, "discontinuity on row %d at tick %d" % [i, t])
		travel = maxf(travel, before.distance_to(point))
		drift = maxf(drift, gear.drift)
		before = point
		var delta := point - hero.global_position
		var gap := Vector2(delta.x, delta.z).length() - Track.RADIUS
		if gap < min_gap:
			min_gap = gap
			best = t
		if t == track.impact:
			var hit := Contact.probe(team.game, actor, track)
			if not _check(hit.get("collider") == hero, "contact %d" % i):
				return false
			var error := point.distance_to(hit.position)
			closest = minf(closest, error)
			farthest = maxf(farthest, error)
			hits += 1
			if not await _obstruction(i, track):
				return false
		samples += 1
	if not _check(min_gap >= 0 and min_gap < Contact.TOLERANCE and
			absi(best - int(plan.rows[i].peak_sample)) <= Track.STEP, "closest pass"):
		return false
	if not _check(Bridge.matches(track.motion.rig, hold) and track.restore(0, distance), "recover"):
		return false
	if gear.rotor:
		gear.rotor.step(true)
		if not _check(not track.can_begin() and not track.sample(0, 0, 0), "rotor moving"):
			return false
		gear.rotor.reset()
	return _check(track.can_begin() and Contact.probe(team.game, actor, track).is_empty(), "held")


func _run() -> void:
	var ok := _open()
	if ok:
		ok = _inputs()
	if ok:
		for i in team.guns.size():
			if not await _motion(i):
				ok = false
				break
	if ok:
		ok = _check(closest >= 0 and farthest < Contact.TOLERANCE and hits == team.guns.size()
				and drift < 0.001 and travel < 0.05 and team.game.hp == team.game.progress.max_hp(),
				"dry contacts and bounds")
	if ok:
		sweeps.tracks[0].motion.player.free()
		ok = _check(not sweeps.tracks[0].sample(0, 0, 1), "removed track")
	sweeps.close()
	team.close()
	level.free()
	await process_frame
	var data := "checks=%d poses=%d contacts=%d gap_mm=%.4f..%.4f step_mm=%.4f drift_mm=%.6f" % [
		cases, samples, hits, closest * 1000, farthest * 1000, travel * 1000, drift * 1000]
	if ok:
		print("PASS equipped sweep | ", data)
	else:
		push_error("Interrupted " + data)
	quit(0 if ok else 1)
