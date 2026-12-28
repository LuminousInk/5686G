extends SceneTree
## Invoked by audit.py. Dump native streams to a temporary *private* folder
## so the independent glTF evaluator can compare every skinned vertex.

const Cast = preload("res://tests/mutant_lab/cast.gd")

const Streams = preload("res://tests/mutant_lab/native_streams.gd")

var cast := Cast.new()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Use tools/characters/mutant_motion/audit.py.")
		quit(1)
		return
	for key in args.slice(1):
		var actor := cast.load_actor(key)
		if not actor:
			push_error(cast.problem)
			quit(1)
			return
		root.add_child(actor)
		var path := args[0].path_join(key + ".native")
		var ok := not FileAccess.file_exists(path) and _measure(actor, path)
		actor.free()
		if not ok:
			push_error("Native source check failed for " + key)
			quit(1)
			return
		print("NATIVE ", key, " +Z to -Z, 20 binds, 9 texture tiles, Watch and March")
	quit()


func _measure(actor: Node3D, path: String) -> bool:
	var sk: Skeleton3D = actor.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = actor.find_children("*", "AnimationPlayer", true, false)[0]
	var costume: MeshInstance3D = actor.find_children("*", "MeshInstance3D", true, false)[0]
	if not sk.global_basis.z.is_equal_approx(Vector3.FORWARD) or not sk.global_position.is_zero_approx():
		return false
	var output := FileAccess.open(path, FileAccess.WRITE)
	if not output or not Streams.surfaces(costume.mesh, output, cast):
		return false
	var skin := costume.skin
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name: String in ["Watch", "March"]:
		var clip := player.get_animation(name)
		player.play(name)
		var samples := roundi(clip.length * 30.0) + 1
		output.store_32(samples)
		for frame in samples:
			player.seek(minf(clip.length, frame / 30.0), true)
			if not Streams.pose(output, sk, skin):
				return false
	var ok := output.get_error() == OK
	output.close()
	return ok
