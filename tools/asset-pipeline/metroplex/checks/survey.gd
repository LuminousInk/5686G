extends SceneTree

# Probe the loaded mesh feet against the terrain or other collision in the
# game. A bare source file, or an entry in a parts list, cannot pass here.
const KIT := "res://archive/metroplex/"
const EXPECTED := {"dealey":217, "stockyards":99}
const PICKUPS := {"dealey_last_coach_radio":"radio", "dealey_union_supper":"beans",
	"stockyards_waybill_phone":"rotary"}
# High-span trusses and wall signs are fixed at their ends or their backs.
const BRACKETED := ["deck","travel","hotelblade","autoparts"]
var travel := preload("arrival.gd").new()
var source_only := OS.get_environment("DFW_SOURCE_ONLY")=="1"
var rays: PhysicsDirectSpaceState3D
var index: Dictionary
var districts: Dictionary
var failed := 0
var total := 0
var ledger: FileAccess


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	print("VERIFY CLUSTERS ",DisplayServer.get_name()," ",RenderingServer.get_video_adapter_name())
	var path: String = get_script().resource_path.get_base_dir().path_join("../districts.json")
	var roster: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var records: Variant = null
	if FileAccess.file_exists(KIT+"index.json"):
		records = JSON.parse_string(FileAccess.get_file_as_string(KIT+"index.json"))
	if not roster is Dictionary or (not source_only and (not records is Dictionary or records.is_empty())):
		print("METROPLEX_HOLD missing district roster or private index")
		quit(1)
		return
	districts = roster
	if records is Dictionary:
		index = records
	if not source_only:
		var layout := travel.generation(index,KIT)
		if layout.is_empty():
			print("METROPLEX_HOLD missing or mixed source generation")
			quit(1)
			return
		# catalog.py verifies signage and exact map bytes. maps.gd checks GPU bindings.
		print("METROPLEX glb_generation=",layout)
	var visited := {}
	for key in OS.get_cmdline_user_args():
		if not EXPECTED.has(key) or not districts.has(key) or visited.has(key):
			print("METROPLEX_HOLD unexpected or duplicate district ",key)
			quit(1)
			return
		visited[key] = true
	if visited.is_empty() or (source_only and FileAccess.file_exists(KIT+"index.json")):
		print("METROPLEX_HOLD select districts and a matching source profile")
		quit(1)
		return
	if not source_only and OS.has_environment("DFW_LEDGER"):
		ledger = FileAccess.open(OS.get_environment("DFW_LEDGER"),FileAccess.WRITE)
		if not ledger:
			quit(1)
			return
		ledger.store_csv_line(["sector","role","asset_tag","node","x","y","z","yaw","gap","triangles"])
	if not await travel.open(self):
		print("METROPLEX_HOLD travel desk unavailable")
		quit(1)
		return
	for key in visited:
		if not await travel.arrive(key):
			print("METROPLEX_HOLD arrival ",key)
			failed += 1
			break
		await visit(key)
	print("SOURCE_ONLY" if source_only else "SURVEY"," errors=",failed," district_instances=",total)
	await travel.host.shutdown()
	quit(1 if failed or (not source_only and total==0) else 0)


func visit(key: String) -> void:
	var world = travel.host.game.corridor
	var s = world.sectors
	rays = world.get_world_3d().direct_space_state
	var sector = s.loaded.get(key)
	var site = sector.get_node_or_null("District_"+key) if sector else null
	if source_only:
		if site or s.forecourts.has(key):
			failed += 1
		return
	if s.failed or s.busy() or world.cities.busy() or site==null or not exact_site(sector,site,key):
		print("Missing district ",key)
		failed += 1
		return
	for i in 5:
		await physics_frame
	if key=="stockyards" and not preload("siding.gd").verify(site):
		failed += 1
	var budget := [0,0,0]
	var roles := {}
	var sources := {}
	for role in site.batches:
		var mesh: Mesh = site.meshes[role]
		var feet := contacts(mesh)
		var poses: Array = site.batches[role]
		check_clusters(site,role,mesh,poses,budget)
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
	for part in sector.get_children():
		var path: String = part.get_meta("resolved_path","")
		if path.begins_with(KIT) and path.ends_with(".glb"):
			var role := path.get_file().get_basename()
			var id: String = part.get_meta("instance_id","")
			if PICKUPS.get(id,"")!=role or not id.begins_with(key+"_") or not site.models.has(role) \
					or roles.has(role) or path!=KIT+role+".glb" or part.get_meta("ls_tag","")!=index[role].ls_tag \
					or part.get_meta("placeholder_pending",true):
				failed += 1
				continue
			var model := pickup_mesh(part,path)
			if model==null or model.mesh!=scene_mesh(site.models[role]):
				failed += 1
				continue
			var gap := clearance(site,site.global_transform.affine_inverse()*part.global_transform,contacts(model.mesh),part)
			if gap>.045:
				print("UNSUPPORTED recovery ",role," gap=",gap)
				failed += 1
			record(key,role,part.global_transform,gap,budget)
			roles[role] = roles.get(role,0)+1
			sources[index[role].ls_tag] = true
			budget[2] += model.mesh.get_surface_count()
	if budget[0]!=EXPECTED[key] or roles.size()!=districts[key].size():
		print("METROPLEX_HOLD ",key," expected=",EXPECTED[key]," actual=",budget[0],
			" missing roles=",districts[key].filter(func(role): return not roles.has(role)))
		failed += 1
	print("PLACED ",key," sources=",sources.size()," selections=",roles.size(),
		" glbs=",budget[0]," full_detail_triangles=",budget[1]," batch_surfaces=",budget[2],
		" peak_step_us=",s.peak_us," stage=",s.peak_stage)
	print("COUNTS ",JSON.stringify(roles))


func exact_site(sector: Node, site, key: String) -> bool:
	# A second instance can be auto-renamed by Godot. Check its source too.
	var path := KIT+key+".tscn"
	var matches := sector.get_children().filter(func(node): return node.scene_file_path==path)
	if matches.size()!=1 or matches[0]!=site or not site.is_visible_in_tree() or site.get("done")!=true \
			or site.area!=key or site.models.size()!=districts[key].size():
		return false
	for role: String in districts[key]:
		var model := site.models.get(role) as PackedScene
		var record: Variant = index.get(role)
		if not model or model.resource_path!=KIT+role+".glb" or not record is Dictionary \
				or not record.get("spec") is Array or record.spec.size()<2 or not record.has("ls_tag") \
				or not record.has("triangles") or not record.has("texture_edge"):
			return false
	for role: String in site.batches:
		if not site.models.has(role) or role in PICKUPS.values() or not site.meshes.get(role) is Mesh \
				or site.meshes[role]!=scene_mesh(site.models[role]) or site.batches[role].is_empty():
			return false
	for child in site.get_children():
		if child.has_meta("source_role") and not site.batches.has(child.get_meta("source_role")):
			return false
	return true


func scene_mesh(scene: PackedScene) -> Mesh:
	# Inspect the already-prefetched mesh instead of instantiating a second scene.
	var state := scene.get_state()
	for node in state.get_node_count():
		if state.get_node_type(node)==&"MeshInstance3D":
			for prop in state.get_node_property_count(node):
				if state.get_node_property_name(node,prop)==&"mesh":
					return state.get_node_property_value(node,prop) as Mesh
	return null


func pickup_mesh(part: Node, path: String) -> MeshInstance3D:
	# The hidden fallback remains on the original body. Only count its actual
	# visible, source-matched replacement, never a second salvage instance.
	var models := part.get_children().filter(func(node): return node.scene_file_path==path)
	if models.size()!=1:
		return null
	var meshes: Array[Node] = models[0].find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=1 or not meshes[0].mesh or not meshes[0].is_visible_in_tree():
		return null
	return meshes[0]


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


# Exclude the probed body's own shapes, including split triangle chunks.
# Start just above its foot. A ray beginning below the feet can pass
# through a thin authored floor and measure the entire storey instead.
func clearance(site, pose: Transform3D, feet: Array[Vector3], pickup = null) -> float:
	var ignore: Array[RID] = []
	if pickup is CollisionObject3D:
		ignore.append(pickup.get_rid())
	for body in site.get_children():
		if body is StaticBody3D:
			for part in body.get_children():
				if part is CollisionShape3D and part.transform.is_equal_approx(pose):
					ignore.append(body.get_rid())
					break
	var best := INF
	for v in feet:
		var foot := pose*v
		var p: Vector3 = site.to_global(foot)
		var at: Vector3 = p+Vector3.UP*.035
		var q := PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*25.)
		q.exclude = ignore
		var hit := rays.intersect_ray(q)
		var level: float = site.ground(foot.x,foot.z)
		if hit:
			level = maxf(level,hit.position.y)
		# A low point on a plate can already be inside its support.
		var overlap := point_query(p-Vector3.UP*.017)
		overlap.exclude = ignore
		if rays.intersect_point(overlap,1).size():
			return 0.
		best = minf(best,maxf(0.,p.y-level))
		if best<.018:
			break
	return best


func point_query(at: Vector3) -> PhysicsPointQueryParameters3D:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	return q


# Test both membership and distance culling. The visible copy of each
# placement must still be in range at a 16 m viewing distance.
func check_clusters(site, role: String, source: Mesh, poses: Array, budget: Array) -> void:
	var pending := poses.duplicate()
	for child in site.get_children():
		if not child.has_meta("source_role") or child.get_meta("source_role")!=role:
			continue
		var data: MultiMesh = child.multimesh if child is MultiMeshInstance3D else null
		if not data or data.mesh!=source or not child.is_visible_in_tree() or data.instance_count==0 \
				or data.visible_instance_count not in [-1,data.instance_count]:
			failed += 1
			continue
		var bounds := AABB()
		for i in data.instance_count:
			var pose := data.get_instance_transform(i)
			if child.has_meta("headless_poses"):
				if DisplayServer.get_name()!="headless":
					failed += 1
				pose = child.get_meta("headless_poses")[i]
			var j := pending.find_custom(func(t): return pose.is_equal_approx(t))
			if j<0:
				print("Extra mesh instance ",role)
				failed += 1
				continue
			pending.remove_at(j)
			var box: AABB = pose*source.get_aabb()
			bounds = bounds.merge(box) if i else box
		var radius := bounds.size.length()*.5
		if radius+16.>child.visibility_range_end-child.visibility_range_end_margin:
			print("Near detail can disappear ",role," radius=",radius)
			failed += 1
		budget[2] += source.get_surface_count()
	if pending:
		print("Missing mesh instances ",role," count=",pending.size())
		failed += 1
