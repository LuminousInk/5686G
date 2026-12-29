extends SceneTree

const SHOTS = preload("res://rendering/bookmarks.gd").SHOTS
var folder := OS.get_environment("QA_DIR")

func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("Forward+ with a real display required")
		quit(1)
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	zone.garden.apply_quality(OS.get_environment("CITY_PRINT")!="1")
	print("Forward+ scale ",root.scaling_3d_scale," FSR2 ",root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2)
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
	var bounds := {"triangles":0, "surfaces":0}
	for node in zone.find_children("*","MeshInstance3D",true,false):
		bounds.triangles += node.mesh.get_faces().size()/3
		bounds.surfaces += node.mesh.get_surface_count()
	var args := OS.get_cmdline_user_args()
	if args.has("world"):
		var success: bool = await corridor_views(zone,camera)
		await process_frame
		quit(0 if success else 1)
		return
	var rig = zone.lighting
	if args.is_empty() or args[0] == "yard_overview":
		var overview = zone.get_node("Game").overview
		overview.toggle()
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		if not save_frame("defense_map",bounds):
			quit(1)
			return
		# Preserve the same orthographic projection for the unobstructed view.
		overview.hide()
		for frame in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		if not save_frame("yard_overview",bounds):
			quit(1)
			return
		overview.show()
		overview.toggle()
		camera.make_current()
	for state in ["on","off"]:
		# Keep sun, local lamps, fog, reflection, exposure and AO identical.
		zone.lighting.hybrid.enable(state == "on")
		# Zero the residual contribution without switching to sky ambient fallback.
		zone.lighting.env.sdfgi_energy = .22 if state == "on" else 0.0
		for shot in SHOTS:
			if OS.get_cmdline_user_args().size() and shot[0] != OS.get_cmdline_user_args()[0]:
				continue
			# The bright skylight otherwise drives the meter to opposite limits.
			zone.lighting.exposure.auto_exposure_min_exposure_value = 3.0 if shot == SHOTS[1] else 4.0
			rig.exposure.auto_exposure_max_exposure_value = rig.exposure.auto_exposure_min_exposure_value
			camera.position = shot[1]
			camera.look_at(shot[2])
			var id: String = shot[0] + "_gi_" + state
			for frame in 16:
				if frame % 5 == 0:
					print(id, " settling ", frame, " at ", Time.get_ticks_msec(), "ms")
				await process_frame
			await RenderingServer.frame_post_draw
			if not save_frame(id,bounds):
				quit(1)
				return
	if args.is_empty() or args[0]=="power_bay":
		zone.lighting.hybrid.enable(true)
		zone.lighting.env.sdfgi_energy = .22
		var game = zone.get_node("Game")
		var yard = game.yard
		game.player.position = Vector3(14,.003,5)
		await physics_frame
		var generator := Vector3(11,0,5)
		var gun := Vector3(14,0,2)
		var lamp := Vector3(10,0,5)
		var ready: bool = yard.place("generator",generator) and yard.place("auto_turret",gun) and yard.place("light",lamp)
		if not ready or not yard.grid.connect_wire(generator,gun) or not yard.grid.connect_wire(generator,lamp):
			push_error("Powered yard setup failed")
			quit(1)
			return
		if not preload("res://tests/render_bay_fixture.gd").place_for_bay(game,game.car) or not game.car.install_vehicle_mod("roof_mount","heavy_mg"):
			push_error("Bay setup failed")
			quit(1)
			return
		camera.position = Vector3(4,8.5,9)
		camera.look_at(Vector3(13,1,9))
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		if not save_frame("power_bay",scene_counts(zone)):
			quit(1)
			return
	if args.is_empty() or args[0]=="i35_drive":
		var driver = zone.get_node("Game")
		await physics_frame
		await process_frame
		var car = driver.car
		if not car.mounts.roof_mount and (not preload("res://tests/render_bay_fixture.gd").place_for_bay(driver,car) or not car.install_vehicle_mod("roof_mount","heavy_mg")):
			push_error("Highway mount failed")
			quit(1)
			return
		if not preload("res://tests/render_bay_fixture.gd").place_for_boarding(driver,car) or not car.enter_vehicle():
			push_error("Highway driver setup failed")
			quit(1)
			return
		var start: Vector3 = driver.corridor.position+driver.corridor.roads[0].at_north(driver.corridor.plan.stations[1].north-133)
		car.position = start+Vector3(2.2,.67,0)
		car.rotation = Vector3(0,PI,0)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		driver.corridor.refresh(car.position)
		car.drive(Vector2(0,.65))
		for frame in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		print("Driver ",car.position," velocity ",car.linear_velocity," camera ",driver.conversation.camera.global_position," current ",driver.conversation.camera.current)
		if not driver.conversation.camera.current or car.position.z>=start.z or not save_frame("i35_drive",scene_counts(zone)):
			push_error("Highway camera did not capture the moving vehicle")
			quit(1)
			return
	# Let the renderer release frame_post_draw before tearing down world resources.
	await process_frame
	quit(0)


func scene_counts(zone: Node) -> Dictionary:
	var counts := {"triangles":0,"surfaces":0}
	for node in zone.find_children("*","MeshInstance3D",true,false):
		if node.mesh and node.is_visible_in_tree():
			counts.triangles += node.mesh.get_faces().size()/3
			counts.surfaces += node.mesh.get_surface_count()
	for node in zone.find_children("*","MultiMeshInstance3D",true,false):
		var batch: MultiMesh = node.multimesh
		if batch and batch.mesh and node.is_visible_in_tree():
			counts.triangles += batch.mesh.get_faces().size()/3*batch.instance_count
			counts.surfaces += batch.mesh.get_surface_count()
	return counts


func save_frame(id: String,bounds: Dictionary) -> bool:
	var image := root.get_texture().get_image()
	var path := folder.path_join(id + ".png")
	if image == null or image.get_size() != (Vector2i(1920,1080) if OS.get_environment("CITY_PRINT")=="1" else Vector2i(1280,720)) or image.save_png(path) != OK:
		push_error("Invalid capture " + path)
		return false
	var check := Image.load_from_file(path)
	check.resize(32,18, Image.INTERPOLATE_LANCZOS)
	var energy := 0.0
	for x in 32:
		for y in 18:
			energy += check.get_pixel(x,y).get_luminance()
	print(path, " mean=", energy/576)
	if energy < 5.76 or energy > 518.4:
		push_error("Blank frame at " + path)
		return false
	var metrics := {
		"device": RenderingServer.get_video_adapter_name(),
		"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"video_bytes": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"scene":bounds
	}
	var file := FileAccess.open(folder.path_join(id+".json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(metrics))
	return true


func corridor_views(zone: Node, camera: Camera3D) -> bool:
	var game = zone.get_node("Game")
	var world = game.corridor
	game.hud.hide()
	world.set_physics_process(false)
	var road = world.roads[0]
	var waco: Vector3 = world.relief.crossings[1]
	var x := waco.x-69.0
	var bank := Vector3(x,waco.y+8,world.relief.channel(x,waco)+31)
	var grass := Vector3(x-31,0,world.relief.channel(x-31,waco)+24)
	grass.y = world.relief.grade(grass.x,grass.z)+1.15
	var views := {
		"highway_hero":[road.at_north(3510)+Vector3(2,3,0),road.at_north(3600)+Vector3.UP*5,59],
		"river_bridge":[waco+Vector3(-65,13,37),waco+Vector3.UP*2,54],
		"ground_detail":[grass,grass+Vector3(-7,-1,-4),63],
		"skyline_approach":[road.at_north(13710)+Vector3.UP*9,road.at_north(14000)+Vector3.UP*32,54],
		"biome_contrast":[bank,Vector3(x-140,waco.y+2,world.relief.channel(x-140,waco)),44],
	}
	for pose in [["nukees",Vector3(-9,56,74),Vector3(78,2,-10)]]:
		var base: Vector3 = world.sectors.location(pose[0],[0,0,0])-world.position
		views[pose[0]] = [base+pose[1],base+pose[2],51]
	for shot in [["capitol",[-55,0,-87],Vector3(5,3.2,67),Vector3.UP*15,42],
			["mission",[53,0,-42],Vector3(-3,3.2,36),Vector3(3,9,0),49],
			["stockyards",[-5,8.8,35],Vector3(3,-6,25),Vector3(0,-2,0),45],
			["dealey",[90,82,-24],Vector3(71,1,-74),Vector3(0,-17,0),51]]:
		var base: Vector3 = world.sectors.location(shot[0],shot[1])-world.position
		views[shot[0]] = [base+shot[2],base+shot[3],shot[4]]
	var bed: Vector3 = world.sectors.location("river_walk",[-51,0,-37])-world.position
	views.walk = [bed+Vector3(-2.7,1.98,40),bed+Vector3(2.4,2.8,22),65]
	var a: Vector3 = world.sectors.location("capitol",[-55,0,-87])-world.position
	views.entry = [a+Vector3(1.,1.65,22.),a+Vector3(0,4.1,7),62]
	var c: Vector3 = world.sectors.location("mission",[53,0,-42])-world.position
	views.chapel = [c+Vector3(-3.2,1.65,14.),c+Vector3(0,4.4,4),60]
	var selected := OS.get_environment("WORLD_VIEW")
	var plaza: Vector3 = world.sectors.location("nukees",[0,0,0])-world.position
	views.rocket = [plaza+Vector3(10,5,-15),plaza+Vector3(26,5.25,-45),53]
	var mesa: Vector3 = world.sectors.location("paluxy",[0,0,0])-world.position
	views.paluxy = [mesa+Vector3(14,21.15,-26),mesa+Vector3(-45,20,-26),64]
	var plant: Vector3 = world.sectors.location("poseidon",[0,0,0])-world.position
	views.poseidon = [plant+Vector3(9,15,24),plant+Vector3(-53,20,-55),40]
	var ridge: Vector3 = road.at_north(4510)
	views.relief = [ridge+Vector3(45,155,30),ridge+Vector3(-900,-38,-125),64]
	if selected in ["","boxcar_gate"]:
		var gate := Vector3(0,0,25)
		game.player.position = gate+Vector3(0,.01,4)
		await physics_frame
		# Match garden_checks.gate when the plot markers occupy the old site.
		if game.yard.site("boxcar_gate",gate)!="":
			gate.z = 24.
			game.player.position = gate+Vector3(0,.01,4)
			await physics_frame
		if not game.yard.place("boxcar_gate",gate):
			push_error("Gate placement")
			return false
		camera.position = gate+Vector3(-1.2,2.6,8.4)
		camera.fov = 57
		camera.look_at(gate+Vector3.UP*3.2)
		game.yard.toggle_gate(game.yard.placed[gate])
		for i in 18:
			await process_frame
		await RenderingServer.frame_post_draw
		if not save_frame("boxcar_gate",scene_counts(zone)):
			return false
		game.yard.remove_piece(gate)
	for id in views:
		if selected != "" and not id in selected.split(","):
			continue
		var view: Array = views[id]
		camera.fov = view[2]
		camera.position = world.position+view[0]
		camera.look_at(world.position+view[1])
		game.player.position = camera.position
		world.refresh(camera.position)
		world.director.update(camera.position,5)
		RenderingServer.render_loop_enabled = false
		# The publisher budget cannot refill inside one manual frame.
		var loader = load(get_script().resource_path.get_base_dir().path_join("capture_load.gd"))
		var settled: bool = loader.settle(world)
		# Publish the refinery's queued batches without rendering hundreds of hidden frames.
		var plant_node := zone.find_child("RefinerySkyline",true,false)
		for tick in 6000:
			if not plant_node or not plant_node.is_processing():
				break
			plant_node.call("_process",.016)
			OS.delay_msec(1)
		RenderingServer.render_loop_enabled = true
		if not settled or (plant_node and plant_node.is_processing()) or world.sectors.failed or world.cities.busy() or world.sectors.busy():
			push_error("Unsettled sector "+id)
			return false
		print("Settling ",id)
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		if not save_frame(id,scene_counts(zone)):
			return false
		if OS.get_environment("TRAILER_DIR")!="" and id in ["river_bridge","walk","capitol","mission","stockyards","dealey","rocket","paluxy","poseidon","relief"]:
			var tracker = load(get_script().resource_path.get_base_dir().path_join("trailer_track.gd"))
			if not await tracker.track(camera,id,world.position+view[1]):
				return false
	if OS.get_environment("V0_RELAY")=="1" and selected in ["","relay_intake"]:
		if selected == "relay_intake":
			camera.position = world.position+bank
			game.player.position = camera.position
			world.refresh(camera.position)
			await process_frame
		var script: String = get_script().resource_path.get_base_dir().path_join("relay_stage.gd")
		var stage = load(script).new()
		if not stage.setup(root,camera):
			push_error("Relay stage setup failed")
			return false
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		return save_frame("relay_intake",scene_counts(root))
	return true
