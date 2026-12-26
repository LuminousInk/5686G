extends SceneTree

# Export the actual baked lane samples, including tangents and the depot access.
func _initialize() -> void:
	var path := ProjectSettings.globalize_path("res://../content/zones/i35_corridor.json")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var routes := []
	for id in ["i35","sh130","access","rail_south","rail_north"]:
		var lane := preload("res://world/highway.gd").new()
		lane.build(plan[id],16 if id=="i35" else 10)
		var route := []
		for point in lane.samples:
			route.append([snappedf(point.x,.1),snappedf(-point.z,.1)])
		routes.append(route)
		lane.free()
	var file := FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	file.store_string(JSON.stringify(routes))
	file.close()
	quit()
