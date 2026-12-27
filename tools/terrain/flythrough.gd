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
		if i==begin and begin:
			camera.scenery(float(begin)/Flight.FPS)
		elif i!=begin:
			camera.scenery(1./Flight.FPS)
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
	var motion := "reel" in args
	var indices: Array[int] = []
	for arg: String in args.slice(1):
		if arg.is_valid_int() and int(arg)>0 and int(arg)<=guide.SIGHTS.size():
			indices.append(int(arg)-1)
	for i: int in guide.SIGHTS.size():
		if indices and i not in indices:
			continue
		var key := "spot%02d"%(i+1)
		var count: int = (3 if scout else guide.PASS_FRAMES) if motion else 1
		var prefix := output.path_join(key+"-%04d.png")
		guide.selected = i
		var target := guide.compose(i)
		var eye := camera.position
		marked[key] = {"name":guide.destination,"region":"Local collection","fov":camera.fov,
			"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z]}
		var begin := 0
		while resume and begin<count and FileAccess.file_exists(prefix%begin):
			begin += 1
		if begin==count:
			continue
		print("Stream ",guide.destination," ",eye)
		if motion:
			guide.track(float(begin)/(count-1))
		if not await ready_scene(eye):
			return false
		if begin:
			camera.scenery(float(begin)/Flight.FPS)
		for frame in range(begin,count):
			if motion:
				guide.track(float(frame)/(count-1))
				if frame>begin:
					camera.scenery(1./Flight.FPS)
			if frame==begin or scout:
				for _warmup in (3 if scout else 6):
					await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(prefix%frame)!=OK:
				push_error("Cannot write "+prefix%frame)
				return false
			if frame%12==0 or frame+1==count:
				print("Saved ",prefix%frame)
		await process_frame
	var meta := FileAccess.open(output.path_join("cameras.json"),FileAccess.WRITE)
	if not meta:
		return false
	meta.store_line(JSON.stringify(marked,"  ",false))
	meta.close()
	return true


# Photograph each nominated placement, keeping each district together so a
# rack or outpost can be photographed before the next one streams. Headless
# mode writes the field index and measured pivots without requesting images.
func catalogue(args: PackedStringArray) -> bool:
	var guide := preload("res://ui/survey_flight.gd").new()
	guide.camera = camera
	guide.world = world
	var lens = guide.lens
	var district := ""
	var include: Array[int] = []
	var manifest: Dictionary = {}
	var missing: Array[int] = []
	var headless := DisplayServer.get_name()=="headless"
	for value: String in args.slice(1):
		if value.is_valid_int():
			include.append(int(value)-1)
	camera.select(world,"road")
	for region: String in lens.NAMES:
		for slot: int in lens.ROWS.size():
			if not include.is_empty() and slot not in include:
				continue
			if lens.ROWS[slot][0]!=region or not guide.Stock.available(slot):
				continue
			var key := "field%02d"%(slot+1)
			var path := output.path_join(key+".png")
			if resume and FileAccess.file_exists(path):
				continue
			lens.begin(guide,slot)
			if region!=district:
				district = region
				print("Arrive ",region)
				if not await ready_scene(camera.position):
					return false
			if not lens.frame(guide):
				missing.append(slot+1)
				print("Absent ",slot+1," at ",region)
				continue
			var pos := camera.position
			var target: Vector3 = guide.subject
			var size: Vector3 = lens.nearest(self).get_meta("model_bounds")
			manifest[key] = {"location":lens.place(slot),"title":lens.title(slot),
				"eye":[pos.x,pos.y,pos.z],"aim":[target.x,target.y,target.z],"fov":camera.fov,
				"size":[size.x,size.y,size.z]}
			print("Located ",key," ",target,"  ",size)
			if not headless:
				camera.reset_physics_interpolation()
				world.terrain.snap()
				for frame in (3 if scout else 5):
					await RenderingServer.frame_post_draw
				if root.get_texture().get_image().save_png(path)!=OK:
					push_error("Cannot write "+path)
					return false
				await process_frame
	var meta := FileAccess.open(output.path_join("field.json"),FileAccess.WRITE)
	if not meta:
		return false
	meta.store_line(JSON.stringify(manifest,"  "))
	meta.close()
	print("Indexed ",manifest.size(),"    Absent ",missing)
	return missing.is_empty() and (resume or not manifest.is_empty())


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
		var done: bool
		if "index" in args:
			done = await catalogue(args)
		else:
			done = await collection(args)
		if not done:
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
