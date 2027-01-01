extends RefCounted

# Share one Iron roster between the offline model audit and live visits.
# Exclude the three later Metroplex pickups, which own independent save IDs.
const Content = preload("res://content_path.gd")
const BASELINE := {
	"waco_bridge":57, "fort_hood":30, "nukees":138, "stockyards":52,
	"comanche_peak":13, "paluxy":8, "dealey":34
}
const PREFIXES := [
	"waco_bridge_exchange_", "waco_bridge_strip_", "waco_bridge_evac_", "nukees_cotton_", "nukees_pump_", "nukees_fuel_pump_row_",
	"fort_hood_relay_", "fort_hood_triage_", "dealey_payroll_", "dealey_approach_", "dealey_press_", "dealey_handoff_",
	"stockyards_brass_", "comanche_peak_transfer_", "nukees_motor_ad_", "stockyards_syndicate_",
	"stockyards_clinic_", "paluxy_lookout_", "stockyards_roll_", "stockyards_freight_"
]
const SINGLE_ROLES := ["fort_hood_t51_pool_05", "comanche_peak_circuitry_06", "nukees_bike_129",
	"stockyards_counter_06", "stockyards_counter_18"]


static func selected(id: String) -> bool:
	for prefix in PREFIXES:
		if id.begins_with(prefix):
			return true
	return id in SINGLE_ROLES


static func matches_mode(mode: String, bound: int, total: int) -> bool:
	# An unqualified survey reports partial availability. Explicit source and
	# fallback walks require the whole surviving sector to match their mode.
	match mode:
		"0": return bound==0
		"1": return bound==total
		_: return mode.is_empty()


static func verify(key: String, sector: Node, collected: Array = [], mode := OS.get_environment("NORTH_MODELS")) -> bool:
	var zone: Variant = JSON.parse_string(FileAccess.get_file_as_string(Content.file("zones/"+key+".json")))
	if not zone is Dictionary or zone.get("id","")!=key or not BASELINE.has(key):
		return false
	var bodies := {}
	for part in sector.get_children():
		var id: String = part.get_meta("instance_id","")
		if id.is_empty():
			continue
		if bodies.has(id):
			print("Duplicate zone body ",id)
			return false
		bodies[id] = part
	var removed := 0
	var checked := 0
	var bound := 0
	for row in zone.objects:
		if not selected(row.instance_id):
			continue
		if row.instance_id in collected:
			if bodies.has(row.instance_id):
				print("Collected Iron pickup reappeared ",row.instance_id)
				return false
			removed += 1
			continue
		var body := bodies.get(row.instance_id) as StaticBody3D
		if not body or body.get_meta("ls_tag","")!=row.ls_tag or body.get_meta("mesh_path","")!=row.mesh_path \
				or body.get_meta("archive_key","")!=row.archive_key or body.get_meta("asset_tag","")!=row.asset_tag:
			print("Missing or reassigned Iron body ",row.instance_id)
			return false
		checked += 1
		var path: String = body.get_meta("resolved_path","")
		if path.is_empty() and body.get_meta("placeholder_pending",false):
			if FileAccess.file_exists(row.mesh_path) or ResourceLoader.exists(row.mesh_path,"PackedScene"):
				print("Iron source present but unbound ",row.instance_id)
				return false
			continue
		var visual := body.get_node_or_null("VisualRoot")
		if path!=row.mesh_path or body.get_meta("placeholder_pending",true) or not visual \
				or visual.get_child_count()!=1 or visual.get_child(0).scene_file_path!=path \
				or not visual.find_children("*","MeshInstance3D",true,false).any(visible_mesh):
			print("Wrong Iron source ",row.instance_id)
			return false
		bound += 1
	print("IRON ",key," bodies=",checked," collected=",removed," source_bound=",bound," pending=",checked-bound)
	return removed==collected.size() and checked+removed==BASELINE[key] \
		and matches_mode(mode,bound,checked)


static func visible_mesh(node: MeshInstance3D) -> bool:
	return node.is_visible_in_tree() and node.mesh!=null and node.mesh.get_surface_count()>0
