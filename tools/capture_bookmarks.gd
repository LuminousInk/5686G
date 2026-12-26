extends SceneTree

const SHOTS = preload("res://rendering/bookmarks.gd").SHOTS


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
	var camera := Camera3D.new()
	camera.fov = 70
	root.add_child(camera)
	camera.make_current()
	for shot in SHOTS:
		if OS.get_cmdline_user_args().size() and shot[0] != OS.get_cmdline_user_args()[0]:
			continue
		camera.position = shot[1]
		camera.look_at(shot[2])
		for frame in 16:
			if frame % 5 == 0:
				print(shot[0], " settling ", frame, " at ", Time.get_ticks_msec(), "ms")
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := OS.get_environment("QA_DIR").path_join(shot[0] + ".png")
		if image == null or image.get_size() != Vector2i(1280,720) or image.save_png(path) != OK:
			push_error("Invalid capture " + path)
			quit(1)
			return
		var check := Image.load_from_file(path)
		check.resize(32,18, Image.INTERPOLATE_LANCZOS)
		var energy := 0.0
		for x in 32:
			for y in 18:
				energy += check.get_pixel(x,y).get_luminance()
		print(path, " mean=", energy/576)
		if energy < 5.76 or energy > 518.4:
			push_error("Blank frame at " + path)
			quit(1)
			return
	quit(0)
