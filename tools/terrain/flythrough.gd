extends SceneTree

# Run in a fresh process against main.tscn. Play the title-screen camera
# path at a fixed rate, waiting for each real sector to stream before capture.
const Flight = preload("res://world/flight_path.gd")
var camera := Flight.new()
var game
var world
var zone
var output: String
var scout := false
var resume := false


func _initialize() -> void:
	record.call_deferred()


func ready_scene() -> bool:
	camera.stage()
	var limit := Time.get_ticks_msec()+120000
	while camera.busy():
		if Time.get_ticks_msec()>limit:
			push_error("Timed out streaming "+str(camera.position))
			return false
		for j in 100:
			camera.pump()
		await process_frame
	await process_frame
	camera.reveal()
	return true


func capture(key: String) -> bool:
	camera.select(world,key)
	var shot: Array = camera.shot
	var count: int = 3 if scout else shot[1]
	var begin := 0
	var prefix := output.path_join(key+"-%04d.png")
	while resume and begin<count and FileAccess.file_exists(prefix%begin):
		begin += 1
	if begin==count:
		return true
	camera.frame(float(begin)/(count-1))
	print("Stream ",shot[0]," ",camera.position," ",Time.get_ticks_msec())
	if not await ready_scene():
		return false
	var clearance := INF
	for i in range(begin,count):
		var t := float(i)/(count-1)
		camera.frame(t)
		var p := camera.position
		clearance = minf(clearance,p.y-world.relief.grade(p.x-world.position.x,p.z-world.position.z))
		if scout or i==begin:
			world.terrain.snap()
			for warmup in (3 if scout else 9):
				await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(prefix%i)!=OK:
			push_error("Cannot write "+prefix%i)
			return false
		if i%8==0 or scout or i==count-1:
			print(key," ",i+1,"/",count,"  ",p,"  ",Time.get_ticks_msec())
	print("Minimum terrain clearance ",clearance)
	return true


func record() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Supply an absolute output directory after --")
		quit(2)
		return
	output = args[0]
	scout = "scout" in args
	resume = "resume" in args
	DirAccess.make_dir_recursive_absolute(output)
	var keys: Array = []
	for key in args:
		if Flight.SHOTS.has(key):
			keys.append(key)
	if not keys:
		keys = Flight.SHOTS.keys()
	GameShell.greeted = true
	root.content_scale_size = root.size
	root.disable_3d = true
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	current_scene = zone
	game = zone.get_node("Game")
	paused = true
	game.hud.hide()
	game.armory.view.hide()
	world = game.corridor
	zone.add_child(camera)
	if not scout:
		zone.garden.apply_quality(false)
	await process_frame
	for key in keys:
		if not await capture(key):
			await process_frame
			quit(1)
			return
	# The final PNG is read during frame_post_draw. Leave the rendering
	# callback before the scene tree disposes of the streamed resources.
	await process_frame
	root.disable_3d = true
	zone.queue_free()
	await process_frame
	quit()
