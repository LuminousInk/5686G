extends RefCounted
## Negative controls against the same pinned proof the host just accepted.
## Never edits the originals or moves an actor.

const Gate = preload("res://tests/mutant_lab/post_advance.gd")
const Proof = preload("res://tests/mutant_lab/advance_proof.gd")


static func exercise(gate: Gate, plan: Dictionary, check: Callable) -> bool:
	if not check.call(Gate.plan_valid(plan) and gate.braced.size() == plan.moves.size(), "loaded evidence"):
		return false
	var row: Dictionary = plan.moves[0]
	var bad := plan.duplicate(true)
	bad.moves.append(row)
	check.call(not Gate.plan_valid(bad), "duplicate loadout")
	for field in ["report", "surfaces", "extent", "track"]:
		bad = plan.duplicate(true)
		bad.moves[0].stride[field] = row.brake[field]
		check.call(not Gate.plan_valid(bad), "shared stop pin " + field)
	var gear := gate.cast.items[gate.braced[0]]
	var walk := Proof.read(row.stride.report)
	var brake := Proof.read(row.brake.report)
	var track := Proof.read(row.stride.track)
	var stops := Proof.read(row.brake.track)
	var count := int(walk.result.poses)
	var n := int(brake.result.playable.poses)
	var limit := gate.reservation.duplicate()
	check.call(Proof.accepts(gear, row, limit, track, stops).size() == 4, "complete proof")
	for part in ["stride", "brake"]:
		bad = row.duplicate(true)
		bad[part].report.sha256 = "0".repeat(64)
		check.call(Proof.accepts(gear, bad, limit, track, stops).is_empty(), "missing report " + part)
		var key := "track" if part == "stride" else "stops"
		var ticks := count if part == "stride" else n
		check.call(not Proof._covers(row[part], "0".repeat(64), key, ticks, limit), "unmeasured garment")
		check.call(not Proof._covers(row[part], row.loadout, key, ticks, [0.1, 0.1, 0.1, 0.1]), "undersized envelope")
	for field in ["calibration", "hold_sha256", "take_sha256", "source"]:
		bad = walk.duplicate(true)
		bad[field] = "0".repeat(64)
		check.call(not Proof._identity(gear, bad, track, count), "wrong " + field)
	bad = walk.duplicate(true)
	bad.result.display.plan = "0".repeat(64)
	check.call(not Proof._identity(gear, bad, track, count), "different display")
	bad = walk.duplicate(true)
	bad.result.bake_ticks = [0]
	check.call(not Proof._identity(gear, bad, track, count), "no evaluated endpoint")
	for field in ["graphical", "braced"]:
		bad = walk.duplicate(true)
		bad[field] = false
		check.call(not Proof._cadence(bad, track, count), "missing " + field)
	bad = walk.duplicate(true)
	bad.footfalls[1].tick += 1
	check.call(not Proof._cadence(bad, track, count), "audible before or after plant")
	bad = walk.duplicate(true)
	bad.donor_action = ""
	check.call(not Proof._cadence(bad, track, count), "wrong donor motion")
	bad = walk.duplicate(true)
	bad.result.contact.feet.l.contact_ranges[0][0] = 1
	check.call(not Proof._cadence(bad, track, count), "unplanted start")
	for field in ["new_deforming_pair_ticks", "cross_region_ticks"]:
		bad = brake.duplicate(true)
		bad.result.contact[field] = 1
		check.call(not Proof._windows(bad, stops, n), "unchecked intersection")
	bad = brake.duplicate(true)
	bad.result.playable.stops[0].feet[stops.rows[0].support].contact_ranges[0][0] = 1
	check.call(not Proof._windows(bad, stops, n), "lost support foot")
	bad = brake.duplicate(true)
	bad.result.playable.stops[0].feet.l.peak_stance_excursion_mm = 5.0
	check.call(not Proof._windows(bad, stops, n), "sliding step")
	bad = brake.duplicate(true)
	bad.result.playable.stops.pop_back()
	check.call(not Proof._windows(bad, stops, n), "untested stop")
	return true
