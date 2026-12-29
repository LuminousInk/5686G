extends SceneTree
## Check a local heat-equipped wearer. No writes or source library edits.

const Scene = preload("res://tests/mutant_lab/heat_review.tscn")
const Heat = preload("res://tests/mutant_lab/heat_rig.gd")
const Controls = preload("res://tests/mutant_lab/heat_controls.gd")
const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
var lab
var fx: Heat
var controls := Controls.new()


func _initialize() -> void:
	call_deferred("_run")


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	lab._unhandled_input(event)


func _snapshot() -> Array:
	var result := []
	for jet in fx.jets:
		var light: OmniLight3D = jet.light
		result.append([light.transform, light.light_energy, light.visible])
		if jet.has("volume"):
			result.append([jet.volume.transform, jet.material.get_shader_parameter("clock")])
	if fx.sparks:
		var batch := fx.sparks.multimesh
		for i in batch.visible_instance_count:
			result.append(batch.get_instance_transform(i))
	return result


func _poses() -> Array:
	var result := []
	for bone in lab.cast.skeleton.get_bone_count():
		result.append(lab.cast.skeleton.get_bone_pose(bone))
	return result


func _simulate() -> bool:
	_key(KEY_ENTER)
	var rest := _snapshot()
	var original := _poses()
	_key(KEY_P)
	lab._process(0.6)
	if not lab.frozen or rest != _snapshot():
		return false
	_key(KEY_RIGHT)
	if rest == _snapshot() or not is_equal_approx(lab.heat_time, 1.0 / lab.RATE):
		return false
	_key(KEY_LEFT)
	if rest != _snapshot() or not is_zero_approx(lab.heat_time):
		return false
	_key(KEY_SPACE)
	lab._process(0.12)
	if not fx.holder.visible or original == _poses() or lab.frozen:
		return false
	_key(KEY_P)
	var held := _poses()
	var active := _snapshot()
	_key(KEY_G)
	if fx.holder.visible or lab.fit.garment.item.visible:
		return false
	_key(KEY_G)
	if not fx.holder.visible or active != _snapshot() or held != _poses():
		return false
	_key(KEY_F)
	if fx.quality != Heat.Quality.ECONOMY or not _detail(3.0, 8, false, 8):
		return false
	_key(KEY_F)
	if fx.quality != Heat.Quality.OFF or fx.holder.visible:
		return false
	_key(KEY_F)
	if fx.quality != Heat.Quality.FULL or active != _snapshot() or held != _poses():
		return false
	_key(KEY_ENTER)
	if original != _poses() or rest != _snapshot():
		return false
	_key(KEY_T)
	lab._process(0.4)
	_key(KEY_T)
	return lab.available and is_equal_approx(lab.heat_time, 0.1)


func _display(args: PackedStringArray) -> bool:
	if args.size() == 4:
		return not lab.display.active
	if args.size() != 6 or not lab.display.active or lab.display.digest != args[5]:
		return false
	var pose := _poses()
	for cycle in 2:
		_key(KEY_M)
		for i in lab.cast.meshes.size():
			var item: MeshInstance3D = lab.display.meshes[i]
			var base: MeshInstance3D = lab.cast.meshes[i]
			if base.visible or not item.visible or item.get_active_material(0) != base.get_active_material(0):
				return false
	return pose == _poses()


func _detail(distance: float, steps: int, lit: bool, count: int) -> bool:
	if not fx.sample(lab.heat_time, distance) or not fx.holder.visible:
		return false
	var flecks := 0
	for row in fx.jets:
		var light: OmniLight3D = row.light
		if light.visible != lit or light.shadow_enabled or light.light_cull_mask != Yard.SUBJECT_LAYER:
			return false
		if row.kind != "pilot":
			flecks += count
		if row.kind == "cinders":
			if row.has("volume"):
				return false
			continue
		if row.material.get_shader_parameter("samples") != steps or row.volume.layers != Yard.SUBJECT_LAYER:
			return false
		var item: MeshInstance3D = row.volume
		var base := item.position - Vector3.UP * item.scale.y * 0.5
		var target: Vector3 = fx.fit.pair.rig.get_bone_global_pose(row.joint) * row.socket
		target = fx.fit.pair.rig.to_global(target)
		if fx.holder.to_global(base).distance_to(target) > 0.0001:
			return false
	if fx.sparks:
		return fx.sparks.multimesh.visible_instance_count == flecks and fx.sparks.visible == (flecks > 0)
	return flecks == 0


func _limits() -> bool:
	for i in 16:
		lab.body.rotate_y(0.39)
		if not lab.fit.sample(0.013 * i, 0.031 * i) or not _detail(4.0, 17, true, 24):
			return false
	if not _detail(7.5, 9, false, 24) or not _detail(8.1, 9, false, 0) or not _detail(14.0, 5, false, 0):
		return false
	if not fx.sample(0.0, Heat.CULL) or fx.holder.visible:
		return false
	for args in [[NAN, 1.0], [0.0, INF], [0.0, -1.0]]:
		if fx.sample(args[0], args[1]) or fx.holder.visible:
			return false
	lab.reset_view()
	_key(KEY_ENTER)
	return fx.holder.visible


func _image(mode: Heat.Quality, seconds: float) -> Image:
	fx.quality = mode
	if not fx.sample(seconds, 3.0):
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _changes(a: Image, b: Image) -> int:
	if not a or not b or a.get_size() != b.get_size():
		return 0
	var size := a.get_size()
	var count := 0
	var stride := maxi(1, size.y / 360)
	for y in range(size.y / 6, size.y * 5 / 6, stride):
		for x in range(size.x / 4, size.x * 3 / 4, stride):
			var delta := a.get_pixel(x, y) - b.get_pixel(x, y)
			if absf(delta.r) + absf(delta.g) + absf(delta.b) > 0.2:
				count += 1
	return count


func _render() -> bool:
	# Hold the pose, focus on one externally visible socket, and isolate the
	# field by comparing with lights disabled. Never save any pixels.
	var jet := fx.jets[0]
	var skeleton := fx.fit.pair.rig
	var center: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(jet.joint) * jet.socket)
	var radial: Vector3 = center - lab.body.global_position
	radial.y = 0.0
	if radial.length() < 0.01:
		radial = Vector3.BACK
	var camera: Camera3D = lab.player.camera
	# Disable only the witness viewport's temporal history and defocus.
	# Otherwise stationary pixels at object edges can masquerade as motion.
	root.use_taa = false
	lab.player.set_physics_process(false)
	camera.attributes = null
	var target := center + Vector3.UP * float(jet.height) * 0.33
	camera.global_position = target + radial.normalized() * 2.4 + Vector3.UP * 0.48
	camera.look_at(target)
	camera.fov = 35.0
	lab.readout.hide()
	var pose := _poses()
	await _image(Heat.Quality.OFF, 0.0)
	var off := await _image(Heat.Quality.OFF, 0.0)
	var still := await _image(Heat.Quality.OFF, 0.6)
	var first := await _image(Heat.Quality.ECONOMY, 0.31)
	var second := await _image(Heat.Quality.ECONOMY, 0.68)
	var replay := await _image(Heat.Quality.ECONOMY, 0.31)
	var full := await _image(Heat.Quality.FULL, 0.31)
	if not still or not replay:
		return false
	var background := _changes(off, still)
	var drift := _changes(first, replay)
	var economy := _changes(off, first)
	var moving := _changes(first, second)
	var visible := _changes(off, full)
	print("PRIVATE visible samples ", economy, " moving ", moving, " full ", visible)
	print("PRIVATE background ", background, " replay ", drift)
	return background == 0 and drift == 0 and economy > 0 and moving > 0 and visible > 0 and pose == _poses()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	lab = Scene.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	lab.set_physics_process(false)
	fx = lab.heat
	var ok: bool = lab.available and _display(args)
	if ok:
		ok = controls.check(lab.fit, args[2], args[3]) and _simulate() and _limits()
	if ok and DisplayServer.get_name() != "headless":
		ok = await _render()
	if ok:
		var id := fx.holder.get_instance_id()
		var temp := Heat.new()
		ok = not temp.attach(lab.fit, args[2], "0".repeat(64))
		fx.detach()
		ok = ok and not is_instance_id_valid(id) and not fx.sample(0.0, 2.5)
		ok = ok and fx.attach(lab.fit, args[2], args[3]) and _detail(4.0, 17, true, 24)
		lab.fit.detach()
		ok = ok and not fx.sample(0.0, 3.0) and not fx.holder.visible
		fx.detach()
		lab.display.detach()
		ok = ok and lab.cast.display_instance == 0
	lab.free()
	await process_frame
	if ok:
		print("PASS heat | ", controls.rejected, " rejected, step, repeat, hit, compare, distance, detach")
	else:
		push_error("Wearable heat witness failed. Check both private files and pins.")
	quit(0 if ok else 1)
