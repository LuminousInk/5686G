extends SceneTree

# Exact atlas cameras shared by the clean and mounted builds. The camera
# doesn't create scenery, override lights, change time or disable fog.
var folder := OS.get_environment("QA_DIR")
var suite := OS.get_environment("NORTH_VIEWS")
var selected := OS.get_environment("WORLD_VIEW").split(",",false)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		push_error("Forward+ display required")
		quit(1)
		return
	var base: String = get_script().resource_path.get_base_dir()
	var loader = load(base.get_base_dir().path_join("capture_load.gd"))
	if suite.is_empty():
		suite = base.path_join("views.json")
	var views = JSON.parse_string(FileAccess.get_file_as_string(suite))
	if not views is Dictionary or folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("Set QA_DIR and supply a dictionary of camera views")
		quit(1)
		return
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	scene.garden.apply_quality(OS.get_environment("CITY_PRINT")!="1")
	var game = scene.get_node("Game")
	var world = game.corridor
	world.set_physics_process(false)
	game.hud.hide()
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	for n in game.player.get_children():
		if n.get_script()==preload("res://gameplay/player_input.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	scene.get_node("Player/Eyes/WeaponView").hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var total := 0
	var warm := maxi(6,OS.get_environment("NORTH_WARM").to_int())
	for key: String in views:
		if selected.size() and key not in selected:
			continue
		var row: Array = views[key]
		camera.position = location(world,row,0)
		camera.fov = row[6]
		camera.look_at(location(world,row,3))
		game.player.position = camera.position
		world.refresh(camera.position)
		world.director.update(camera.position,5)
		root.disable_3d = true
		RenderingServer.render_loop_enabled = false
		var settled: bool = loader.settle(world)
		if settled:
			settled = await wait_for_sites()
		root.disable_3d = false
		RenderingServer.render_loop_enabled = true
		if not settled or world.sectors.failed or world.sectors.busy() or world.cities.busy():
			push_error("Unsettled area "+key)
			quit(1)
			return
		print("Settling ", key, " in cell ",world.cell," at ",Time.get_ticks_msec())
		for i in warm:
			await process_frame
		await RenderingServer.frame_post_draw
		if not camera.current or not record(key,camera,row,world):
			push_error("Camera or capture failed "+key)
			quit(1)
			return
		total+=1
	await process_frame
	print("Captured ",total," real corridor views")
	quit(0 if total>0 and (not selected.size() or selected.size()==total) else 1)


func location(world, values: Array, i: int) -> Vector3:
	var x: float = values[i]
	var z: float = -values[i+1]
	# Interior floors and the crest have fixed elevations. Holding these
	# cameras in atlas space makes a cut or fill directly comparable.
	var ground: float = 0. if values.size()>7 and values[7]=="absolute" else world.relief.grade(x,z)
	return world.position+Vector3(x,ground+values[i+2],z)


func record(key: String, camera: Camera3D, row: Array, world) -> bool:
	var frame := root.get_texture().get_image()
	if not frame or frame.is_empty() or frame.get_width()<640:
		return false
	var path := folder.path_join(key+".png")
	if frame.save_png(path)!=OK:
		return false
	frame.resize(32,18,Image.INTERPOLATE_LANCZOS)
	var energy := 0.
	for y in 18:
		for x in 32:
			energy += frame.get_pixel(x,y).get_luminance()
	var metrics := {
		"view":key, "shot":row, "from":str(camera.global_position),
		"placements":get_nodes_in_group("north_placements").size(), "cells":world.chunks.keys(), "image_sha256":FileAccess.get_sha256(path),
		"renderer":RenderingServer.get_current_rendering_method(),
		"device":RenderingServer.get_video_adapter_name(),
		"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"mean":energy/576.
	}
	var forest = get_first_node_in_group("eden_canopy")
	if forest and forest.ready_to_visit:
		metrics["trees"] = forest.stand.ids.size()
		metrics["drawn_trees"] = forest.crowns.displayed
		metrics["tree_faces"] = forest.crowns.triangles
		metrics["replaced_banyans"] = forest.trunks.swapped
	var works = get_first_node_in_group("eden_works")
	if works:
		metrics["waterworks"] = works.count
	var file := FileAccess.open(folder.path_join(key+".json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics))
	print(key," draw ",metrics.draw_calls," prim ",metrics.primitives," mean ",snappedf(metrics.mean,.001))
	return energy>5.76 and energy<518.4

# Let queued streaming use the ordinary frame budget before sampling.
func wait_for_sites() -> bool:
	for tick in 2400:
		var ready := true
		if tick%12==0 and OS.get_environment("PROFILE_SITES")=="1":
			var status := ""
			for area in get_nodes_in_group("eden_canopy"):
				status += " trees "+str(area.sources.size())+" "+str(area.loading)
			for area in get_nodes_in_group("eden_works"):
				status += " works "+str(area.sources.size())+" "+str(area.pending)
			print("Waiting for sites at ",Time.get_ticks_msec()," tick ",tick,status)
		for grove in get_nodes_in_group("eden_canopy"):
			if grove.failed:
				return false
			if not grove.ready_to_visit:
				ready = false
		for works in get_nodes_in_group("eden_works"):
			if works.failed:
				return false
			if not works.finished:
				ready = false
		for node in get_nodes_in_group("north_sites"):
			if node.failed:
				return false
			if not node.waiting.is_empty() or not node.is_inside_tree() or node.is_queued_for_deletion():
				ready = false
		if ready:
			return true
		OS.delay_msec(1)
		await process_frame
	return false
