extends SceneTree
## stride.py samples one complete, distance-driven cycle in the actual range.
## The same body must stop advancing its phase when it meets the FPS capsule.

const Scene = preload("res://tests/mutant_lab/range.tscn")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
const TICKS := 72

var lab


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not DirAccess.dir_exists_absolute(args[0]) or Engine.physics_ticks_per_second != 60:
		push_error("Use tools/characters/mutant_motion/stride.py with project physics settings.")
		quit(1)
		return
	lab = Scene.instantiate()
	root.add_child(lab)
	for key in args.slice(1):
		var index: int = lab.keys.find(key)
		if index < 0 or (lab.selected != index and not lab.select(index)):
			_fail("Cannot select %s. %s" % [key, lab.cast.problem])
			return
		var path := args[0].path_join(key + ".stride")
		if FileAccess.file_exists(path) or not await _walk(path):
			_fail("Ground pass failed for " + key)
			return
		print("PASS ", key, " | 72 March ticks, 2 footfalls, blend cancel, reversible step, blocked by player")
	lab.free()
	await process_frame
	quit()


func _walk(path: String) -> bool:
	var sk: Skeleton3D = lab.visual.find_children("*", "Skeleton3D", true, false)[0]
	var suit: MeshInstance3D = lab.visual.find_children("*", "MeshInstance3D", true, false)[0]
	if not _step_mid_blend(sk):
		return false
	var stream := FileAccess.open(path, FileAccess.WRITE)
	if not stream or not Streams.surfaces(suit.mesh, stream, lab.cast):
		return false
	await physics_frame
	lab.ground_pass()
	var steps: Array[StringName] = []
	var times: Array[float] = []
	lab.stride.footfall.connect(func(side, metres):
		steps.append(side)
		times.append(lab.stride.phase_at(metres))
	)
	var origin := sk.global_transform.affine_inverse()
	var camera_offset: Vector3 = lab.player.position - lab.body.position
	for i in TICKS + 1:
		if i:
			await physics_frame
		var offset := origin * sk.global_transform
		if absf(offset.origin.z - lab.stride.distance) > 0.00001:
			return false
		if absf((lab.player.position.x - lab.body.position.x) - camera_offset.x) > 0.0001:
			return false
		stream.store_float(offset.origin.z)
		stream.store_float(lab.animator.current_animation_position)
		if not Streams.pose(stream, sk, suit.skin, offset):
			return false
	var ok := stream.get_error() == OK
	stream.close()
	if not ok or absf(lab.stride.distance - lab.stride.cycle_m) > 0.0001:
		return false
	if steps != [&"left", &"right"] or not is_equal_approx(times[0], 8.0 / 30.0) \
			or not is_equal_approx(times[1], 26.0 / 30.0):
		return false
	lab.step_frame(-1)
	if absf(lab.animator.current_animation_position - 35.0 / 30.0) > 0.0001:
		return false
	lab.step_frame(1)
	if absf(lab.stride.distance - lab.stride.cycle_m) > 0.0001:
		return false
	# Cross a heel strike in both directions during silent scrubbing.
	for i in 12:
		lab.step_frame(-1)
	for i in 12:
		lab.step_frame(1)
	if steps.size() != 2:
		return false
	# The low inspection camera must leave the FPS rig and collider intact.
	var eye: Transform3D = lab.player.camera.transform
	var start_fov: float = lab.player.camera.fov
	lab.toggle_boot_view()
	if lab.player.camera.position.y > 0.4 or lab.player.camera.fov >= start_fov:
		return false
	lab.toggle_boot_view()
	if not lab.player.camera.transform.is_equal_approx(eye) or lab.player.camera.fov != start_fov:
		return false
	# Stand in the subject's path. Apply the real collision-limited step
	# without the viewer's parallel tracking camera.
	lab.player.position = lab.body.position + Vector3(1.1, 0.003, 0)
	await physics_frame
	var first: float = lab.stride.move(lab.body, 1.0)
	var landed := steps.size()
	var before: float = lab.stride.phase_at(lab.stride.distance)
	var stopped: float = lab.stride.move(lab.body, 0.05)
	var after: float = lab.stride.phase_at(lab.stride.distance)
	return first > 0.2 and first < 0.4 and absf(stopped) < 0.002 \
			and absf(after - before) < 0.002 and steps.size() == landed


func _step_mid_blend(skeleton: Skeleton3D) -> bool:
	lab.play("March", 0.0)
	lab.animator.seek(1.0 / 30.0, true)
	var target: Array[Transform3D] = []
	for joint in skeleton.get_bone_count():
		target.append(skeleton.get_bone_global_pose(joint))
	lab.play("Watch", 0.0)
	lab.frozen = false
	lab.play("March")
	lab.step_frame(1)
	for joint in skeleton.get_bone_count():
		if not target[joint].is_equal_approx(skeleton.get_bone_global_pose(joint)):
			return false
	return lab.frozen


func _fail(reason: String) -> void:
	push_error(reason)
	lab.free()
	quit(1)
