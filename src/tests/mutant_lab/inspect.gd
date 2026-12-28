extends SceneTree
## Run opt-in against the local, pinned source. An optional output directory
## produces real private frames. Never place captures under the checkout.

const RANGE = preload("res://tests/mutant_lab/range.tscn")
var lab
var folder := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0].simplify_path()
		var repo := ProjectSettings.globalize_path("res://..").simplify_path()
		if DisplayServer.get_name() == "headless" or not folder.is_absolute_path() \
				or not DirAccess.dir_exists_absolute(folder) or folder.begins_with(repo + "/") or folder == repo:
			_fail("Use a graphical device and a fresh external capture directory.")
			return
	lab = RANGE.instantiate()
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
	if lab.body.get_node("VisualRoot") != lab.visual \
			or not lab.visual.basis.z.is_equal_approx(Vector3.FORWARD) \
			or not lab.visual.scale.is_equal_approx(Vector3.ONE):
		_fail("Unexpected facing or scale at the visual pivot.")
		return
	print("PRIVATE meshes=", lab.cast.meshes.size(), " vertices=", lab.cast.vertices,
		" triangles=", lab.cast.triangles, " images=", lab.cast.texture_count,
		" binds=", lab.cast.binds, " bones=", lab.cast.skeleton.get_bone_count())
	for i in lab.clips.size():
		if not _check_clip(i):
			_fail("Review the imported clip and its skin binding.")
			return
	lab.play(0)
	if not folder.is_empty():
		for view in ["front", "profile", "back"]:
			if not await _capture(view):
				_fail("Cannot save a native frame. Choose a fresh directory.")
				return
	print("PASS private source | FPS camera, unit visual pivot, skinned motion and reversible stepping")
	lab.free()
	await process_frame
	quit()


func _check_clip(index: int) -> bool:
	lab.play(index)
	var anim: Animation = lab.animator.get_animation(lab.clips[index])
	var skeleton: Skeleton3D = lab.cast.skeleton
	var loop := anim.loop_mode
	var original := PackedVector3Array()
	var movement := 0.0
	for sample in 17:
		lab.sample(anim.length * sample / 16.0)
		for j in skeleton.get_bone_count():
			var point := skeleton.to_global(skeleton.get_bone_global_pose(j).origin)
			if not point.is_finite():
				return false
			if sample == 0:
				original.append(point)
			else:
				movement = maxf(movement, original[j].distance_to(point))
	lab.sample(0)
	lab.step_frame(1)
	if absf(lab.animator.current_animation_position - 1.0 / lab.Cast.RATE) > 0.00001:
		return false
	lab.step_frame(-1)
	print("PRIVATE clip=", index, " seconds=", anim.length, " tracks=", anim.get_track_count(),
		" peak sampled joint travel m=", movement)
	return movement > 0.001 and is_zero_approx(lab.elapsed) and anim.loop_mode == loop


func _capture(view: String) -> bool:
	lab.reset_view()
	lab.readout.hide()
	lab.sample(0.0)
	if view == "profile":
		lab.body.rotation.y = PI * 0.5
	if view == "back":
		lab.body.rotation.y = 0.0
	var path := folder.path_join(view + ".png")
	if FileAccess.file_exists(path):
		return false
	for i in 8:
		await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	return pixels and not pixels.is_empty() and pixels.save_png(path) == OK


func _fail(reason: String) -> void:
	push_error(reason)
	if lab:
		lab.free()
	quit(1)
