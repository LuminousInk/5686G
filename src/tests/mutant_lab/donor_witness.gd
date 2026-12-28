extends SceneTree
## Import a pinned motion library for skeleton comparisons only. Animation-only
## GLBs can have a skin without a visible mesh. Never instance one as the actor.

const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Cast = preload("res://tests/mutant_lab/cast.gd")
const Streams = preload("res://tests/mutant_lab/native_streams.gd")
const RATE := 120.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or not Paths.folder(args[0]):
		push_error("Use donor_audit.py with an external temporary directory.")
		quit(1)
		return
	var anchor := Node3D.new()
	anchor.visible = false
	root.add_child(anchor)
	var path := args[0].path_join("samples.bin")
	var ok := Paths.unused(path) and _measure(anchor, path, args[1], args[2])
	anchor.free()
	if not ok:
		push_error("Unable to sample the specified animation library.")
	quit(0 if ok else 1)


func _measure(anchor: Node3D, path: String, file: String, digest: String) -> bool:
	var bytes := Cast.new().verify_file(file, digest)
	if bytes.is_empty():
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, "", state) != OK:
		return false
	var model := doc.generate_scene(state, RATE, false, false)
	if not model:
		return false
	anchor.add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if rigs.size() != 1 or players.size() != 1 or state.get_skins().size() != 1:
		return false
	var skin: Skin = state.get_skins()[0].godot_skin
	if not skin or skin.get_bind_count() == 0:
		return false
	var meshes: Array[MeshInstance3D] = []
	meshes.assign(model.find_children("*", "MeshInstance3D", true, false))
	var output := FileAccess.open(path, FileAccess.WRITE)
	return output and Streams.record_clips(output, anchor, rigs[0], skin, players[0], meshes, RATE)
