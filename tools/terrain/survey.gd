extends SceneTree

# Export the unmodified DEM, curved right-of-way samples and crossing levels.
# Pass a work directory outside the repository after --.
func _initialize() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dest)
	var path := ContentPath.resolve("zones/i35_corridor.json")
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var profile := preload("res://world/relief.gd").new(cfg)
	var routes := {}
	for id in ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]:
		var road := preload("res://world/highway.gd").new()
		road.build(cfg[id],16 if id=="i35" else 10,profile)
		var points := []
		for p in road.samples:
			var v: Vector3 = p-profile.depot
			points.append([v.x,v.z])
		routes[id] = points
		road.free()
	var rivers := []
	for crossing in profile.crossings:
		var v: Vector3 = crossing-profile.depot
		rivers.append([v.x,v.z,v.y])
	var survey := {"roads":routes,"rivers":rivers}
	FileAccess.open(dest.path_join("roads.json"),FileAccess.WRITE).store_string(JSON.stringify(survey))
	var file := FileAccess.open(dest.path_join("survey.f32"),FileAccess.WRITE)
	for z in range(-7680,8704,8):
		var row := PackedFloat32Array()
		for x in range(-4800,3392,8):
			row.append(profile.natural(x+profile.depot.x,z+profile.depot.z))
		file.store_buffer(row.to_byte_array())
	file.close()
	quit()
