extends SceneTree
## Replay every imported equipment release and every native body subframe.
## This witness poses disposable actors and never touches a saved game.

const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const SetOfFalls = preload("res://tests/mutant_lab/fall_set.gd")
const Fall = preload("res://tests/mutant_lab/fall_player.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const CornerCheck = preload("res://tests/mutant_lab/release_check.gd")
const Parts = preload("res://tests/mutant_lab/release_parts.gd")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
var stage := Node3D.new()
var squad := Arsenal.new()
var falls := SetOfFalls.new()
var checks := 0
var poses := 0
var peak := 0.0
var corners := 0
var whole := 0
var folder := ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, activity: String) -> bool:
	if ok:
		checks += 1
	else:
		push_error("Fall rehearsal failed " + activity)
	return ok


func _fit(plan: Dictionary) -> bool:
	var row: Dictionary = plan.rows[0]
	var data := Take.read(row.path, row.sha256)
	var report := Take.read(data.report.path, data.report.sha256)
	var held := squad.items[0]
	var count := falls.tracks[0].duration + 1
	if not _check(Fall.Proof.accepts(held, report, count, plan.bounds), "measured landing"):
		return false
	for key in ["source", "calibration", "detail_sha256"]:
		var copy := report.duplicate(false)
		copy[key] = "0".repeat(64)
		if not _check(not Fall.Proof.accepts(held, copy, count, plan.bounds), "stale " + key):
			return false
	for test in [
		["display", "plan", false], ["contact", "new_deforming_pair_ticks", 1],
		["support", "heel_drift_mm", 1.0], ["support", "last_gaps_mm", [0, 0, 1.0]],
		["contact", "cross_region_ticks", 1], ["wardrobe", "body", {"samples": 1}],
		["contact", "ticks", count - 1], ["display", "bakes", 0],
		["display", "bake_vs_native_weights_mm", 0.5], ["bounds", "outfit", []],
	]:
		var copy := report.duplicate(true)
		copy.result[test[0]][test[1]] = test[2]
		if not _check(not Fall.Proof.accepts(held, copy, count, plan.bounds), "damaged " + str(test[1])):
			return false
	var duplicate := report.duplicate(true)
	duplicate.result.bake_ticks[1] = 0
	return _check(not Fall.Proof.accepts(held, duplicate, count, plan.bounds), "repeated bake")


func _inputs(plan: Dictionary) -> bool:
	var row: Dictionary = plan.rows[0]
	var data := Take.read(row.path, row.sha256)
	var gear := squad.items[0]
	if not _check(Fall.valid(data, gear.loadout_pin), "parse flight"):
		return false
	for pair in [["loadout", 3], ["step", 7], ["back", 0], ["impact", 0], ["rate", 1],
			["groups", null], ["format", 1], ["report", 4], ["indices", "bad"], ["extra", []],
			["contact", null], ["contact", [0.0, 1.0]], ["contact", [0.0, NAN, 0.0]],
			["flight", [[0.0], [0.0]]], ["take", {"path": "", "sha256": []}]]:
		var broken := data.duplicate(false)
		broken[pair[0]] = pair[1]
		if not _check(not Fall.valid(broken, gear.loadout_pin), str(pair[0])):
			return false
	for wrong in [[0, 0, 0, 0, 0, 0, 0], [1, NAN, 0, 0, 0, 0, 1], [0, 7, 0, 0, 0, 0, 1]]:
		var broken := data.duplicate(true)
		broken.flight[2] = wrong
		if not _check(not Fall.valid(broken, gear.loadout_pin), "discontinuity"):
			return false
	var other := squad.items[1]
	var legacy := data.duplicate(false)
	legacy.erase("contact")
	var intact_drop: bool = data.format == Parts.WHOLE
	if not _check(Fall.valid(legacy, gear.loadout_pin) != intact_drop, "floor cue contract"):
		return false
	var report := Take.read(data.report.path, data.report.sha256)
	if not _check(Fall.binding(gear, data, report) and not Fall.binding(other, data, report), "wardrobe identity"):
		return false
	var wrong_take := data.duplicate(true)
	wrong_take.take.sha256 = data.loadout
	if not _check(not Fall.binding(gear, wrong_take, report), "take swapped"):
		return false
	var mesh := falls.tracks[0].parts.original.mesh as ArrayMesh
	var wrong_pin := "0".repeat(64)
	if intact_drop:
		if not _check(not Parts.matches(mesh, wrong_pin), "changed whole mesh"):
			return false
		for field in ["release_tick", "release_sha256"]:
			var stale := report.duplicate(false)
			stale.erase(field)
			if not _check(not Fall.binding(gear, data, stale), "missing control evidence"):
				return false
		var changed := data.duplicate(false)
		changed.controls = wrong_pin
		if not _check(not Fall.binding(gear, changed, report), "changed controls"):
			return false
		changed = data.duplicate(true)
		changed.flight[-1][0] += 0.001
		return _check(not Fall.valid(changed, gear.loadout_pin), "unsettled whole assembly")
	if not _check(Parts.divide(mesh, data.groups, wrong_pin).is_empty(), "index digest"):
		return false
	var groups: Array = data.groups.duplicate()
	groups[0] = 3
	if not _check(Parts.divide(mesh, groups, data.indices).is_empty(), "invalid group"):
		return false
	groups.fill(0)
	if not _check(Parts.divide(mesh, groups, data.indices).is_empty(), "empty groups"):
		return false
	return true


func _capture(track: Fall, out: FileAccess) -> bool:
	var gear := track.gear
	if not Streams.pose(out, gear.wearer.visual, track.motion.rig, track.motion.skin):
		return false
	var matrix := PackedVector3Array()
	for i in 3:
		var x := gear.carrier.transform
		if i < 2 and track.parts.whole:
			var relative := gear.wearer.visual.global_transform.affine_inverse() * track.motion.rig.global_transform
			x = track._hand(i, relative)
		elif i < 2 and track.parts.separated:
			x = track.parts.pieces[i].transform * track.parts.neutral.affine_inverse()
		matrix.append_array(PackedVector3Array([x.basis.x, x.basis.y, x.basis.z, x.origin]))
	out.store_buffer(matrix.to_byte_array())
	return out.get_error() == OK


func _play(track: Fall, index: int) -> bool:
	var gear := track.gear
	var heat := gear.wearer.heat
	var hold := Bridge.capture(gear.stance.rig)
	var rest := gear.carrier.transform
	var out: FileAccess
	if not folder.is_empty():
		var path := folder.path_join("row-%d.bin" % index)
		if not Paths.unused(path):
			return false
		out = FileAccess.open(path, FileAccess.WRITE)
		if not out:
			return false
	if not _check(not track.sample(-1, 0, 3) and not track.sample(track.duration + 1, 0, 3), "time bounds"):
		return false
	var last := rest
	for step in track.duration + 1:
		if not track.sample(step, step / float(Fall.RATE), 3.0):
			return _check(false, "unable to pose %d at %d" % [index, step])
		if track.parts.separated != (step >= track.release) or not track.intact():
			return _check(false, "bad handoff timing")
		if heat.holder.visible != (step < track.landing):
			return _check(false, "heat fade timing")
		if gear.carrier.position.distance_to(last.origin) > 0.05:
			return _check(false, "carrier jump")
		if step > track.release + track.flight.size() and not last.is_equal_approx(gear.carrier.transform):
			return _check(false, "moving settled equipment")
		last = gear.carrier.transform
		if out and not _capture(track, out):
			return false
		poses += 1
	if out:
		out.close()
	peak = maxf(peak, track.handoff_error)
	if not _check(not Bridge.matches(track.motion.rig, hold)
			and track.parts.original.visible == track.parts.whole, "terminal hold"):
		return false
	if not _check(track.sample(track.release, 0, 1) and track.sample(track.duration, 0, 1)
			and last.is_equal_approx(gear.carrier.transform), "repeatable release"):
		return false
	if not _check(track.restore(0, 3) and Bridge.matches(track.motion.rig, hold) and heat.holder.visible
			and gear.carrier.transform.is_equal_approx(rest) and track.parts.original.visible, "restore"):
		return false
	return true


func _exercise(args: PackedStringArray) -> bool:
	if args.size() not in [2, 3]:
		return false
	if args.size() == 3:
		folder = args[2]
		if not Paths.folder(folder):
			return false
	var plan := Take.read(args[0], args[1])
	var posts := plan.has("duel")
	if not _check(SetOfFalls.valid(plan, posts) and not SetOfFalls.valid(plan, not posts), "roster"):
		return false
	var entry: Dictionary = plan.duel if posts else plan.reaction
	var keys := ["motion", "fire", "arsenal"] if posts else ["course", "arsenal"]
	for key in keys:
		var data := Take.read(entry.path, entry.sha256)
		if not Source._reference(data.get(key)):
			return false
		entry = data[key]
	if not _check(squad.open(stage, entry.path, entry.sha256), "equipment"):
		return false
	var shuffled := plan.duplicate(true)
	shuffled.rows.reverse()
	if not _check(not falls.mount(squad.items, shuffled, posts) and falls.tracks.is_empty(), "loadouts swapped"):
		return false
	if posts:
		var small := plan.duplicate(true)
		small.bounds[0] = 0.1
		if not _check(not falls.mount(squad.items, small, posts) and falls.tracks.is_empty(), "narrow reservation"):
			return false
	if not _check(falls.mount(squad.items, plan, posts), "mount") or not _inputs(plan):
		return false
	if posts and not _fit(plan):
		return false
	var inspected := {}
	for i in falls.tracks.size():
		var parts := falls.tracks[i].parts
		if parts.whole:
			var row: Dictionary = plan.rows[i]
			var input := Take.read(row.path, row.sha256)
			if not _check(parts.pieces.is_empty() and Parts.matches(parts.original.mesh, input.indices), "whole mesh"):
				return false
			whole += 1
		elif not inspected.has(parts.original.mesh):
			var row: Dictionary = plan.rows[i]
			var input := Take.read(row.path, row.sha256)
			var count := CornerCheck.corners(parts, input.groups)
			if not _check(count > 0, "reconstructed triangle corners"):
				return false
			corners += count
			inspected[parts.original.mesh] = true
		if not _play(falls.tracks[i], i):
			return false
	var guard := falls.tracks[0].parts
	if guard.whole:
		guard.original.hide()
	else:
		guard.pieces[0].free()
	if not _check(not falls.tracks[0].sample(0, 0, 3), "missing guard"):
		return false
	falls.close()
	for item in squad.items:
		if not _check(item.intact() and item.sample(0, 0, 3), "original rig intact"):
			return false
	return true


func _run() -> void:
	root.add_child(stage)
	var ok := _exercise(OS.get_cmdline_user_args())
	falls.close()
	squad.close()
	stage.free()
	await process_frame
	if ok:
		print("PASS equipped fall | checks=%d poses=%d handoff_mm=%.6f corners=%d whole=%d"
				% [checks, poses, 1000 * peak, corners, whole])
	quit(0 if ok else 1)
