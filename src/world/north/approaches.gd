extends RefCounted

# Reuse the verified four countryside transfers. Surfaces in the southern
# districts, the river crossing, rails and the city grids keep their own finish.
const Library = preload("res://world/north/library.gd")
const LANES := {"i35":8.0,"nw":5.0,"chalk":5.0}
const CITY_LIMIT := 13610.0
const CLEARINGS := ["tin_wing","trinity_wash","abbott","rinse"]
const RECOVERY_STOPS := ["trinity","wingstop"]
const INSPECTION_STOPS := ["abbott","rinse"]
const Site = preload("res://world/north/site.gd")
var decks := {}
var stops := {}


func dress(section: Node3D, cell: int, corridor) -> void:
	if cell<19 or cell>27 or not Library.mount():
		return
	for route: String in LANES:
		var body := section.get_node_or_null(route+"Pavement")
		if not body or not body.get_child_count():
			continue
		var strip := body.get_child(0) as MeshInstance3D
		if not strip or not strip.material_override is ShaderMaterial:
			continue
		# RoadLane instances share their material across 500 m sections.
		# A local copy keeps this assignment out of neighboring cells.
		if not decks.has(route):
			var deck := strip.material_override.duplicate() as ShaderMaterial
			deck.set_shader_parameter("road_deck",Library.country)
			deck.set_shader_parameter("road_style",1)
			deck.set_shader_parameter("road_radius",LANES[route])
			if route=="i35":
				deck.set_shader_parameter("road_south_z",corridor.position.z-CITY_LIMIT)
			decks[route] = deck
		strip.material_override = decks[route]
	if stops.is_empty():
		var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/north/stops.json"))
		for site: Dictionary in data:
			# Never partially stream a recovery site using the earlier exact private pack.
			if site.id in RECOVERY_STOPS and not Library.recovery_sites:
				continue
			if site.id in INSPECTION_STOPS and not Library.inspection_sites:
				continue
			var home := floori(site.items[0][3]/corridor.plan.chunk)
			if not stops.has(home):
				stops[home] = []
			stops[home].append(site)
	for site: Dictionary in stops.get(cell,[]):
		Site.new().setup(corridor,site,section)
