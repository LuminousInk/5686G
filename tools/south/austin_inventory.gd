extends SceneTree

# Count only instances and matching shapes published in the live sector.
const City = preload("res://world/south/austin_stock.gd")
const Stock = preload("res://world/south/stock.gd")
const Plan = preload("res://world/south/congress_blocks.gd")
const Traffic = preload("res://world/south/congress_traffic.gd")
var rows := []
var ids := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		printerr("Expected a new absolute CSV file after --")
		quit(1)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var world = zone.get_node("Game").corridor
	world.set_physics_process(false)
	world.refresh(Vector3(8,-7,3400))
	var loader = load(get_script().resource_path.get_base_dir().get_base_dir().path_join("capture_load.gd"))
	if not loader.settle(world) or not world.sectors.loaded.has("capitol"):
		quit(1)
		return
	await physics_frame
	var site: Node3D = world.sectors.loaded.capitol
	if not world.relief.crossing or not Stock.mount() or not collect(site):
		printerr("Incomplete private build or unmatched collision after ",rows.size()," placements")
		quit(1)
		return
	var expected := 1+4+Plan.CONTROL.size()+Traffic.STOPS.size()
	for block in Plan.LOTS.values():
		expected += block.size()
	if expected!=rows.size():
		printerr("Expected ",expected," placements but found ",rows.size())
		quit(1)
		return
	var csv := FileAccess.open(args[0],FileAccess.WRITE)
	if not csv:
		quit(1)
		return
	csv.store_csv_line(["role","source_piece","source_id","pivot_x","pivot_y","pivot_z","yaw_deg","scale","collision_triangles"])
	for row in rows:
		csv.store_csv_line(row)
	csv.close()
	print("PASS live Austin inventory | placements=",rows.size()," distinct Drive IDs=",ids.size())
	zone.queue_free()
	await process_frame
	quit()


func record(role: String, key: String, uid: String, t: Transform3D, hit: CollisionShape3D) -> bool:
	if uid.is_empty() or not hit or hit.disabled or not hit.shape is ConcavePolygonShape3D:
		return false
	if t.origin.distance_to(hit.global_position)>.002:
		printerr(key, " expected ", t.origin, " vs hit ",hit.global_position)
		return false
	var faces: int = hit.shape.get_faces().size()/3
	if not faces:
		return false
	var p := t.origin
	ids[uid] = true
	rows.append([role,key,uid,str(p.x),str(p.y),str(p.z),
		str(rad_to_deg(t.basis.orthonormalized().get_euler().y)),str(t.basis.get_scale().x),str(faces)])
	return true


func collect(site: Node3D) -> bool:
	var seat := site.get_node("capitol_dome_00/VisualRoot/TexasStateCapitol") as MeshInstance3D
	if not seat or seat.mesh!=City.acquire("legislature"):
		return false
	if not record("State House","legislature",City.uid("legislature"),seat.global_transform,
			seat.get_parent().get_parent().find_children("*","CollisionShape3D",false,false)[0]):
		return false
	var district := site.get_node("Congress")
	for body in district.get_children():
		if body.has_meta("module"):
			var view: MeshInstance3D = body.find_children("*","MeshInstance3D",false,false)[0]
			if not record("Crossing",body.get_meta("module"),body.get_meta("source_uid"),view.global_transform,
					body.find_children("*","CollisionShape3D",false,false)[0]):
				return false
		elif body.has_meta("placements"):
			var view: MultiMeshInstance3D = body.find_children("*","MultiMeshInstance3D",false,false)[0]
			var hits := body.find_children("*","CollisionShape3D",false,false)
			if hits.size()!=view.multimesh.instance_count or City.acquire(body.name)!=view.multimesh.mesh:
				return false
			for i in hits.size():
				# The dummy renderer returns identity for every MultiMesh transform.
				var local: Transform3D = body.get_meta("placements")[i][0]
				if DisplayServer.get_name()!="headless":
					local = view.multimesh.get_instance_transform(i)
				var pose := view.global_transform*local
				if not record(body.get_meta("placements")[i][1],body.name,body.get_meta("source_uid"),pose,hits[i]):
					return false
	var cars := district.get_node("CongressTraffic")
	for group in cars.get_children():
		if not group.has_meta("roles"):
			continue
		var key := String(group.name).trim_prefix("Source_")
		if group.get_child_count()!=Stock.read(key).parts.size():
			return false
		var roles: Array = group.get_meta("roles")
		for i in roles.size():
			var pose: Transform3D = group.global_transform*group.get_meta("placements")[i]
			if not record(roles[i],key,group.get_meta("source_uid"),pose,cars.get_node(roles[i])):
				return false
	return true
