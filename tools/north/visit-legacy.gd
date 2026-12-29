extends SceneTree

# Visit every group in the real streamed corridor. The independent walking
# and driving tests use the player controllers. This one inspects the entire
# installation, including the distant and otherwise unreachable pylons.
const Library = preload("res://world/north/library.gd")
var legacy := "--legacy-north" in OS.get_cmdline_user_args()
var mounted := legacy or "--north" in OS.get_cmdline_user_args()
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
	# This observation-only tool loads only the actual hash-pinned pack or normal fallback.
	if Library.mount()!=mounted or Library.recovery_sites!=(mounted and not legacy):
		printerr("Unexpected pack edition")
		quit(1)
		return
	if plan.size()!=23 or plan[21].id!="trinity" or plan[22].id!="wingstop":
		quit(1)
		return
	if legacy:
		for stop: Dictionary in plan.slice(21):
			if not await absent_recovery(stop):
				quit(1)
				return
		plan = plan.slice(0,21)
	for stop: Dictionary in plan:
		count += stop.items.size()
		for row: Array in stop.items:
			poses[stop.id+"_"+row[0]] = row
	if count!=(113 if legacy else 173) or not await tour(plan):
		quit(1)
		return
	print("PASS north visit, mounted=",mounted," groups=",plan.size()," installed=",
			inspected.size()," peak live=",peak," pack references after travel=",Library.users.size())
	quit(0)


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
		var found := false
		var done := true
		for site in get_nodes_in_group("north_sites"):
			if site.is_queued_for_deletion():
				continue
			if site.failed:
				printerr("Site load failed ",site.name)
				return false
			if site.stop.id==stop.id and site.live:
				found = true
			if not site.waiting.is_empty():
				done = false
		if not mounted:
			return not found and get_nodes_in_group("north_placements").is_empty()
		if found and done:
			return true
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


# A legacy pack must not retain/request or mount a partial new recovery site.
# Existing visit uses this same observation-only position method for every group.
func absent_recovery(stop: Dictionary) -> bool:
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
		for site in get_nodes_in_group("north_sites"):
			if not site.is_queued_for_deletion() and (site.failed or site.stop.id==stop.id):
				return false
		for item in get_nodes_in_group("north_placements"):
			if not item.is_queued_for_deletion() and str(item.get_meta("placement_id","")).begins_with(str(stop.id)+"_"):
				return false
		print("PASS legacy recovery group absent ",stop.id)
		return true
	return false
