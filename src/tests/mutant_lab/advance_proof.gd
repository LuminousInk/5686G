extends RefCounted
## Source, support, garment and assembled-prop checks for a single equipped
## stride. The stop report holds packed poses and separately playable windows.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Proof = preload("res://tests/mutant_lab/landing_proof.gd")
const RATE := Proof.RATE


static func valid(row: Variant) -> bool:
	if not row is Dictionary or row.size() != 4 or not Take._digest(row.get("loadout")):
		return false
	if not row.get("role") is String or row.role.is_empty():
		return false
	var pins := {}
	for name in ["stride", "brake"]:
		if not row.get(name) is Dictionary or row[name].size() != 4:
			return false
		for field in ["track", "report", "extent", "surfaces"]:
			var doc: Variant = row[name].get(field)
			if not Source._reference(doc) or pins.has(doc.sha256):
				return false
			pins[doc.sha256] = true
	return true


static func read(ref: Dictionary) -> Dictionary:
	return Take.read(ref.path, ref.sha256)


static func _identity(gear: Held, report: Dictionary, track: Dictionary, count: int) -> bool:
	if not gear.wearer._showing_detail() or not report.get("result") is Dictionary:
		return false
	var r: Dictionary = report.result
	for key in ["source", "calibration", "hold_sha256", "style_sha256", "take_sha256", "decoded_motion"]:
		if not Take._digest(report.get(key)):
			return false
	if report.source != gear.wearer.actor.source_digest or report.calibration != gear.stance.calibration:
		return false
	if report.hold_sha256 != gear.stance_pin or report.take_sha256 != track.take.sha256:
		return false
	if not report.get("action") is String or report.action != track.action:
		return false
	if not Take._integer(r.get("poses"), count + 1) or r.poses != count or not Proof._samples(r, count):
		return false
	return Take._digest(r.display.get("plan")) and r.display.plan == gear.wearer.display.digest


static func _contacts(contact: Variant, count: int) -> bool:
	if not contact is Dictionary or not Take._integer(contact.get("ticks"), count + 1) or contact.ticks != count:
		return false
	if not Take._integer(contact.get("hz"), RATE + 1) or contact.hz != RATE:
		return false
	for key in ["new_same_region_ticks", "new_rigid_pair_ticks"]:
		if not Take._integer(contact.get(key), count + 1):
			return false
	return contact.new_same_region_ticks == contact.new_rigid_pair_ticks and \
			Take._integer(contact.get("new_deforming_pair_ticks"), 1) and Take._integer(contact.get("cross_region_ticks"), 1)


static func _feet(feet: Variant, count: int, support := "") -> bool:
	if not feet is Dictionary:
		return false
	var grounded := PackedByteArray()
	grounded.resize(count)
	for side in ["l", "r"]:
		var foot: Variant = feet.get(side)
		if not foot is Dictionary or not Proof._below(foot.get("peak_stance_excursion_mm"), 1.0):
			return false
		if not Take._vector(foot.get("min_y_mm"), 2) or foot.min_y_mm[0] < -1.0 or foot.min_y_mm[1] < foot.min_y_mm[0]:
			return false
		if not foot.get("contact_ranges") is Array or foot.contact_ranges.is_empty():
			return false
		var last := -1
		for span in foot.contact_ranges:
			if not Take._vector(span, 2) or not Take._integer(span[0], count) or not Take._integer(span[1], count):
				return false
			if span[0] <= last or span[1] < span[0]:
				return false
			last = int(span[1])
			for t in range(int(span[0]), last + 1):
				grounded[t] = 1
		if last != count - 1 or (support == side and (foot.contact_ranges.size() != 1 or foot.contact_ranges[0][0] != 0)):
			return false
	return not grounded.has(0)


static func _covers(entry: Dictionary, key: String, field: String, count: int, bounds: Array) -> bool:
	var ext := read(entry.extent)
	var scan := read(entry.surfaces)
	for item in [ext, scan]:
		if not Take._digest(item.get("source_sha256")) or not Take._digest(item.get(field)) or item[field] != entry.track.sha256:
			return false
	if not Take._integer(scan.get("hz"), RATE + 1) or scan.hz != RATE:
		return false
	if not Take._integer(scan.get("poses"), count + 1) or scan.poses != count or not scan.get("samples") is Array:
		return false
	if not ext.get("bounds") is Dictionary or not ext.bounds.has_all(["assembled", "display", key]):
		return false
	for part in [key, "assembled"]:
		var pair := {"actor": ext.bounds.display, "outfit": ext.bounds[part]}
		if not Proof._covered({"result": {"bounds": pair}}, bounds):
			return false
	var seen := false
	for row in scan.samples:
		if not row is Dictionary or not row.get("name") is String:
			return false
		if row.name != key:
			continue
		if seen or not row.get("ok") is bool or not row.ok:
			return false
		for n in ["between", "skin", "prop"]:
			if not Take._integer(row.get(n), 1):
				return false
		if not Proof._below(row.get("floor"), 0.5) or not Proof._below(row.get("drift"), 0.5):
			return false
		seen = true
	return seen


static func _cadence(report: Dictionary, track: Dictionary, count: int) -> bool:
	if not report.get("braced") is bool or not report.braced or not report.get("graphical") is bool or not report.graphical:
		return false
	var walk: bool = track.action == "patrol"
	if not report.get("donor") is String or report.donor != ("walk-large" if walk else "zombie-run"):
		return false
	if not report.get("donor_action") is String or report.donor_action != ("Walk_Large" if walk else "Zombie Run"):
		return false
	if not Take._digest(report.get("raw_motion")) or not Take._vector(report.get("donor_errors_mm_deg_relative_scale"), 3):
		return false
	var err: Array = report.donor_errors_mm_deg_relative_scale
	if not Proof._below(err[0], 0.25) or not Proof._below(err[1], 0.1) or not Proof._below(err[2], 0.001):
		return false
	if not Take._integer(report.get("event_hz"), RATE + 1) or report.event_hz != RATE:
		return false
	if not Take._scalar(report.get("forward_m")) or absf(report.forward_m - track.forward[-1]) > 0.00001:
		return false
	var contact: Variant = report.result.get("contact")
	if not _contacts(contact, count) or not _feet(contact.get("feet"), count):
		return false
	var events: Variant = report.get("footfalls")
	if not events is Array or events.size() != 4:
		return false
	var last := 0
	for i in events.size():
		var event: Variant = events[i]
		var side := "l" if i % 2 == 0 else "r"
		if not event is Dictionary or not event.get("foot") is String or event.foot != side:
			return false
		if not Take._integer(event.get("tick"), count) or event.tick <= last:
			return false
		var spans: Array = contact.feet[side].contact_ranges
		if spans.size() != 3 or spans[0][0] != 0 or spans[1 + i / 2][0] != event.tick:
			return false
		last = int(event.tick)
	return true


static func _windows(report: Dictionary, stops: Dictionary, count: int) -> bool:
	var playable: Variant = report.result.get("playable")
	if not playable is Dictionary or not Take._integer(playable.get("poses"), count + 1) or playable.poses != count:
		return false
	if not playable.get("stops") is Array or playable.stops.size() != stops.rows.size():
		return false
	for i in stops.rows.size():
		var row: Dictionary = stops.rows[i]
		var sample: Variant = playable.stops[i]
		if not sample is Dictionary or not Take._integer(sample.get("entry"), Take.RATE * 10 + 1) or sample.entry != row.entry:
			return false
		if not _feet(sample.get("feet"), (row.forward.size() - 1) * 4 + 1, row.support):
			return false
	# The reference hold precedes the disjoint playable windows in this audit.
	return _contacts(report.result.get("contact"), count + 1)


static func accepts(gear: Held, row: Dictionary, bounds: Array, track: Dictionary, stops: Dictionary) -> Array:
	# The caller has already checked both track schemas against the live stance.
	if row.loadout != gear.loadout_pin or row.role != gear.wearer.label or not gear.rotor:
		return []
	var walk := read(row.stride.report)
	var brake := read(row.brake.report)
	var length: int = (track.forward.size() - 1) * 4 + 1
	var total := 0
	for segment in stops.rows:
		total += (segment.forward.size() - 1) * 4 + 1
	var packed: int = total + 3 * (stops.rows.size() - 1)
	if not _identity(gear, walk, track, length) or not _identity(gear, brake, stops, packed):
		return []
	if not Take._digest(walk.get("track_sha256")) or walk.track_sha256 != row.stride.track.sha256:
		return []
	if not Take._digest(brake.get("stops_sha256")) or brake.stops_sha256 != row.brake.track.sha256:
		return []
	if not Take._digest(brake.get("stride_sha256")) or brake.stride_sha256 != walk.track_sha256:
		return []
	if not Take._digest(brake.get("gait_sha256")) or brake.gait_sha256 != walk.style_sha256:
		return []
	if not Take._digest(brake.get("detail_sha256")) or brake.detail_sha256 != gear.wearer.display.digest:
		return []
	if brake.decoded_motion != walk.decoded_motion or not brake.get("donor") is String or brake.donor != walk.get("donor"):
		return []
	if not _cadence(walk, track, length) or not _windows(brake, stops, total):
		return []
	if not _covers(row.stride, row.loadout, "track", length, bounds):
		return []
	if not _covers(row.brake, row.loadout, "stops", total, bounds):
		return []
	return walk.footfalls
