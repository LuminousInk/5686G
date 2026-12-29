extends "../north/walk.gd"

# One relocation to the existing Eden vehicle spawn for this test. Traverse
# the glades, bank and Vault approach on the live character controller.
var grove
var crest := "--crest" in OS.get_cmdline_user_args()


func run() -> void:
	var base: String = get_script().resource_path.get_base_dir()
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("paths.json")))
	var trace := OS.get_environment("NORTH_TRACE")
	if not trace.is_empty():
		report = FileAccess.open(trace,FileAccess.WRITE)
		report.store_line("segment,tick,x,north,height")
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 16:
		await physics_frame
	game = scene.get_node("Game")
	world = game.corridor
	actor = game.player
	for node in actor.get_children():
		if node.get_script()==preload("res://gameplay/player_input.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	actor.position = world.sectors.location("eden",[0,.56,20])
	actor.velocity = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	world.refresh(actor.position)
	for i in 2400:
		await physics_frame
		grove = get_first_node_in_group("eden_canopy")
		var site = get_first_node_in_group("eden_works")
		if grove and grove.ready_to_visit and actor.is_on_floor() and (not site or site.finished):
			break
	if not grove or not grove.ready_to_visit or grove.trunks.swapped!=10:
		printerr("Eden unavailable")
		quit(1)
		return
	var outward: Array = paths.west.slice(0,6)
	outward.append_array(paths.wild)
	outward.append_array(paths.west.slice(9))
	var orchard: Array = paths.water.slice(3,9)
	orchard.append_array(paths.orchard)
	orchard.append_array(paths.water.slice(6))
	var way_back: Array = paths.relay.duplicate()
	way_back.reverse()
	way_back.append_array(paths["return"])
	way_back.append_array([[-1,11],[0,20]])
	var legs := [["west",outward],["spring",orchard]]
	if crest:
		var works = get_first_node_in_group("eden_works")
		if not works or not works.finished:
			printerr("The crest route needs the service bridge")
			quit(1)
			return
		var ascent: Array = paths.west.slice(0,6)
		ascent.append_array(paths.wild.slice(0,11))
		var bank: Array = paths.orchard.slice(0,4)
		bank.reverse()
		bank.append_array(paths.water.slice(8))
		legs = [["ascent",ascent],["crest",paths.crest],["spring",bank]]
	legs.append_array([["vault",paths.relay],["return",way_back]])
	for pair in legs:
		var distance := walked
		if not await follow_path(pair[0],pair[1]):
			quit(1)
			return
		print("Eden ",pair[0]," ",snappedf(walked-distance,.1)," m at ",local_position())
		if pair[0]=="spring":
			var scarlet = world.sectors.loaded.eden.get_node("scarlet_16")
			if scarlet.global_position.distance_to(actor.position)>4.7 or scarlet.get_meta("instance_id")!="eden_scarlet_16":
				printerr("Incorrect end of bank trail")
				quit(1)
				return
	if report:
		report.close()
	print("Eden walked ",snappedf(walked,.1)," m in ",ticks," ticks. Health ",game.hp)
	var returned: bool = local_position().distance_to(Vector2(0,20))<.2
	quit(0 if returned and walked>320. and game.hp==100 else 1)


func local_position() -> Vector2:
	var at: Vector3 = actor.position-world.sectors.loaded.eden.global_position
	return Vector2(at.x,at.z)


func follow_path(key: String, path: Array) -> bool:
	var center: Vector2 = world.sectors.centers.eden
	for i in path.size():
		var next := Vector2(path[i][0],path[i][1])
		if not await travel(key,next+center) or world.sectors.failed:
			printerr("Stopped on ",key," ",i," at ",local_position()," goal ",next," contact ",contacts())
			return false
		if key=="crest" and next.x>=-41 and next.x<=73 and next.y< -46. and absf(actor.position.y-31.17)>.2:
			printerr("Missed the roadway at ",actor.position)
			return false
	return true
