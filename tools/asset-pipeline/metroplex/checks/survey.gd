extends SceneTree

# Probe the loaded mesh feet against the terrain or other collision in the
# game. A bare source file, or an entry in a parts list, cannot pass here.
const KIT := "res://archive/metroplex/"
# High-span trusses and wall signs are fixed at their ends or their backs.
const BRACKETED := ["deck","travel","hotelblade","autoparts"]
var world
var player
var rays: PhysicsDirectSpaceState3D
var index: Dictionary
var failed := 0
var total := 0
var ledger: FileAccess


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.disable_3d = true
	index = JSON.parse_string(FileAccess.get_file_as_string(KIT+"index.json"))
	if OS.has_environment("DFW_LEDGER"):
		ledger = FileAccess.open(OS.get_environment("DFW_LEDGER"),FileAccess.WRITE)
		ledger.store_csv_line(["sector","role","asset_tag","node","x","y","z","yaw","gap","triangles"])
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 14:
		await physics_frame
	var game = zone.get_node("Game")
	world = game.corridor
	player = game.player
	world.set_physics_process(false)
	player.set_physics_process(false)
	rays = zone.get_world_3d().direct_space_state
	for key in OS.get_cmdline_user_args():
		await visit(key)
	zone.queue_free()
	await process_frame
	print("SURVEY errors=",failed," instances=",total)
	quit(1 if failed or total==0 else 0)


func visit(key: String) -> void:
	var s = world.sectors
	player.global_position = s.location(key,[0,2,0])
	world.refresh(player.global_position)
	world.director.update(player.global_position,6.)
	for tick in 9000:
		await process_frame
		if not world.cities.busy() and not s.busy():
			break
	var sector = s.loaded.get(key)
	var site = sector.get_node_or_null("District_"+key) if sector else null
	if s.failed or s.busy() or world.cities.busy() or site==null or not site.done:
		print("Missing district ",key)
		failed += 1
		return
	for i in 5:
		await physics_frame
	var budget := [0,0,0]
	var roles := {}
	var sources := {}
	for role in site.batches:
		var mesh: Mesh = site.meshes[role]
		var feet := contacts(mesh)
		var poses: Array = site.batches[role]
		var batch: MultiMeshInstance3D = site.get_node(role)
		if batch.multimesh.mesh!=mesh or batch.multimesh.instance_count!=poses.size():
			print("Batch mismatch ",role)
			failed += 1
		for pose: Transform3D in poses:
			var gap := -1.
			if role not in BRACKETED:
				gap = clearance(site,pose,feet)
				if gap>.045:
					print("UNSUPPORTED ",role," ",pose.origin," gap=",gap)
					failed += 1
			record(key,role,site.global_transform*pose,gap,budget)
		roles[role] = poses.size()
		sources[index[role].ls_tag] = true
		budget[2] += mesh.get_surface_count()
	for part in sector.get_children():
		var path: String = part.get_meta("resolved_path","")
		if path.begins_with(KIT) and path.ends_with(".glb"):
			var role := path.get_file().get_basename()
			if part.get_meta("ls_tag","")!=index[role].ls_tag or part.get_meta("placeholder_pending"):
				failed += 1
			var model: MeshInstance3D = part.find_children("*","MeshInstance3D",true,false).back()
			var gap := clearance(site,site.global_transform.affine_inverse()*part.global_transform,contacts(model.mesh))
			if gap>.045:
				print("UNSUPPORTED recovery ",role," gap=",gap)
				failed += 1
			record(key,role,part.global_transform,gap,budget)
			roles[role] = roles.get(role,0)+1
			sources[index[role].ls_tag] = true
			budget[2] += model.mesh.get_surface_count()
	print("PLACED ",key," sources=",sources.size()," selections=",roles.size(),
		" glbs=",budget[0]," full_detail_triangles=",budget[1]," batch_surfaces=",budget[2],
		" peak_step_us=",s.peak_us," stage=",s.peak_stage)
	print("COUNTS ",JSON.stringify(roles))


func record(key: String, role: String, pose: Transform3D, gap: float, budget: Array) -> void:
	var entry: Dictionary = index[role]
	budget[0] += 1
	budget[1] += int(entry.triangles)
	total += 1
	if ledger:
		ledger.store_csv_line([key,role,entry.ls_tag,str(int(entry.spec[1])),str(pose.origin.x),
			str(pose.origin.y),str(pose.origin.z),str(rad_to_deg(pose.basis.get_euler().y)),
			"bracket" if gap<0 else str(gap),str(int(entry.triangles))])
	if entry.texture_edge>2048 or entry.triangles<=0:
		failed += 1


func contacts(mesh: Mesh) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var seen := {}
	for i in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			if v.y>.012:
				continue
			var cell := v.snapped(Vector3.ONE*.12)
			if not seen.has(cell):
				seen[cell] = true
				points.append(v)
	return points


func clearance(site, pose: Transform3D, feet: Array[Vector3]) -> float:
	var best := INF
	for v in feet:
		var foot := pose*v
		var p: Vector3 = site.to_global(foot)
		var at: Vector3 = p-Vector3.UP*.017
		var hit := rays.intersect_ray(PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*25.))
		var level: float = site.ground(foot.x,foot.z)
		if hit:
			level = maxf(level,hit.position.y)
		# A low point on a plate can already be inside its support.
		if rays.intersect_point(point_query(at),1).size():
			return 0.
		best = minf(best,maxf(0.,p.y-level))
		if best<.018:
			break
	return best


func point_query(at: Vector3) -> PhysicsPointQueryParameters3D:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	return q
