extends SceneTree

# The script also runs against the previous project. World-space positions
# come from the revised camera paths, never the old ground beneath a camera.
var game
var world
var camera := Camera3D.new()
var legacy := false


func _initialize() -> void:
	record.call_deferred()


func xyz(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])


func capture(path: String, shot: Dictionary) -> bool:
	root.disable_3d = true
	camera.position = xyz(shot.eye)
	camera.fov = shot.fov
	camera.look_at(xyz(shot.target))
	print("Stream ",shot.name," ",camera.position)
	var focus := xyz(shot.focus)
	game.player.position = focus
	camera.make_current()
	if legacy:
		world.refresh(focus)
		world.director.update(focus,4.)
	else:
		world.refresh(focus,true)
		world.director.update(focus,4.,true)
	var limit := Time.get_ticks_msec()+120000
	while world.cities.busy() or not world.sectors.jobs.is_empty() or not world.sectors.building.is_empty() or world.sectors.pending!=null or (not legacy and not world.uplands.queue.is_empty()):
		if Time.get_ticks_msec()>limit:
			push_error("Timed out streaming "+str(focus))
			return false
		for i in 100:
			if not legacy and world.uplands.queue:
				world.uplands._process(1./24.)
			world.sectors._process(1./24.)
			world.cities._process(1./24.)
		await process_frame
	await process_frame
	world.terrain.set_camera(camera)
	world.terrain.process_mode = Node.PROCESS_MODE_ALWAYS
	world.terrain.set_clipmap_target(camera)
	world.terrain.snap()
	camera.reset_physics_interpolation()
	root.disable_3d = false
	for warmup in 10:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ok := image.save_png(path)==OK
	print("Saved ",path," ",ok)
	await process_frame
	return ok


func record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2:
		push_error("Pass cameras.json and an output directory after --")
		quit(2)
		return
	var views: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var output := args[1]
	legacy = "legacy" in args
	var keys: Array = []
	for key in args.slice(2):
		if key in views:
			keys.append(key)
	if not keys:
		keys = views.keys()
	DirAccess.make_dir_recursive_absolute(output)
	GameShell.greeted = true
	root.content_scale_size = root.size
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	current_scene = zone
	game = zone.get_node("Game")
	paused = true
	game.hud.hide()
	game.armory.view.hide()
	game.player.hide()
	world = game.corridor
	camera.far = 5500.
	zone.add_child(camera)
	zone.garden.apply_quality(false)
	await process_frame
	for key in keys:
		var path := output.path_join(key+"-0000.png")
		if "resume" in args and FileAccess.file_exists(path):
			continue
		if not await capture(path,views[key]):
			quit(1)
			return
	root.disable_3d = true
	zone.queue_free()
	await process_frame
	quit()
