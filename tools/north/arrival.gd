extends "service_drive.gd"

# One approach and one salvage stop. The truck and the player keep their
# own cameras. No transform edits after the initial road test setup.
var folder := OS.get_environment("NORTH_MOVIE")
var recording := false
var first := 0
var frames := 0
var error := false
var actor
var metrics: FileAccess
var high := [0,0,0]
var status := "approach"
var dry := false


func run() -> void:
	dry = DisplayServer.get_name()=="headless"
	if not dry:
		if folder.is_empty() or RenderingServer.get_current_rendering_method()!="forward_plus":
			printerr("Supply an empty NORTH_MOVIE folder on a Forward+ display.")
			quit(1)
			return
		if DirAccess.make_dir_recursive_absolute(folder)!=OK or not DirAccess.get_files_at(folder).is_empty():
			printerr("Movie folder must be empty.")
			quit(1)
			return
		metrics = FileAccess.open(folder.path_join("capture.csv"),FileAccess.WRITE)
		if not metrics:
			printerr("Cannot write movie receipts.")
			quit(1)
			return
		metrics.store_line("frame,tick,state,x,y,z,focus,draws,primitives,device_bytes")
		root.disable_3d = true
		RenderingServer.render_loop_enabled = false
		RenderingServer.frame_post_draw.connect(record)
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 22:
		await physics_frame
	game = scene.get_node("Game")
	world = game.corridor
	car = game.car
	actor = game.player
	for n in actor.get_children():
		if n.get_script()==preload("res://gameplay/player_input.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	wanted["wingstop_starboard"] = Vector2(-1104.852,-12141.645)
	var ok := await arrive()
	recording = false
	if metrics:
		metrics.close()
	print("Route completed=",ok," ticks=",Engine.get_physics_frames()-first," captured=",frames," peak=",high)
	quit(0 if ok and not error and (dry or frames>30) else 1)


func sample_route(mode: String, at: Vector3) -> void:
	super.sample_route(mode,at)
	if not recording and (at-world.position).z < -12026:
		recording = true
		first = Engine.get_physics_frames()
		if not dry:
			root.disable_3d = false
			RenderingServer.render_loop_enabled = true
		print("Approach starts ",at-world.position," tick ",first)


func lane_speed(at: Vector3, limit: float) -> float:
	var p: Vector3 = at-world.position
	var braking := smoothstep(13.,43.,p.x+1119.)
	return maxf(super.lane_speed(at,limit),lerpf(5.2,9.45,braking))


func record() -> void:
	if not recording or error or Engine.get_physics_frames()-first<16:
		return
	var frame := root.get_texture().get_image()
	if not frame or frame.is_empty() or frame.save_png(folder.path_join("%05d.png" % frames))!=OK:
		error = true
		return
	var place: Vector3 = root.get_camera_3d().global_position-world.position
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prim := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var mem := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	high = [maxi(draws,high[0]),maxi(prim,high[1]),maxi(mem,high[2])]
	metrics.store_csv_line([str(frames),str(Engine.get_physics_frames()),status,str(place.x),str(place.y),
			str(place.z),game.focus(),str(draws),str(prim),str(mem)])
	if frames%60==0:
		metrics.flush()
		print("Frame ",frames," ",status," ",place," peak ",high)
	frames+=1


func face(point: Vector3, rate := .04) -> void:
	var line: Vector3 = point-actor.camera.global_position
	var yaw := atan2(-line.x,-line.z)
	var pitch := atan2(line.y,Vector2(line.x,line.z).length())
	var turn := Vector2(angle_difference(yaw,actor.rotation.y),actor.camera.rotation.x-pitch)
	actor.look((turn*.12).limit_length(rate))


func approach(dest: Vector2, focus: Vector3) -> bool:
	var goal: Vector3 = Vector3(dest.x,0.,-dest.y)+world.position
	for i in 220:
		face(focus)
		var delta: Vector3 = (goal-actor.position).slide(Vector3.UP)
		if delta.length()<.09:
			actor.move(Vector2.ZERO)
			return true
		var d: Vector3 = actor.basis.inverse()*delta.normalized()
		actor.move(Vector2(d.x,d.z)*.86)
		await physics_frame
	printerr("Walk obstructed at ",actor.position-world.position," goal ",dest)
	return false


func arrive() -> bool:
	make_route(false)
	if not cold_start():
		return false
	observe_contacts()
	if not await drive():
		return false
	status = "park"
	for i in 98:
		car.drive(Vector2.ZERO,true)
		await physics_frame
		if i>32 and car.linear_velocity.length()<.25:
			break
	if not car.exit_vehicle():
		return false
	print("Leaving truck ",car.position-world.position," exit ",actor.position-world.position)
	status = "foot"
	var pump: Vector3 = world.position+Vector3(-1122.47,19.2,-12140.32)
	for i in 45:
		face(pump,.03)
		await physics_frame
	var stand = world.sectors.loaded["tin_wing"]
	var kit = stand.get_node_or_null("siphon_kit")
	if not kit or kit.get_meta("placeholder_pending",true):
		printerr("Pump tools absent.")
		return false
	for p in [Vector2(-1121.97,12129.22),Vector2(-1121.32,12131.24),Vector2(-1119.6,12131.85),Vector2(-1119.,12134.),
			Vector2(-1120.6,12136.7),Vector2(-1120.,12139.05)]:
		if not await approach(p,pump+Vector3.UP*.56):
			return false
	var spot: Vector3 = kit.global_position+Vector3.UP*.17
	if not await approach(Vector2(-1119.52,12139.97),spot):
		return false
	status = "tools"
	for i in 85:
		face(spot,.033)
		await physics_frame
	var count: int = game.bag.count("metal_scrap")
	if game.aim(3.5)!=kit or not game.interact():
		printerr("Cannot use kit ",game.focus())
		return false
	status = "salvage"
	for i in 86:
		if i>15:
			face(pump+Vector3.UP*1.5,.028)
		await physics_frame
	print("Walked from forecourt to ",actor.position-world.position," gained ",
			game.bag.count("metal_scrap")-count," hull ",car.hp," HP ",game.hp," contacts ",contacts)
	return game.hp>0 and game.bag.count("metal_scrap")==count+1 and contacts.is_empty() and not world.sectors.failed
