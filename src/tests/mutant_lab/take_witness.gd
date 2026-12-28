extends SceneTree
## Opt-in, private replay in the FPS range. Sample the untouched reference before
## and after, plus all interpolated subframes and selected native mesh bakes.

const RANGE = preload("res://tests/mutant_lab/range.tscn")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
const Packet = preload("res://tests/mutant_lab/detail_packet.gd")
const Display = preload("res://tests/mutant_lab/detail_display.gd")
const RATE := 4 * Take.RATE

var lab
var take := Take.new()
var display := Display.new()
var names: PackedStringArray


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [3, 5] or not Paths.folder(args[0]):
		push_error("Use the motion adapter with an external temporary directory.")
		quit(1)
		return
	var path := args[0].path_join("samples.bin")
	lab = RANGE.instantiate()
	root.add_child(lab)
	lab.frozen = true
	lab.readout.hide()
	var ok: bool = lab.animator != null and Paths.unused(path)
	if ok and args.size() == 5:
		var packet := Packet.new()
		ok = packet.load_packet(lab.cast, args[3], args[4]) and display.attach(lab.cast, packet)
	if ok:
		names = lab.animator.get_animation_list()
		ok = take.attach(lab.visual, lab.cast, args[1], args[2])
	if ok:
		ok = await _sample(path)
	if not ok:
		push_error("Could not verify the pinned external take or sample its animation.")
	display.detach()
	lab.free()
	await process_frame
	quit(0 if ok else 1)


func _pose(output: FileAccess) -> bool:
	if display.active and not display.visible_on_rig():
		return false
	for item: MeshInstance3D in lab.cast.meshes:
		for shape in item.get_blend_shape_count():
			if not is_zero_approx(item.get_blend_shape_value(shape)):
				return false
	return Streams.pose(output, lab.visual, take.rig, take.skin)


func _sample(path: String) -> bool:
	var output := FileAccess.open(path, FileAccess.WRITE)
	if not output or not Streams.surface_data(output, lab.cast.meshes):
		return false
	if display.active and not Streams.surface_data(output, display.meshes):
		return false
	if not Streams.rest_data(output, lab.visual, take.rig, take.skin):
		return false
	var count := roundi(take.animation.length * RATE) + 1
	output.store_32(count + 2)
	take.reset_reference()
	if not _pose(output):
		return false
	take.begin()
	for i in count:
		take.seek(float(i) / RATE)
		if not _pose(output):
			return false
	take.reset_reference()
	if not _pose(output) or names != lab.animator.get_animation_list():
		return false
	var graphical := DisplayServer.get_name() != "headless"
	var intervals := mini(24, count - 1)
	if graphical:
		output.store_32(intervals + 1)
		take.begin()
		for k in intervals + 1:
			var index := roundi(float(k) * (count - 1) / intervals)
			take.seek(float(index) / RATE)
			await RenderingServer.frame_post_draw
			output.store_32(index)
			if not _bake(output, lab.cast.meshes):
				return false
			if display.active and (not display.visible_on_rig() or not _bake(output, display.meshes)):
				return false
	else:
		output.store_32(0)
	var ok := output.get_error() == OK
	output.close()
	print("PRIVATE subframes=", count, " tracks=", take.animation.get_track_count(),
		" graphical=", graphical)
	return ok


func _bake(output: FileAccess, parts: Array[MeshInstance3D]) -> bool:
	var vertices := PackedVector3Array()
	var inv: Transform3D = lab.visual.global_transform.affine_inverse()
	for item in parts:
		var mesh := item.bake_mesh_from_current_skeleton_pose()
		if not mesh:
			return false
		for surface in mesh.get_surface_count():
			var data: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			vertices.append_array((inv * item.global_transform) * data)
	var bytes := vertices.to_byte_array()
	output.store_32(bytes.size())
	output.store_buffer(bytes)
	return output.get_error() == OK
