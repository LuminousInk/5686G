extends SceneTree
## Single opt-in scenario. Omit the output directory for headless use.
## For private native frames, append -- /absolute/external/folder [--walk|--boots] [uniform ...].
## Each movie uses the actual G pass at 30 fps with two physics ticks per frame.

const RangeScene = preload("res://tests/mutant_lab/range.tscn")
var lab
var folder := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0].simplify_path()
		var checkout := ProjectSettings.globalize_path("res://..").simplify_path()
		if DisplayServer.get_name() == "headless" or not folder.is_absolute_path() \
				or not DirAccess.dir_exists_absolute(folder) or folder.begins_with(checkout):
			_fail("Use a graphical device and an existing folder outside the checkout.")
			return
	lab = RangeScene.instantiate()
	root.add_child(lab)
	lab.frozen = true
	if not lab.animator:
		_fail(lab.cast.problem)
		return
	await physics_frame
	await physics_frame
	if not lab.player.camera.is_current() or absf(lab.player.camera.global_position.y - 1.65) > 0.02:
		_fail("The project FPS camera is not at eye level.")
		return
	var keys := args.slice(1)
	var walk := not keys.is_empty() and keys[0] in ["--walk", "--boots"]
	var boots := walk and keys[0] == "--boots"
	if walk:
		keys.remove_at(0)
	if keys.is_empty():
		keys = PackedStringArray(["austin-1", "austin-2"])
	for key in keys:
		var index: int = lab.keys.find(key)
		if index < 0 or (lab.selected != index and not lab.select(index)):
			_fail("Cannot select %s. %s" % [key, lab.cast.problem])
			return
		var visual: Node3D = lab.body.get_node("VisualRoot")
		var player: AnimationPlayer = lab.animator
		if visual != lab.visual or not visual.basis.z.is_equal_approx(Vector3.FORWARD):
			_fail("Unexpected facing or stale actor.")
			return
		if walk:
			if not await _film(key, boots):
				_fail("Expected a fresh folder and 30 fps capture of the complete ground pass.")
				return
			continue
		for action in ["Watch", "March"]:
			lab.play(action, 0.0)
			var loop: Animation = player.get_animation("preview/" + action)
			player.advance(loop.length + 0.25)
			if absf(player.current_animation_position - 0.25) > 0.001 \
					or player.get_animation(action).loop_mode != Animation.LOOP_NONE:
				_fail("Source clip was altered or its preview did not loop.")
				return
			if not folder.is_empty():
				if not await _capture(key + "-" + action):
					_fail("Cannot write native frame. Use a fresh external directory.")
					return
		print("PASS ", key, " | FPS camera, +Z visual, Watch and March preview loops")
	lab.free()
	await process_frame
	quit()


func _film(key: String, boots: bool) -> bool:
	lab.ground_pass()
	if boots:
		lab.toggle_boot_view()
		key += "-boots"
	lab.frozen = true
	for i in 6:
		await RenderingServer.frame_post_draw
	lab.frozen = false
	var frames: int = 36 * lab.CYCLES
	for i in frames:
		await RenderingServer.frame_post_draw
		var expected: float = (i + 1) * lab.stride.cycle_m / 36.0
		if absf(lab.stride.distance - expected) > 0.0001 or not _save("%s-%04d" % [key, i]):
			return false
	print("CAPTURE ", key, " | ", frames, " frames, ", lab.stride.distance, " m")
	return lab.frozen


func _capture(stem: String) -> bool:
	for frame in 6:
		await RenderingServer.frame_post_draw
	if not _save(stem):
		return false
	print("CAPTURE ", stem, " ", root.get_texture().get_size())
	return true


func _save(stem: String) -> bool:
	var file := folder.path_join(stem + ".png")
	if FileAccess.file_exists(file):
		return false
	var pixels := root.get_texture().get_image()
	if not pixels or pixels.is_empty() or pixels.save_png(file) != OK:
		return false
	return true


func _fail(reason: String) -> void:
	push_error(reason)
	if lab:
		lab.free()
	quit(1)
