extends SceneTree

# Dump the placements found in a real, loaded world. Never count a source
# merely because the collection or a catalog lists it.
const Stock = preload("res://world/south/stock.gd")
var file: FileAccess
var total := 0
var ids := {}
var surfaces := 0
var faces := 0
var far := 0
var levels := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		printerr("Expected a new absolute .csv output path after --")
		quit(1)
		return
	if not Stock.mount():
		printerr("Owner inventory requires the reviewed sidecar")
		quit(1)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	game.corridor.set_physics_process(false)
	game.corridor.refresh(Vector3(106,1,76))
	if not game.story.apply("triage_accept"):
		quit(1)
		return
	game.fixtures.refresh()
	for i in 5:
		await physics_frame
	var areas := {}
	for id: String in game.town.plan.worksites:
		var group: Node = game.town.get_node_or_null(NodePath(id))
		if not group:
			push_error("Missing Drive scene "+id)
			quit(1)
			return
		areas[id] = group
	var case_body = game.fixtures.here.get("medical_case")
	if not case_body or not case_body.has_node("Source_case"):
		printerr("Missing the active triage pickup")
		quit(1)
		return
	areas["DrugstoreQuest"] = case_body
	file = FileAccess.open(args[0],FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_csv_line(["location","role","uid","piece","world_x","world_y","world_z","yaw_deg","width_m","height_m","depth_m",
		"triangles","lod_floor","surfaces","lod_surfaces","normal_maps","max_texture_px","batch_count","range_m"])
	for name: String in areas:
		if not audit(name,areas[name]):
			printerr("Invalid geometry in ",name)
			quit(1)
			return
	file.close()
	print("OBSERVED placements=",total," sources=",ids.size()," surfaces=",surfaces," with_lod=",levels,
		" triangles=",faces," lower_bound=",far)
	quit(0 if total>0 else 1)


func audit(site: String, area: Node) -> bool:
	for group: Node in area.find_children("*","Node3D",true,false):
		if not group.has_meta("source_uid"):
			continue
		var uid: String = group.get_meta("source_uid")
		var poses: Array = group.get_meta("placements")
		var roles: Array = group.get_meta("roles")
		var key := String(group.name).trim_prefix("Source_")
		var model := Stock.read(key)
		if model.is_empty() or model.uid!=uid or poses.size()!=roles.size() or group.get_child_count()!=model.parts.size():
			return false
		var info := {"faces":0,"floor":0,"calls":0,"lod":0,"normals":0,"map":0,"reach":0}
		for node in group.get_children():
			var mesh: ArrayMesh
			if node is MeshInstance3D and poses.size()==1:
				mesh = node.mesh
			elif node is MultiMeshInstance3D and node.multimesh.instance_count==poses.size():
				mesh = node.multimesh.mesh
			if not mesh:
				return false
			info.reach = node.visibility_range_end
			metrics(mesh,info)
		for i in poses.size():
			var at: Transform3D = group.global_transform*poses[i]
			var yaw := rad_to_deg(at.basis.orthonormalized().get_euler().y)
			var dims: Vector3 = model.size*at.basis.get_scale()
			file.store_csv_line(PackedStringArray([site,roles[i],uid,key,at.origin.x,at.origin.y,at.origin.z,yaw,dims.x,dims.y,dims.z,
				info.faces,info.floor,info.calls,info.lod,info.normals,info.map,poses.size(),info.reach].map(func(v): return str(v))))
		ids[uid] = true
		total += poses.size()
		surfaces += info.calls
		levels += info.lod
		faces += info.faces*poses.size()
		far += info.floor*poses.size()
	return true


func metrics(mesh: ArrayMesh, info: Dictionary) -> void:
	var data: Array = mesh.get("_surfaces")
	for index in mesh.get_surface_count():
		info.calls += 1
		var count := mesh.surface_get_array_index_len(index)
		var vertices := mesh.surface_get_array_len(index)
		var triangles := (count if count else vertices)/3
		info.faces += triangles
		# Godot 4.6 stores each LOD as a threshold and a packed index buffer.
		var lods: Array = data[index].get("lods",[])
		if lods.size()>1:
			info.lod += 1
			info.floor += lods[-1].size()/(3*(4 if vertices>65535 else 2))
		else:
			info.floor += triangles
		var material := mesh.surface_get_material(index) as BaseMaterial3D
		if material:
			if material.normal_enabled and material.normal_texture:
				info.normals += 1
			for texture in [material.albedo_texture,material.normal_texture,material.roughness_texture,material.metallic_texture]:
				if texture:
					info.map = maxi(info.map,maxi(texture.get_width(),texture.get_height()))
