extends SceneTree

# Focused real-corridor visit. Use a fresh XDG_DATA_HOME and --fixed-fps 60.
# Add -- --expect-houses in the exact private installation. The public run
# checks original terrain, city streaming and the absence of new colliders.
# --expect-houses --capture-houses requires a real display and writes only
# to the fresh user profile. Missing architecture never produces a capture.
# --probe-streets additionally tests the real decks against the public
# terrain in isolation, without registering a district or creating houses.
# --expect-houses probes foundation contacts and standing entrances. Add
# --require-openings to fail on a closed or inaccessible cabin doorway.
const Plan = preload("res://world/north/suburbs/plan.gd")
const Houses = preload("res://world/north/suburbs/houses.gd")
const Provider = preload("res://world/north/suburbs/provider.gd")
const Lanes = preload("res://world/north/suburbs/lanes.gd")
var required := "--expect-houses" in OS.get_cmdline_user_args()
var captures := "--capture-houses" in OS.get_cmdline_user_args()
var probe := "--probe-streets" in OS.get_cmdline_user_args()
var eye: Camera3D
var captured := {}
var game
var world
var contacts := 0
var deck_contacts := 0
var terrain_nodes := 0
var mounted := false
var seen := {}
var witness := preload("res://tests/north_suburbs_witness.gd").new()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var home := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if home.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(home+"/"):
		printerr("Use an isolated XDG_DATA_HOME")
		quit(1)
		return
	if captures and (not required or DisplayServer.get_name()=="headless"):
		printerr("NORTH_SUBURBS_VISIT private architecture and display required")
		quit(1)
		return
	if "--require-openings" in OS.get_cmdline_user_args() and not required:
		printerr("Entrance qualification requires --expect-houses")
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
	if captures:
		eye = Camera3D.new()
		scene.add_child(eye)
		eye.far = 1500.
		eye.make_current()
		game.player.hide()
		for layer in scene.find_children("*","CanvasLayer",true,false):
			layer.hide()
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
	var ok := all_released() and seen.size()==(100 if mounted else 0)
	if mounted or probe:
		ok = ok and witness.joins==36 and witness.seams>0 and witness.walks==140
		print("NORTH_STREETS joins=",witness.joins," side/seam contacts=",witness.seams," worst step=",witness.worst_step)
		print("NORTH_WALKS capsule approaches=",witness.walks)
	if mounted:
		ok = ok and witness.sampled>=140 and contacts==140
		print("NORTH_FOUNDATIONS sampled=",witness.sampled," signed gap range=",witness.gaps,
			" clear cabin openings including return=",witness.openings,"/42")
	ok = ok and world.find_children("NorthResidential","Marker3D",true,false).is_empty()
	ok = ok and (not captures or captured.size()==3)
	print("NORTH_SUBURBS_VISIT ", "PASS" if ok else "FAIL"," mounted=",mounted,
		" distinct homes=",seen.size()," house contacts=",contacts," terrain checks=",terrain_nodes,
		" deck contacts=",deck_contacts)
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
	world.terrain.collision_target = game.player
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
	if mounted or probe:
		if not await check_streets(group,district,cache):
			return false
	if captures and not captured.has(id):
		if not await photograph(id,centre,h.y):
			return false
		captured[id] = true
	print("NORTH_VISIT ",id," chunk=",cell," city=",world.cities.totals[district.city],
		" mounted=",mounted," canonical lots unchanged")
	return true


func check_streets(group: Node3D, district: Dictionary, cache: Dictionary) -> bool:
	var road: StaticBody3D
	if group:
		road = group.get_node("LocalStreets")
	else:
		road = Lanes.new().build(world.relief,district)
		root.add_child(road)
		await physics_frame
		await physics_frame
	var ok := true
	for route in district.paths:
		var steps := ceili(route.start.distance_to(route.end))
		for i in steps:
			var p: Vector2 = route.start.lerp(route.end,(i+.5)/steps)
			var ground := Plan.heights(world.relief,p,cache)
			var point := Vector3(p.x,maxf(ground.x,ground.y)+Lanes.LIFT,p.y)
			var hit := ray(point)
			if hit.get("collider")!=road or absf(hit.position.y-point.y)>.003:
				printerr("Street obstruction ",district.id," ",route.kind," at ",p," ",hit.get("collider"))
				ok = false
				break
			deck_contacts += 1
		if not ok:
			break
	if ok:
		ok = witness.streets(world,district,road,ray,cache)
	if ok:
		ok = witness.frontage(game,district,road,group,cache)
	if not group:
		road.free()
		await physics_frame
	return ok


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
	if not witness.foundation(game,body,view.multimesh.mesh):
		return false
	for x in [-2.,0.,2.]:
		for z in [-3.,0.,3.]:
			if ray(expected*Vector3(x,0,z)).get("collider")==body:
				contacts += 1
				seen[lot.instance_id] = true
				return true
	return false


# Keep the game lighting and terrain. Check an oblique view of every lot,
# then look along the carriageway from the entrance at pedestrian height.
func photograph(id: String, centre: Vector2, level: float) -> bool:
	var layout: Dictionary = Plan.BLOCKS[id]
	var base := Vector3(centre.x,level,centre.y)
	var reach := 86. if id=="waco" else 126.
	var overview := base+Vector3(reach*.17,reach*.81,reach*.72)
	if not await frame(id+"_loop",overview,base,52.):
		return false
	var side: Vector2 = layout.entry
	var start := centre+side*Vector2(layout.bend-3.,layout.street)
	var look := start-Vector2(side.x*25.,side.y*7.)
	var a := Plan.heights(world.relief,start,{})
	var b := Plan.heights(world.relief,look,{})
	return await frame(id+"_frontage",Vector3(start.x,maxf(a.x,a.y)+1.68,start.y),
		Vector3(look.x,maxf(b.x,b.y)+1.5,look.y),64.)


func frame(label: String, at: Vector3, target: Vector3, fov: float) -> bool:
	eye.global_position = at
	eye.look_at(target)
	eye.fov = fov
	eye.reset_physics_interpolation()
	for tick in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if not picture or picture.is_empty():
		return false
	var output := "user://north_"+label+".png"
	if FileAccess.file_exists(output):
		return false
	return picture.save_png(output)==OK
