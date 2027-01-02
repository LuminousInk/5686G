extends SceneTree

var folder := OS.get_environment("QA_DIR")

func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	if DisplayServer.get_name() == "headless" or folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		push_error("Display and existing QA_DIR required")
		quit(1)
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	zone.garden.apply_quality(OS.get_environment("CITY_PRINT")!="1")
	print(RenderingServer.get_current_rendering_method()," scale ",root.scaling_3d_scale," FSR2 ",root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2)
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	# Input uses PROCESS_MODE_ALWAYS so pausing the controller alone still brakes the car.
	for child in zone.get_node("Player").get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	# The viewmodel hangs in the world at the spawn point. Keep it out of architecture views.
	zone.get_node("Player/Eyes/WeaponView").visible = false
	var camera := Camera3D.new()
	camera.fov = 70
	root.add_child(camera)
	camera.make_current()
	var game = zone.get_node("Game")
	var world = game.corridor
	game.hud.hide()
	world.set_physics_process(false)
	if not OS.get_environment("QA_TRACE").is_empty():
		var ok := await route(camera,game,OS.get_environment("QA_TRACE"))
		quit(0 if ok else 1)
		return
	# Atlas X, Z and road index. Negative indices use the two original
	# camera stations on I-35. Other shots stand on the closest baked lane.
	var sites := [[304,-5264,-1],[936,-11704,-1],[-1344,-10752,6],
		[1984,-5440,1],[2240,-2176,7],[64,-11776,5],[448,-2440,8],[1023,-7325,2]]
	for row in sites:
		var site := Vector3(row[0],0,row[1])
		var lane = world.roads[maxi(row[2],0)]
		var road: Vector3 = lane.at_north(-site.z) if row[2]<0 else lane.drape(lane.curve.get_closest_point(site))
		var target: Vector3 = site+Vector3.UP*(world.relief.grade(site.x,site.z)+4)
		var views := [["aerial",site+Vector3(95,180,140)],["foot",site+Vector3(110,1.7,16)],["eye",site+Vector3(-5,1.7,91)],["road",road+Vector3.UP*1.8]]
		if row[2]==2:
			target = world.relief.depot+Vector3(12,2,35)
		for view in views:
			if row[2] in [2,5,8] and view[0]!="road":
				continue
			if OS.get_environment("QA_SITE") not in ["",str(row[1])]:
				continue
			var p: Vector3 = view[1]
			if view[0]!="road":
				p.y += world.relief.grade(p.x,p.z)
			camera.position = world.position+p
			camera.look_at(world.position+target)
			var path := folder+"/"+str(int(-site.z))+str(view[0])+".png"
			if not await save_view(camera,game,path):
				quit(1)
				return
	quit()


# Reuse one unmodified main trace for both builds. Fixed height, bearing
# and FOV show the approach in survey lighting, without gait or HUD.
func route(camera: Camera3D, game, trace: String) -> bool:
	var rows := FileAccess.get_file_as_string(trace).strip_edges().split("\n")
	if rows.size()!=3600:
		push_error("Expected a full shoulder.tsv")
		return false
	camera.fov = 78.
	camera.rotation = Vector3(-.081,atan2(.99061,-.136719),0.)
	for tick in [0,120,640,2450,3230,3500]:
		var row := rows[tick].split("\t")
		if row.size()!=6 or int(row[0])!=tick or row[5]!="1":
			return false
		camera.position = Vector3(float(row[1]),float(row[2])+FPSController.EYE,float(row[3]))
		print("SURVEY ",tick," ",camera.global_transform)
		if not await save_view(camera,game,folder.path_join("route_%d.png"%tick)):
			return false
	return true


func save_view(camera: Camera3D, game, path: String) -> bool:
	var world = game.corridor
	game.player.position = camera.position
	world.refresh(camera.position)
	world.director.update(camera.position,5)
	RenderingServer.render_loop_enabled = false
	if not load(get_script().resource_path.get_base_dir().path_join("capture_load.gd")).settle(world):
		return false
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path)!=OK:
		push_error("Cannot write "+path)
		return false
	print(path)
	return true
