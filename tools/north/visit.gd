extends SceneTree

# Visit every group in the real streamed corridor. The independent walking
# and driving tests use the player controllers. This one inspects the entire
# installation, including the distant and otherwise unreachable pylons.
const Library = preload("res://world/north/library.gd")
const Draws = preload("draws.gd")
var mounted := "--north" in OS.get_cmdline_user_args()
var game
var world
var actor
var parts := {}
var sources := {}
var poses := {}
var inspected := {}
var peak := 0
var count := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 18:
		await physics_frame
	game = scene.get_node("Game")
	world = game.corridor
	actor = game.player
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	var base: String = get_script().resource_path.get_base_dir()
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("parts.json")))
	for id: String in book.packs:
		for key: String in book.packs[id].parts:
			sources[key] = id
			parts[key] = book.packs[id].parts[key]
	var plan: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/north/stops.json"))
	for stop: Dictionary in plan:
		count += stop.items.size()
		for row: Array in stop.items:
			poses[stop.id+"_"+row[0]] = row
	if not check_roles(book.packs,plan):
		printerr("North source role mismatch")
		quit(1)
		return
	if not await tour(plan):
		quit(1)
		return
	print("PASS north visit, mounted=",mounted," groups=",plan.size()," installed=",
			inspected.size()," peak live=",peak," pack references after travel=",Library.users.size())
	quit(0)


func check_roles(packs: Dictionary, plan: Array) -> bool:
	# Compare every entry in the shipped index to the extraction recipe.
	var expected := {}
	for id: String in packs:
		expected[id] = {}
		for key: String in packs[id].parts:
			expected[id][key] = int(packs[id].parts[key].node)
			if Library.collision(key)!=packs[id].parts[key].get("collision","surface"):
				return false
	if expected!=Library.NODES or parts.size()!=110 or poses.size()!=233 or count!=233 or plan.size()!=25:
		return false
	# The First Watch kit has the same leaf name but a different identity.
	var kit := load("res://first_watch/kit/case.glb") as PackedScene
	if not kit or Library.matches_part("case",kit) or not Library.has_geometry(kit.get_state(),"none"):
		return false
	if Library.has_geometry(kit.get_state(),"hull") or Library.has_geometry(kit.get_state(),"surface"):
		return false
	var draws := Draws.new()
	if not draws.expect("kit",kit):
		return false
	var kit_meshes: Array = draws.pending.kit.duplicate()
	for mesh: ArrayMesh in kit_meshes:
		if not draws.claim("kit",mesh):
			return false
	if not draws.pending.is_empty() or draws.claim("kit",kit_meshes[0]):
		return false
	if not check_release():
		return false
	var road := {}
	var repeated := 0
	var batches := 0
	for site: Dictionary in plan:
		var sizes := {}
		for row: Array in site.items:
			if not parts.has(row[1]):
				return false
			road[row[1]] = true
			sizes[row[1]] = sizes.get(row[1],0)+1
		for size: int in sizes.values():
			if size>1:
				repeated += size
				batches += 1
	if road.size()!=95 or repeated!=78 or batches!=30:
		return false
	var works := {}
	var plan_eden: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/eden/works.json"))
	for group: Dictionary in plan_eden:
		for row: Array in group.items:
			works[row[1]] = true
	road.merge(works)
	if works.size()!=27 or road.size()!=parts.size() or not road.has_all(parts.keys()):
		return false
	print("PASS recipe 110 exact source nodes, 233 North roles including 78 in 30 repeated batches")
	return true


func check_release() -> bool:
	# An interrupted site owns one handle. Another site owns the other.
	# Exercise bookkeeping in isolation, with no model or scene mounted.
	if not Library.users.is_empty():
		return false
	var site := preload("res://world/north/site.gd").new()
	site.batches = {"owned":[],"other":[]}
	site.retained.append("owned")
	site.waiting.append("owned")
	Library.users["owned"] = {"count":1,"fetched":true}
	Library.users["other"] = {"count":1,"fetched":true}
	site.clear()
	site.release_parts()
	var ok := site.waiting.is_empty() and site.retained.is_empty() and not Library.users.has("owned")
	ok = ok and Library.users.size()==1 and Library.users.get("other",{}).get("count",0)==1
	Library.users.clear()
	site.free()
	return ok


# The collision bodies alone do not prove a visible instance was bound.
# Each submesh must carry the ordered set for its own source and stop.
func audit_visuals(site) -> bool:
	var draws := Draws.new()
	for key: String in site.batches:
		if not draws.expect(key,Library.read(key,false)):
			return false
	for view in site.find_children("*","GeometryInstance3D",true,false):
		var ids: PackedStringArray = view.get_meta("placement_ids",PackedStringArray())
		if ids.is_empty() or not poses.has(ids[0]):
			return false
		var key: String = poses[ids[0]][1]
		if not site.batches.has(key) or view.get_meta("mesh_path","")!=Library.path(key):
			return false
		if view.get_meta("asset_id","")!=sources[key] or view.get_meta("source_node",-1)!=int(parts[key].node):
			return false
		var rows: Array = site.batches[key]
		if ids.size()!=rows.size():
			return false
		for i in ids.size():
			if ids[i]!=site.stop.id+"_"+rows[i][0]:
				return false
		if ids.size()==1:
			if not view is MeshInstance3D or not view.mesh or view.get_parent().get_meta("placement_id","")!=ids[0]:
				return false
		elif not view is MultiMeshInstance3D or not view.multimesh or not view.multimesh.mesh or view.multimesh.instance_count!=ids.size():
			return false
		if not draws.claim(key,view.mesh if ids.size()==1 else view.multimesh.mesh):
			return false
	return draws.pending.is_empty()


func near_stop(stop: Dictionary) -> bool:
	var row: Array = stop.items[0]
	var at := Vector3(row[2],0.,-row[3])
	at.y = world.relief.grade(at.x,at.z)+2.
	actor.position = at+world.position
	world.refresh(actor.position)
	for tick in 2400:
		await process_frame
		if world.sectors.failed:
			return false
		if world.sectors.busy() or tick<8:
			continue
		var found
		var done := true
		for site in get_nodes_in_group("north_sites"):
			if site.is_queued_for_deletion():
				continue
			if site.failed:
				printerr("Site load failed ",site.name)
				return false
			if site.stop.id==stop.id and site.live:
				if found:
					return false
				found = site
			if not site.waiting.is_empty():
				done = false
		if not mounted:
			return not found and get_nodes_in_group("north_placements").is_empty()
		if found and done:
			return Library.inspection_sites and audit_visuals(found)
	printerr("Unsettled ",stop.id)
	return false


func tour(plan: Array) -> bool:
	for stop: Dictionary in plan:
		if not await near_stop(stop):
			printerr("Stream failure at ",stop.id)
			return false
		if not mounted:
			continue
		var items := {}
		for item in get_nodes_in_group("north_placements"):
			if item.is_queued_for_deletion():
				continue
			var id: String = item.get_meta("placement_id")
			if items.has(id) or not poses.has(id) or not audit(item,poses[id]):
				printerr("Invalid north placement ",id)
				return false
			items[id] = true
		for row: Array in stop.items:
			var id: String = stop.id+"_"+row[0]
			if not items.has(id):
				printerr("Missing ",id)
				return false
			inspected[id] = true
		peak = maxi(peak,items.size())
	if mounted and inspected.size()!=count:
		return false
	# Leave the route and ensure both completed and interrupted requests
	# release their scene handles. Return once before the last departure.
	for step in 2:
		actor.position = Vector3.ZERO
		world.refresh(actor.position)
		for i in 10:
			await process_frame
		if not get_nodes_in_group("north_placements").is_empty() or not Library.users.is_empty():
			printerr("Lingering groups ",Library.users.keys())
			return false
		if step==0 and not await near_stop(plan.front()):
			return false
	return true


func audit(body: Node3D, row: Array) -> bool:
	var key: String = row[1]
	if not parts.has(key) or body.get_meta("asset_id")!=sources[key]:
		return false
	if body.get_meta("source_node")!=int(parts[key].node) or body.get_meta("mesh_path")!=Library.path(key):
		return false
	var target := Vector3(row[2],world.relief.grade(row[2],-row[3])+row[5],-row[3])
	if (body.global_position-world.position).distance_to(target)>.002:
		return false
	var up := Vector3(-row[6],1.,row[7]).normalized()
	var basis := Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,deg_to_rad(row[4]))
	if not body.global_basis.is_equal_approx(basis):
		return false
	var hit: String = parts[key].get("collision","surface")
	var shapes := body.find_children("*","CollisionShape3D",false,false)
	if hit!=body.get_meta("collision") or body.get_meta("triangles")<1:
		return false
	if hit=="none":
		return shapes.is_empty() and not body is CollisionObject3D
	if not body is StaticBody3D or shapes.size()!=1 or shapes[0].disabled or not body.collision_layer:
		return false
	if hit=="hull":
		return shapes[0].shape is ConvexPolygonShape3D
	var surface := shapes[0].shape as ConcavePolygonShape3D
	return surface and surface.backface_collision and surface.get_faces().size()==3*int(body.get_meta("triangles"))
