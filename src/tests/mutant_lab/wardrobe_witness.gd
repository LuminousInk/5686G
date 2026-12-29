extends SceneTree
## Opt-in proof for a fitted garment. Body and garment palettes alternate.
## Save skinning data only inside the caller's private external directory.

const Scene = preload("res://tests/mutant_lab/wardrobe.tscn")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
const Packet = preload("res://tests/mutant_lab/detail_packet.gd")
const Display = preload("res://tests/mutant_lab/detail_display.gd")
const RATE := 120
const STEP := 10
const BAKES := 13

var lab
var display := Display.new()
var surfaces: Array[MeshInstance3D] = []
var pieces: Array[MeshInstance3D] = []
var baseline := []
var rows := PackedVector2Array()
var cycles := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	lab = Scene.instantiate()
	root.add_child(lab)
	lab.set_process(false)
	var ok: bool = lab.available and args.size() in [2, 3, 5]
	if ok and args.size() == 5:
		var packet := Packet.new()
		ok = packet.load_packet(lab.cast, args[3], args[4]) and display.attach(lab.cast, packet)
	if ok:
		surfaces = display.meshes if display.active else lab.cast.meshes
		pieces.append(lab.fit.garment.item)
		baseline = _original()
		ok = _controls()
	if ok and args.size() >= 3:
		var path := args[2].path_join("fitting.bin")
		ok = Paths.folder(args[2]) and Paths.unused(path)
		if ok:
			ok = await _write(path)
	if ok:
		var visual: Node3D = lab.visual
		var garment_id := pieces[0].get_instance_id()
		lab.fit.detach()
		ok = _original() == baseline and not is_instance_id_valid(garment_id) and 				visual.transform == lab.fit.initial and 				visual.find_children("*", "AnimationPlayer", true, false) == [lab.animator]
	display.detach()
	lab.free()
	await process_frame
	if ok:
		print("PASS wardrobe | compare, react, pause, step, repeat, restore")
	else:
		push_error("Fitting proof failed. Check the private inputs, mappings and output directory.")
	quit(0 if ok else 1)


func _original() -> Array:
	var result := [lab.animator, lab.animator.get_animation_list(), lab.body.transform]
	for item: MeshInstance3D in lab.cast.meshes:
		result.append([item.mesh, item.skin, item.skeleton, item.transform])
	for key in lab.animator.get_animation_list():
		result.append(lab.animator.get_animation(key))
	return result


func _key(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.pressed = true
	lab._unhandled_input(input)


func _bones() -> Array:
	var pose := []
	for bone in lab.cast.skeleton.get_bone_count():
		pose.append(lab.cast.skeleton.get_bone_pose(bone))
	return pose


func _controls() -> bool:
	if pieces[0].skin == lab.cast.meshes[0].skin or not pieces[0].visible:
		return false
	var start := _bones()
	_key(KEY_SPACE)
	lab._process(0.1)
	if start == _bones() or lab.fit.pair.request_hurt():
		return false
	_key(KEY_P)
	var held := _bones()
	var raised: Transform3D = lab.visual.transform
	lab._process(0.5)
	_key(KEY_G)
	if _bones() != held or pieces[0].visible or lab.visual.transform != lab.fit.initial:
		return false
	_key(KEY_G)
	if _bones() != held or not pieces[0].visible or lab.visual.transform != raised:
		return false
	_key(KEY_RIGHT)
	if _bones() == held:
		return false
	_key(KEY_LEFT)
	_key(KEY_T)
	if not lab.frozen or lab.rate != 0.25:
		return false
	_key(KEY_T)
	_key(KEY_ENTER)
	for i in 64:
		if not lab.fit.advance(0.0) or _bones() != start:
			return false
	return lab.available and not lab.frozen and _original() == baseline


func _write(path: String) -> bool:
	var pair = lab.fit.pair
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file or not Streams.surface_data(file, surfaces) or not Streams.surface_data(file, pieces):
		return false
	if not Streams.rest_data(file, lab.visual, pair.rig, pieces[0].skin):
		return false
	cycles = roundi(pair.idle.animation.length * RATE)
	var count := roundi(pair.hurt.animation.length * RATE) + 1
	var starts := range(0, cycles, STEP)
	for tick in cycles * 4 + 1:
		rows.append(Vector2(float(tick) / (RATE * 4), -1.0))
	for start in starts:
		for tick in count:
			rows.append(Vector2(float(start + tick) / RATE, float(tick) / RATE))
	file.store_32(cycles * 4 + 1)
	file.store_32(starts.size())
	file.store_32(count)
	file.store_float(lab.fit.lift)
	for sample in rows:
		if not lab.fit.sample(sample.x, sample.y):
			return false
		for skin in [pair.idle.skin, pieces[0].skin]:
			if not Streams.pose(file, lab.visual, pair.rig, skin):
				return false
	var graphical := DisplayServer.get_name() != "headless"
	file.store_32(BAKES if graphical else 0)
	if graphical:
		for i in BAKES:
			var index := roundi(float(i) * (rows.size() - 1) / (BAKES - 1))
			var sample := rows[index]
			if not lab.fit.sample(sample.x, sample.y):
				return false
			await RenderingServer.frame_post_draw
			file.store_32(index)
			if not _bake(file, surfaces) or not _bake(file, pieces):
				return false
	var ok := file.get_error() == OK
	file.close()
	print("PRIVATE samples=", rows.size(), " decoded wearable texture bytes=", lab.fit.garment.image_bytes)
	return ok


func _bake(file: FileAccess, parts: Array[MeshInstance3D]) -> bool:
	var vertices := PackedVector3Array()
	var inv: Transform3D = lab.visual.global_transform.affine_inverse()
	for item in parts:
		var mesh := item.bake_mesh_from_current_skeleton_pose()
		if not mesh:
			return false
		for surface in mesh.get_surface_count():
			var data: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			vertices.append_array((inv * item.global_transform) * data)
	file.store_32(vertices.size())
	file.store_buffer(vertices.to_byte_array())
	return file.get_error() == OK
