extends SceneTree

# Silent visual references, using only the real level and the game's camera.
# godot --path src --resolution 1280x720 --fixed-fps 24 --audio-driver Dummy \
#   --script /absolute/path/location_reel.gd -- cameras.json /private/frames [scout] [ids...]
const Flight = preload("res://world/flight_path.gd")
const FRAMES := 96
var eye := Flight.new()
var session
var world
var scout := false
var directory := ""


func _initialize() -> void:
	run.call_deferred()


func point(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])


func stage(data: Dictionary) -> bool:
	eye.marks.clear()
	for row: Array in data.marks:
		eye.marks.append(point(row))
	eye.shot = [data.title,FRAMES,data.fov]
	eye.frame(0.)
	eye.stage(point(data.focus))
	var timeout := Time.get_ticks_msec()+300000
	while eye.busy():
		if Time.get_ticks_msec()>timeout:
			push_error("Sector incomplete at "+str(eye.position))
			return false
		for step in 100:
			eye.pump()
		await process_frame
	await process_frame
	eye.reveal()
	# Settle camera exposure, texture uploads and interpolation on the viewer.
	for i in 4:
		await RenderingServer.frame_post_draw
	return true


func capture(key: String,data: Dictionary) -> bool:
	var start := 0
	var name_format := directory.path_join(key+"-%04d.png")
	var indices := [0,FRAMES/2,FRAMES-1] if scout else range(FRAMES)
	while start<indices.size() and FileAccess.file_exists(name_format%indices[start]):
		start += 1
	if start==indices.size():
		return true
	print("Loading ",key,"  ",Time.get_ticks_msec())
	if not await stage(data):
		return false
	var gap := INF
	var old := 0
	for i: int in indices.slice(start):
		var t := float(i)/(FRAMES-1)
		eye.frame(t)
		eye.scenery(float(i-old)/Flight.FPS)
		old = i
		var p: Vector3 = eye.global_position-world.global_position
		gap = minf(gap,p.y-world.relief.grade(p.x,p.z))
		if scout or i==indices[start]:
			world.terrain.snap()
			eye.reset_physics_interpolation()
			await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var dest := name_format%i
		var tmp := dest+".writing.png"
		if root.get_texture().get_image().save_png(tmp)!=OK or DirAccess.rename_absolute(tmp,dest)!=OK:
			push_error("Cannot write "+dest)
			return false
		if scout or i%24==0 or i==FRAMES-1:
			print(key," ",i+1,"/",FRAMES,"  ",Time.get_ticks_msec())
	print("Ground clearance ",gap)
	root.disable_3d = true
	await process_frame
	return true


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2 or not args[1].is_absolute_path():
		push_error("Pass the camera file and a private absolute output directory after --")
		quit(2)
		return
	directory = args[1]
	DirAccess.make_dir_recursive_absolute(directory)
	scout = "scout" in args
	var shots: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var chosen: Array = []
	for key in args.slice(2):
		if shots.has(key):
			chosen.append(key)
		elif key!="scout":
			push_error("Unknown camera "+key)
			quit(2)
			return
	if chosen.is_empty():
		chosen = shots.keys()
	GameShell.greeted = true
	root.content_scale_size = root.size
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	current_scene = zone
	session = zone.get_node("Game")
	paused = true
	session.hud.hide()
	session.player.hide()
	session.armory.view.hide()
	world = session.corridor
	zone.add_child(eye)
	eye.world = world
	eye.far = 5500.
	eye.set_cull_mask_value(Flight.GUIDE_LAYER,false)
	zone.garden.apply_quality(false)
	await process_frame
	for key in chosen:
		if not await capture(key,shots[key]):
			quit(1)
			return
	print("References ready")
	quit()
