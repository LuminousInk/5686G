extends SceneTree

# Focused real-corridor visit. Use a fresh XDG_DATA_HOME and --fixed-fps 60.
# Add -- --expect-houses in the exact private installation. The public run
# checks original terrain, city streaming and the complete absence of ghosts.
const Plan = preload("res://world/north/suburbs/plan.gd")
const Houses = preload("res://world/north/suburbs/houses.gd")
const Provider = preload("res://world/north/suburbs/provider.gd")
var required := "--expect-houses" in OS.get_cmdline_user_args()
var game
var world
var contacts := 0
var terrain_nodes := 0
var mounted := false
var seen := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var home := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/"):
		printerr("Use an isolated XDG_DATA_HOME")
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	game = scene.get_node("Game")
	world = game.corridor
	world.set_physics_process(false)
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	var before: int = world.resolver.sequence
	mounted = Provider.install(world)
	if mounted!=required or Provider.install(world)!=mounted or before!=world.resolver.sequence:
		printerr("NORTH_SUBURBS_VISIT unexpected role availability or registration, mounted=",mounted)
		quit(1)
		return
	for id in ["fort_worth","dallas","waco","fort_worth"]:
		if not await visit(id):
			printerr("NORTH_SUBURBS_VISIT_FAIL ",id)
			quit(1)
			return
	# Depart after a return visit. No district body should survive the last section.
	game.player.position = Vector3(126,1,80)
	world.refresh(game.player.position)
	for i in 5:
		await physics_frame
	var ok: bool = all_released() and world.find_children("NorthResidential","Marker3D",true,false).is_empty() and seen.size()==(100 if mounted else 0)
	print("NORTH_SUBURBS_VISIT ", "PASS" if ok else "FAIL"," mounted=",mounted,
		" distinct homes=",seen.size()," house contacts=",contacts," terrain checks=",terrain_nodes)
	quit(int(not ok))


func all_released() -> bool:
	for section in world.chunks.values():
		if section.has_node(NodePath(Provider.ROOT)):
			return false
	return true


func visit(id: String) -> bool:
	var district := Plan.layout(id)
	var centre: Vector2 = Plan.BLOCKS[id].centre
	var h := Plan.heights(world.relief,centre,{})
	game.player.position = Vector3(centre.x,h.y+1.,centre.y)
	world.refresh(game.player.position)
	for tick in 2400:
		await process_frame
		if world.sectors.failed:
			return false
		if tick>4 and not world.sectors.busy() and not world.cities.busy():
			break
	for tick in 3:
		await physics_frame
	if world.sectors.busy() or world.cities.busy() or not world.cities.active.has(district.city):
		return false
	if world.cities.totals[district.city]!=(2780 if district.city=="dfw" else 700):
		return false
	var cell := floori((world.position.z-centre.y)/world.plan.chunk)
	if not world.chunks.has(cell):
		return false
	var group: Node3D = world.chunks[cell].get_node_or_null(NodePath(Provider.ROOT))
	if mounted!=(group!=null) or (not mounted and not all_released()):
		return false
	if mounted and (group.get_meta("district")!=id or group.get_child_count()!=district.lots.size()+3):
		return false
	var cache := {}
	for lot in district.lots:
		for x in [-4.,4.]:
			for z in [-5.,5.]:
				var p: Vector2 = lot.xz+Vector2(x,z)
				var lattice := (p/8.).floor()*8.
				var terrain_y: float = world.terrain.data.get_height(Vector3(lattice.x,0,lattice.y))
				if not is_finite(terrain_y) or absf(terrain_y-Plan.heights(world.relief,lattice,cache).x)>.002:
					return false
				terrain_nodes += 1
		if mounted and not inspect(group,lot,cache):
			printerr("Failed at ",lot.instance_id)
			return false
	if mounted:
		var road := group.get_node("LocalStreets")
		for route in district.paths:
			var p: Vector2 = route.start.lerp(route.end,.5)
			var ground := Plan.heights(world.relief,p,cache)
			var point := Vector3(p.x,maxf(ground.x,ground.y),p.y)
			if ray(point).get("collider")!=road:
				return false
	print("NORTH_VISIT ",id," chunk=",cell," city=",world.cities.totals[district.city],
		" mounted=",mounted," canonical lots unchanged")
	return true


func ray(p: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*7.,p-Vector3.UP)
	query.exclude = [game.player.get_rid(),game.car.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(query)


func inspect(group: Node3D, lot: Dictionary, cache: Dictionary) -> bool:
	var body := group.get_node_or_null(NodePath(lot.instance_id)) as StaticBody3D
	var role: Dictionary = Houses.MODELS[lot.ls_tag]
	if not body or body.get_meta("ls_tag")!=lot.ls_tag or body.get_meta("source_sha256")!=role.sha256:
		return false
	var expected: Transform3D = Plan.support(world.relief,lot,cache).pose
	if body.global_position.distance_to(expected.origin)>.002 or not body.global_basis.is_equal_approx(expected.basis):
		return false
	var view := group.get_node(NodePath(role.path.get_file().get_basename())) as MultiMeshInstance3D
	var shape := body.get_child(0).shape as ConcavePolygonShape3D
	if not shape or shape.get_faces()!=view.multimesh.mesh.get_faces():
		return false
	var index: int = body.get_meta("batch_index")
	var submitted: Transform3D = view.get_meta("poses")[index]
	if DisplayServer.get_name()!="headless" and not view.multimesh.get_instance_transform(index).is_equal_approx(submitted):
		return false
	if not submitted.is_equal_approx(body.transform):
		return false
	for x in [-2.,0.,2.]:
		for z in [-3.,0.,3.]:
			if ray(expected*Vector3(x,0,z)).get("collider")==body:
				contacts += 1
				seen[lot.instance_id] = true
				return true
	return false
