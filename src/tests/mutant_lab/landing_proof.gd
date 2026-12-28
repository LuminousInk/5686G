extends RefCounted
## Match the fitted report to the exact displayed rig before an outdoor
## drop can play. Limits mirror the body and support audits in the tools.

const Held = preload("res://tests/mutant_lab/held.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const RATE := 4 * Take.RATE


static func _below(value: Variant, limit: float) -> bool:
	return Take._scalar(value) and value >= 0.0 and value < limit


static func _samples(proof: Dictionary, count: int) -> bool:
	var skin: Variant = proof.get("display")
	var ticks: Variant = proof.get("bake_ticks")
	if not skin is Dictionary or not ticks is Array or ticks.size() < 2:
		return false
	if not Take._integer(skin.get("bakes"), count + 1) or skin.bakes != ticks.size():
		return false
	var last := -1
	for t in ticks:
		if not Take._integer(t, count) or t <= last:
			return false
		last = int(t)
	if ticks[0] != 0 or last != count - 1:
		return false
	return _below(proof.get("peak_error_mm"), 0.25) and _below(proof.get("bake_vs_source_weights_mm"), 0.4) and \
			_below(proof.get("bake_vs_native_weights_mm"), 0.4) and _below(skin.get("bake_vs_native_weights_mm"), 0.5)


static func _ground(support: Variant) -> bool:
	if not support is Dictionary or not Take._integer(support.get("sample_rate"), RATE + 1) or support.sample_rate != RATE:
		return false
	if not _below(support.get("floor_error_mm"), 1.0) or not _below(support.get("heel_drift_mm"), 1.0):
		return false
	if not Take._vector(support.get("last_gaps_mm"), 3):
		return false
	for gap in support.last_gaps_mm:
		if absf(gap) >= 1.0:
			return false
	return true


static func _contact(data: Variant, wardrobe: Variant, count: int) -> bool:
	if not data is Dictionary or not wardrobe is Dictionary:
		return false
	if not Take._integer(data.get("hz"), RATE + 1) or data.hz != RATE:
		return false
	if not Take._integer(data.get("ticks"), count + 1) or data.ticks != count:
		return false
	for key in ["new_same_region_ticks", "new_rigid_pair_ticks"]:
		if not Take._integer(data.get(key), count + 1):
			return false
	if data.new_same_region_ticks != data.new_rigid_pair_ticks:
		return false
	for key in ["cross_region_ticks", "new_deforming_pair_ticks"]:
		if not Take._integer(data.get(key), 1):
			return false
	for key in ["body", "between_garment_groups"]:
		if not wardrobe.get(key) is Dictionary or not Take._integer(wardrobe[key].get("samples"), 1):
			return false
	return true


static func _covered(report: Dictionary, bounds: Array) -> bool:
	# These extrema include the display mesh and dressed body at every native
	# subframe. The free prop and moving rotor still require a separate sweep.
	var measured: Variant = report.result.get("bounds")
	if not measured is Dictionary or not Take._vector(bounds, 4):
		return false
	for key in ["actor", "outfit"]:
		var pair: Variant = measured.get(key)
		if not pair is Array or pair.size() != 2 or not Take._vector(pair[0], 3) or not Take._vector(pair[1], 3):
			return false
		for axis in 3:
			if pair[0][axis] >= pair[1][axis]:
				return false
		if pair[0][0] < -bounds[0] or pair[1][0] > bounds[0] or pair[0][1] < -0.001 or \
				pair[1][1] > bounds[1] or pair[0][2] < -bounds[2] or pair[1][2] > bounds[3]:
			return false
	return true


static func accepts(item: Held, report: Dictionary, count: int, bounds: Array) -> bool:
	if not item or not item.wearer._showing_detail() or count < 2:
		return false
	if not Take._digest(report.get("source")) or report.source != item.wearer.actor.source_digest:
		return false
	if not Take._digest(report.get("calibration")) or report.calibration != item.stance.calibration:
		return false
	if not Take._digest(report.get("detail_sha256")) or report.detail_sha256 != item.wearer.display.digest:
		return false
	var proof: Variant = report.get("result")
	if not proof is Dictionary or not Take._integer(proof.get("poses"), count + 1) or proof.poses != count:
		return false
	if not _covered(report, bounds) or not _samples(proof, count):
		return false
	if not Take._digest(proof.display.get("plan")) or proof.display.plan != report.detail_sha256:
		return false
	return _ground(proof.get("support")) and _contact(proof.get("contact"), proof.get("wardrobe"), count)
