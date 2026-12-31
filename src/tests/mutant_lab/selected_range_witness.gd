extends SceneTree
## Run with --fixed-fps 60 and the selected external body. Drive range input
## and compare every joint to Motion at the same time, without saving poses.

const RangeView = preload("res://tests/mutant_lab/selected_range.gd")
const Scene = preload("res://tests/mutant_lab/range.tscn")
const Bridge = preload("res://tests/mutant_lab/pose_bridge.gd")
var lab: RangeView
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _check(ok: bool, label: String) -> bool:
	if not ok:
		printerr("FAIL selected range ", label)
	else:
		checks += 1
	return ok


func _compare(active: bool) -> bool:
	var rig := lab.cast.skeleton
	var pose := Bridge.capture(rig)
	var head := rig.find_bone("CC_Base_Head_038")
	var moved := rig.to_global(rig.get_bone_global_pose(head).origin)
	lab.animator.seek(lab.elapsed, true)
	rig.force_update_all_bone_transforms()
	var rest := rig.to_global(rig.get_bone_global_pose(head).origin)
	for i in pose.size():
		if (not active or i not in lab.joints) and not rig.get_bone_pose(i).is_equal_approx(pose[i]):
			return _check(false, "unexpected change outside upper body")
	lab.sample(lab.elapsed)
	if not _check(Bridge.matches(rig, pose), "same seek has no additive drift"):
		return false
	if not active:
		return _check(lab.age < 0 and moved.is_equal_approx(rest), "authored motion restored")
	var travel := (moved - rest).dot(-lab.player.camera.global_basis.z)
	return _check(travel > 0.06 and travel < 0.18, "bounded response away from camera")


func _covered() -> bool:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	lab.add_child(wall)
	var eye := lab.player.camera.get_camera_transform()
	wall.global_position = eye.origin - eye.basis.z
	await physics_frame
	await physics_frame
	_key(KEY_F)
	await physics_frame
	await physics_frame
	wall.free()
	await physics_frame
	return _check(lab.age < 0 and not lab.requested, "cover blocks impact")


func _exercise() -> bool:
	if not _check(lab.animator and lab.joints.size() == 4 and not lab.surface and "Base only" in lab.readout.title, "selected source"):
		return false
	await physics_frame
	await physics_frame
	var anchor := lab.body.global_transform
	var original := lab.animator.get_animation("Motion")
	_key(KEY_F)
	for tick in 9:
		await physics_frame
	if not _check(lab.age > 0.0 and lab.age < 0.2, "camera contact") or not _compare(true):
		return false
	_key(KEY_F)
	if not _check(not lab.requested, "ignore repeated contact during recovery"):
		return false
	_key(KEY_P)
	var pause := lab.age
	var pose := Bridge.capture(lab.cast.skeleton)
	for tick in 3:
		await physics_frame
	if not _check(lab.frozen and lab.age == pause and Bridge.matches(lab.cast.skeleton, pose), "pause"):
		return false
	_key(KEY_RIGHT)
	_key(KEY_LEFT)
	if not _check(is_equal_approx(lab.age, pause) and Bridge.matches(lab.cast.skeleton, pose), "step back"):
		return false
	_key(KEY_P)
	for tick in 46:
		await physics_frame
	if not _compare(false):
		return false
	for tick in 46:
		_key(KEY_LEFT)
	if not _check(Bridge.matches(lab.cast.skeleton, pose), "rewind through recovered pose"):
		return false
	for tick in 46:
		_key(KEY_RIGHT)
	if not _compare(false):
		return false
	_key(KEY_P)
	lab.player.camera.rotation.x = 1.0
	_key(KEY_F)
	await physics_frame
	await physics_frame
	if not _check(lab.age < 0.0 and not lab.requested, "empty space"):
		return false
	lab.reset_view()
	if not await _covered():
		return false
	lab.body.rotate_y(PI)
	lab.sample(original.length - 0.05)
	_key(KEY_T)
	_key(KEY_F)
	for tick in 34:
		await physics_frame
	if not _check(lab.elapsed < 0.15 and lab.rate == 0.25, "slow playback across seam") or not _compare(true):
		return false
	_key(KEY_SPACE)
	if not _check(lab.body.global_transform.origin == anchor.origin, "stationary body"):
		return false
	lab.reset_view()
	return _compare(false) and _check(lab.body.global_transform == anchor and lab.animator.get_animation("Motion") == original
			and lab.animator.get_animation_list().size() == 1, "same body and original motion resource")


func _run() -> void:
	lab = Scene.instantiate()
	root.add_child(lab)
	var ok := await _exercise()
	lab.free()
	await process_frame
	if ok:
		print("PASS selected range | checks=", checks)
	quit(0 if ok else 1)
