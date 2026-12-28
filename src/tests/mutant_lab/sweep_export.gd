extends SceneTree
## Export only to a new private location for offline collision checks.

const Arsenal = preload("res://tests/mutant_lab/arsenal.gd")
const Surface = preload("res://tests/mutant_lab/sweep_surface.gd")
const Paths = preload("res://tests/mutant_lab/private_paths.gd")
var stage := Node3D.new()
var team := Arsenal.new()


func _initialize() -> void:
	call_deferred("_run")


func _save(args: PackedStringArray) -> bool:
	if args.size() != 3 or not Paths.folder(args[2]) or not team.open(stage, args[0], args[1]):
		return false
	var paths := PackedStringArray()
	for i in team.items.size():
		var path := args[2].path_join("item-%d.bin" % i)
		if not Paths.unused(path):
			return false
		paths.append(path)
	for i in team.items.size():
		if not Surface.new().write(paths[i], team.items[i]):
			return false
	print("PASS private sweep inputs | items=", team.items.size())
	return true


func _run() -> void:
	root.add_child(stage)
	var ok := _save(OS.get_cmdline_user_args())
	team.close()
	stage.free()
	await process_frame
	if not ok:
		push_error("Check the private arsenal, digest and new output paths.")
	quit(0 if ok else 1)
