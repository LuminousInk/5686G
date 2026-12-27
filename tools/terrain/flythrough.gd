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


func ready_scene(focus := Vector3.INF) -> bool:
	camera.stage(focus)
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


# Use the title screen's G key camera markers for a pack-on / pack-off shoot.
func collection(args: PackedStringArray) -> bool:
	var guide := preload("res://ui/survey_flight.gd").new()
	guide.camera = camera
	guide.world = world
	camera.select(world,"road")
	var marked: Dictionary = {}
	var indices: Array[int] = []
	for arg: String in args.slice(1):
		if arg.is_valid_int() and int(arg)>0 and int(arg)<=guide.SIGHTS.size():
			indices.append(int(arg)-1)
	for i: int in guide.SIGHTS.size():
		if indices and i not in indices:
			continue
		var key := "spot%02d"%(i+1)
		var path := output.path_join(key+"-0000.png")
		var target := guide.compose(i)
		var eye := camera.position
		marked[key] = {"name":guide.destination,"region":"Local collection","fov":camera.fov,
			"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z]}
		if resume and FileAccess.file_exists(path):
			continue
		print("Stream ",guide.destination," ",eye)
		if not await ready_scene(eye):
			return false
		for _warmup in 6:
			await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(path)!=OK:
			push_error("Cannot write "+path)
			return false
		print("Saved ",path)
		await process_frame
	var meta := FileAccess.open(output.path_join("cameras.json"),FileAccess.WRITE)
	if not meta:
		return false
	meta.store_line(JSON.stringify(marked,"  ",false))
	meta.close()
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
	game.player.hide()
	game.armory.view.hide()
	world = game.corridor
	zone.add_child(camera)
	if not scout:
		zone.garden.apply_quality(false)
	await process_frame
	if "models" in args:
		if not await collection(args):
			await process_frame
			quit(1)
			return
		keys.clear()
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
