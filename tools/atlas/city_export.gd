extends SceneTree

# Reuse the live siting and destruction rules, including clearance from all
# nine transit splines. Supply an output file after --.
func _initialize() -> void:
	export_plan.call_deferred()


func export_plan() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var w = zone.get_node("Game").corridor
	var planner = w.cities.layout
	var results := {}
	for id in planner.AREAS:
		var bounds: Rect2 = planner.AREAS[id]
		var output := {}
		planner.generate(id,output,bounds.get_center())
		var buildings := []
		for lots in output.tiles.values():
			for lot in lots:
				buildings.append([lot[0].x,lot[0].y,lot[2].x,lot[2].z,roundi(rad_to_deg(lot[5])),int(lot[4]),int(lot[7])])
		var area: Dictionary = w.relief.urban[id].duplicate()
		area.buildings = buildings
		area.erase("sites")
		area.extent = [bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y]
		area.markers = {}
		for sector in w.plan.sectors:
			if bounds.has_point(Vector2(sector.xz[0],sector.xz[1])):
				area.markers[sector.title] = sector.xz
		results[id] = area
	var path := OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(path,FileAccess.WRITE)
	var output := JSON.stringify(results)
	if path.ends_with(".html"):
		var template: String = get_script().resource_path.get_base_dir().path_join("cities.html")
		var html := FileAccess.get_file_as_string(template)
		output = html.replace("ATLAS_DATA",output.replace("<","\\u003c"))
	file.store_string(output)
	file.close()
	quit()
