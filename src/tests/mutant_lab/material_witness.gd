extends SceneTree
## Opt-in graphical check. Compare original pixel data and the reversible
## per-instance override. No images are written unless an output folder is given.

const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const RangeScene = preload("res://tests/mutant_lab/range.tscn")
var lab
var folder := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or args.size() > 1:
		_fail("Use a graphical display and at most one external output folder.")
		return
	if args.size() == 1:
		folder = args[0].simplify_path()
		if not Paths.folder(folder):
			_fail("Use a fresh, external output folder.")
			return
	lab = RangeScene.instantiate()
	root.add_child(lab)
	if not lab.animator or not lab.surfaces.enabled:
		_fail("Expected a supported specular/glossiness source and a rendering device.")
		return
	lab.frozen = true
	lab.readout.hide()
	await physics_frame
	await physics_frame
	lab.sample(lab.animator.current_animation_length * 0.1)
	if not _check_pixels():
		_fail("A preview map failed its source pixel comparison.")
		return
	var sk: Skeleton3D = lab.cast.skeleton
	var pose: Array[Transform3D] = []
	for j in sk.get_bone_count():
		pose.append(sk.get_bone_global_pose(j))
	var camera: Transform3D = lab.player.camera.global_transform
	var imported: Array[Material] = []
	for slot in lab.surfaces.slots:
		imported.append(slot.mesh.mesh.surface_get_material(slot.surface))
	for view in ["preview", "import", "restored"]:
		if view != "preview":
			var event := InputEventKey.new()
			event.pressed = true
			event.keycode = KEY_M
			lab._unhandled_input(event)
		if not _matches(view != "import", imported):
			_fail("Unexpected per-instance material or a changed imported resource.")
			return
		for frame in 8:
			await RenderingServer.frame_post_draw
		for j in sk.get_bone_count():
			if not pose[j].is_equal_approx(sk.get_bone_global_pose(j)):
				_fail("The pose moved during a material comparison.")
				return
		if not camera.is_equal_approx(lab.player.camera.global_transform):
			_fail("The camera moved during a material comparison.")
			return
		var shot := root.get_texture().get_image()
		if not shot or shot.is_empty() or not _save(shot, view):
			_fail("No rendered frame or output path already in use.")
			return
	print("PASS surface review | decoded base pixels, mip chains, original materials, frozen pose and camera")
	lab.free()
	await process_frame
	quit()


func _matches(enabled: bool, imported: Array[Material]) -> bool:
	if lab.surfaces.enabled != enabled:
		return false
	for i in imported.size():
		var slot: Dictionary = lab.surfaces.slots[i]
		if slot.mesh.mesh.surface_get_material(slot.surface) != imported[i]:
			return false
		var override = lab.surfaces.materials[slot.index] if enabled else null
		if slot.mesh.get_surface_override_material(slot.surface) != override:
			return false
	return true


func _check_pixels() -> bool:
	# Re-read and hash the file for an independent decode of each bufferView.
	var bytes: PackedByteArray = lab.cast._source()
	if bytes.is_empty() or lab.surfaces.maps.is_empty():
		return false
	var doc: Dictionary = lab.cast.document
	var offset := 28 + bytes.decode_u32(12)
	if offset > bytes.size() or bytes.decode_u32(offset - 4) != 0x004e4942:
		return false
	var mip_bytes := 0
	for key in lab.surfaces.maps:
		var source: Dictionary = doc.images[key]
		var view: Dictionary = doc.bufferViews[int(source.bufferView)]
		var start := offset + int(view.get("byteOffset", 0))
		var encoded := bytes.slice(start, start + int(view.byteLength))
		var original := Image.new()
		var status := ERR_UNAVAILABLE
		match source.mimeType:
			"image/jpeg":
				status = original.load_jpg_from_buffer(encoded)
			"image/png":
				status = original.load_png_from_buffer(encoded)
		var used: Image = lab.surfaces.maps[key].get_image()
		if status != OK or not used or original.get_size() != used.get_size():
			return false
		var edge := maxi(used.get_width(), used.get_height())
		var levels := 0
		while edge > 1:
			levels += 1
			edge >>= 1
		if used.get_mipmap_count() != levels:
			return false
		mip_bytes += used.get_data_size()
		used.clear_mipmaps()
		used.convert(Image.FORMAT_RGBA8)
		original.convert(Image.FORMAT_RGBA8)
		if original.get_data() != used.get_data():
			return false
	print("PRIVATE maps=", lab.surfaces.maps.size(), " decoded bytes including mips=", mip_bytes)
	return true


func _save(frame: Image, view: String) -> bool:
	if not folder:
		return true
	var path := folder.path_join(view + ".png")
	return Paths.unused(path) and frame.save_png(path) == OK


func _fail(reason: String) -> void:
	push_error(reason)
	if lab:
		lab.free()
	quit(1)
