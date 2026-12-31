extends "survey.gd"

# Native regression checks use the two public receipts and public kit meshes
# in their original locations. Neither exercise installs a district.
func run() -> void:
	var ok := receipts(false) and receipts(true) and public_mesh() and iron_modes()
	print("METROPLEX_PUBLIC_BINDINGS ",ok)
	quit(0 if ok else 1)


func iron_modes() -> bool:
	for count in [0,1,34]:
		if not travel.Iron.matches_mode("",count,34) or travel.Iron.matches_mode("1",count,34)!=(count==34) \
				or travel.Iron.matches_mode("0",count,34)!=(count==0):
			return false
	return true


func receipts(shared: bool) -> bool:
	var folder: String = get_script().resource_path.get_base_dir().path_join("..")
	var specs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("models.json")))
	var csv := FileAccess.open(folder.path_join("sources_shared.csv" if shared else "sources.csv"),FileAccess.READ)
	if not csv:
		return false
	csv.get_csv_line()
	var roles := {}
	while not csv.eof_reached():
		var row := csv.get_csv_line()
		if row.size()==1 and row[0].is_empty():
			continue
		if row.size()!=13:
			return false
		var role := row[1]
		if role.begins_with("poster_"):
			continue
		if roles.has(role) or not specs.has(role):
			return false
		var record := {"spec":specs[role],"ls_tag":row[2],"source_sha256":row[5],"sha256":row[8],
			"triangles":row[9].to_int(),"surfaces":row[10].to_int(),"texture_edge":row[11].to_int()}
		if shared:
			record.images = {}
		if not travel.reviewed(record,row,shared) or travel.reviewed(record,row,not shared):
			print("Receipt mismatch ",role)
			return false
		record.triangles += 1
		if travel.reviewed(record,row,shared):
			return false
		roles[role] = true
	return roles.size()==100 and roles.size()==specs.size()


func public_mesh() -> bool:
	var barrel := load("res://first_watch/kit/barrel.glb") as PackedScene
	var case_scene := load("res://first_watch/kit/case.glb") as PackedScene
	var visual := barrel.instantiate()
	root.add_child(visual)
	var mesh := pickup_mesh(root,barrel.resource_path)
	var other := travel.scene_mesh(case_scene)
	var ok := mesh!=null and other!=null and mesh.mesh==travel.scene_mesh(barrel) \
		and mesh.mesh!=other and pickup_mesh(root,case_scene.resource_path)==null
	if ok:
		mesh.material_override = other.surface_get_material(0)
		ok = pickup_mesh(root,barrel.resource_path)==null
		mesh.material_override = null
		visual.hide()
		ok = ok and pickup_mesh(root,barrel.resource_path)==null
	visual.free()
	return ok
