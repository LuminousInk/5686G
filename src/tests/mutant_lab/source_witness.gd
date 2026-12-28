extends SceneTree
## Invoked by audit.py. Never use the main scene or an existing player save.

const PrivatePaths = preload("res://tests/mutant_lab/private_paths.gd")
const Cast = preload("res://tests/mutant_lab/cast.gd")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
var cast := Cast.new()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not PrivatePaths.folder(args[0].simplify_path()):
		push_error("Use audit.py with an external system temporary directory.")
		quit(1)
		return
	var path := args[0].simplify_path().path_join("samples.bin")
	var actor := cast.load_actor()
	if not actor:
		push_error(cast.problem)
		quit(1)
		return
	root.add_child(actor)
	var ok := PrivatePaths.unused(path) and _measure(actor, path)
	actor.free()
	if not ok:
		push_error("Could not capture the original, shared skin palette and surfaces.")
	quit(0 if ok else 1)


func _measure(actor: Node3D, path: String) -> bool:
	var output := FileAccess.open(path, FileAccess.WRITE)
	if not output or not Streams.surface_data(output, cast.meshes):
		return false
	var player := cast.animator
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skin := cast.meshes[0].skin
	if not Streams.rest_data(output, actor, cast.skeleton, skin):
		return false
	for key in player.get_animation_list():
		var clip := player.get_animation(key)
		var name_bytes := key.to_utf8_buffer()
		output.store_32(name_bytes.size())
		output.store_buffer(name_bytes)
		player.play(key, 0.0)
		var count := ceili(clip.length * Cast.RATE - 0.0001) + 1
		output.store_32(count)
		for frame in count:
			player.seek(minf(frame / Cast.RATE, clip.length), true)
			for item in cast.meshes:
				for shape in item.get_blend_shape_count():
					if not is_zero_approx(item.get_blend_shape_value(shape)):
						push_error("Nonzero morph weights need a morph-aware comparison.")
						return false
			if not Streams.pose(output, actor, cast.skeleton, skin):
				return false
	return output.get_error() == OK
