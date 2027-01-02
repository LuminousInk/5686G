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
			game.player.position = camera.position
			world.refresh(camera.position)
			world.director.update(camera.position,5)
			RenderingServer.render_loop_enabled = false
			if not load(get_script().resource_path.get_base_dir().path_join("capture_load.gd")).settle(world):
				quit(1)
				return
			RenderingServer.render_loop_enabled = true
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := folder+"/"+str(int(-site.z))+str(view[0])+".png"
			if root.get_texture().get_image().save_png(path)!=OK:
				push_error("Cannot write "+path)
				quit(1)
				return
			print(path)
	quit()
