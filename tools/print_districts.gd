extends SceneTree
var plan = JSON.parse_string(FileAccess.get_file_as_string("res://../content/zones/i35_corridor.json"))
var stops = JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
var relief = preload("res://world/relief.gd").new(plan)
var roads := []
func _initialize():
	plan.sectors = JSON.parse_string(FileAccess.get_file_as_string("res://../content/zones/sector_index.json")).sectors
	relief.prepare_pads(stops)
	for id in ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]:
		var road = preload("res://world/railway.gd").new() if id.begins_with("rail") else preload("res://world/highway.gd").new()
		if id=="rail_north":
			road.tracks = 2
		road.build(plan[id],16 if id=="i35" else 10,relief)
		roads.append(road)
	var planner = preload("res://world/cities/plan.gd").new()
	planner.setup(self)
	var data := {}
	for id in planner.AREAS:
		var result := {}
		planner.generate(id,result,Vector2.ZERO)
		var area:Rect2 = planner.AREAS[id]
		var sites := []
		for lots in result.tiles.values():
			for lot in lots:
				sites.append([lot[0].x,lot[0].y,lot[2].x,lot[2].z,lot[5],lot[4],lot[8]])
		data[id] = {"sites":sites,"area":[area.position.x,area.position.y,area.size.x,area.size.y],
			"districts":planner.PRECINCTS.ZONES[id]}
	for road in roads:
		road.free()
	var out := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	out.store_line(JSON.stringify(data))
	out.close()
	quit()
