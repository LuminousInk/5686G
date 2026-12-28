extends SceneTree
## Exercise the same input handlers and sampling path as the interactive scene.

const REVIEW = preload("res://tests/mutant_lab/review.tscn")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
var lab


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	lab = REVIEW.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	await physics_frame
	await physics_frame
	var args := OS.get_cmdline_user_args()
	var ok: bool = lab.available and _display(args.size() >= 4) and _controls() and _display(args.size() >= 4)
	if ok and args.size() in [3, 5]:
		ok = await _frames(args[-1])
	lab.free()
	await process_frame
	if ok:
		print("PASS review | replay, steps, source, surfaces, speed, hold and wrap")
	else:
		push_error("Failed pose review. Supply a verified take, digest and optional fresh capture folder.")
	quit(0 if ok else 1)


func _display(expected: bool) -> bool:
	if not expected:
		return not lab.display.active
	if not lab.display.visible_on_rig():
		return false
	for i in lab.display.meshes.size():
		var original: MeshInstance3D = lab.cast.meshes[i]
		if original.get_active_material(0) != lab.display.meshes[i].get_active_material(0):
			return false
	return true


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	lab._unhandled_input(event)


func _pose() -> Array[Transform3D]:
	var rig: Skeleton3D = lab.cast.skeleton
	rig.force_update_all_bone_transforms()
	var poses: Array[Transform3D] = []
	for i in rig.get_bone_count():
		poses.append(rig.get_bone_global_pose(i))
	return poses


func _controls() -> bool:
	if not lab.reviewing or lab.frozen or not lab.repeating:
		return false
	var neutral := _pose()
	_key(KEY_P)
	lab._process(0.11)
	if not lab.frozen or lab.elapsed != 0.0:
		return false
	_key(KEY_RIGHT)
	if not is_equal_approx(lab.elapsed, 1.0 / lab.Take.RATE):
		return false
	_key(KEY_LEFT)
	if neutral != _pose():
		return false
	_key(KEY_T)
	_key(KEY_P)
	lab._process(0.48)
	if not is_equal_approx(lab.elapsed, 0.12):
		return false
	var recoil := _pose()
	if recoil == neutral:
		return false
	var materials: bool = lab.surfaces.enabled
	_key(KEY_M)
	if (lab.surfaces.available and lab.surfaces.enabled == materials) or not _display(lab.display.active):
		return false
	_key(KEY_M)
	if lab.surfaces.enabled != materials or _pose() != recoil:
		return false
	_key(KEY_SPACE)
	if lab.reviewing or not lab.frozen or lab.elapsed != lab.take.tick / lab.Cast.RATE:
		return false
	_key(KEY_LEFT)
	var previous := fposmod((lab.take.tick - 1) / lab.Cast.RATE, lab.animator.current_animation_length)
	if not is_equal_approx(lab.elapsed, previous):
		return false
	_key(KEY_SPACE)
	if not lab.reviewing or _pose() != recoil:
		return false
	_key(KEY_T)
	_key(KEY_ENTER)
	var length: float = lab.take.animation.length
	if lab.repeat_delay() > 0:
		lab._process(length + 0.14)
		if lab.hold <= 0 or lab.frozen or _pose() != neutral:
			return false
		lab._process(lab.hold + 0.12)
	else:
		lab._process(length + 0.12)
		if lab.hold > 0 or lab.frozen:
			return false
	if _pose() != recoil:
		return false
	_key(KEY_ENTER)
	lab._process(3.0 * (length + lab.repeat_delay()) + 0.12)
	if _pose() != recoil:
		return false
	_key(KEY_L)
	lab._process(length)
	if not lab.frozen or lab.repeating or _pose() != neutral:
		return false
	_key(KEY_P)
	return lab.elapsed == 0.0 and not lab.frozen and _pose() == neutral


func _frames(folder: String) -> bool:
	if not Paths.folder(folder) or DisplayServer.get_name() == "headless":
		return false
	_key(KEY_P)
	lab.reset_view()
	lab.player.camera.look_at(lab.body.global_position + Vector3.UP * 1.5)
	lab.player.camera.fov = 76.0
	var views := {"reference": 0.0, "impact": 0.12, "recovery": 0.33}
	if lab.take.action == &"idle":
		views = {"reference": 0.0, "quarter": lab.take.animation.length * 0.25,
			"half": lab.take.animation.length * 0.5}
	elif lab.take.action == &"strike":
		views = {"reference": 0.0, "guard": lab.take.animation.length * 0.29,
				"extension": lab.take.animation.length * 0.5, "return": lab.take.animation.length * 0.8}
	for key in views:
		if key == "reference":
			_key(KEY_SPACE)
		else:
			if not lab.reviewing:
				_key(KEY_SPACE)
			lab.sample(views[key])
		for _i in 8:
			await RenderingServer.frame_post_draw
		var path := folder.path_join(key + ".png")
		if not Paths.unused(path) or root.get_texture().get_image().save_png(path) != OK:
			return false
	return true
