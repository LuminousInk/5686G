extends RefCounted

# A sheet can really land in the near front, before Weather creates its
# StormLand. Keep the stationary landed node under the current Air owner
# until the actual litter owner exists and dust cleanup will not retire it.
static func keep_when_ready(air: Node3D, row: Dictionary, land, dust: float) -> void:
	if not row.get("pending_land",false):return
	var node = row.get("node")
	if not is_instance_valid(node) or node.is_queued_for_deletion() or node.get_parent()!=air:
		row.pending_land=false
		return
	if dust<=.01 or not is_instance_valid(land) or land.is_queued_for_deletion() or not land.is_inside_tree():
		return
	var litter = land.litter
	if not is_instance_valid(litter) or litter.is_queued_for_deletion() or not litter.is_inside_tree():
		return
	land.keep(node)
	row.pending_land=false
