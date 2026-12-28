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
	return Streams.record_clips(output, actor, cast.skeleton, cast.meshes[0].skin,
		cast.animator, cast.meshes, Cast.RATE)
