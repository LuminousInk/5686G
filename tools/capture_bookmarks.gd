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
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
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
	var rig = zone.lighting
	if args.is_empty() or args[0] == "yard_overview":
		zone.get_node("Game").hud.visible = false
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 85
		camera.position = Vector3(0,100,59)
		camera.look_at(Vector3(0,0,1))
		rig.sun.directional_shadow_max_distance = 205
		rig.env.fog_enabled = false
		rig.env.volumetric_fog_enabled = false
		rig.exposure.auto_exposure_min_exposure_value = 4.0
		rig.exposure.auto_exposure_max_exposure_value = 4.0
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		if not save_frame("yard_overview",bounds):
			quit(1)
			return
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		zone.get_node("Game").hud.visible = true
		rig.sun.directional_shadow_max_distance = 64
		rig.env.fog_enabled = true
		rig.env.volumetric_fog_enabled = true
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
	quit(0)


func save_frame(id: String,bounds: Dictionary) -> bool:
	var image := root.get_texture().get_image()
	var path := folder.path_join(id + ".png")
	if image == null or image.get_size() != Vector2i(1280,720) or image.save_png(path) != OK:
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
