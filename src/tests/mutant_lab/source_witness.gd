extends SceneTree
## Invoked by audit.py. Dump native streams to a temporary *private* folder
## so the independent glTF evaluator can compare every skinned vertex.

const Cast = preload("res://tests/mutant_lab/cast.gd")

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
	if not output or not _surfaces(costume.mesh, output):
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
			for i in skin.get_bind_count():
				var joint := skin.get_bind_bone(i)
				if joint < 0:
					return false
				var pose := sk.get_bone_global_pose(joint) * skin.get_bind_pose(i)
				output.store_buffer(PackedVector3Array([
					pose.basis.x, pose.basis.y, pose.basis.z, pose.origin
				]).to_byte_array())
	var ok := output.get_error() == OK
	output.close()
	return ok


func _surfaces(mesh: Mesh, output: FileAccess) -> bool:
	var seen := {}
	output.store_32(mesh.get_surface_count())
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		if not material:
			return false
		for texture: Texture2D in [material.albedo_texture, material.normal_texture,
				material.roughness_texture, material.metallic_texture]:
			if not texture or seen.has(texture):
				continue
			var file := texture.resource_name.replace(" • ", "-") + ".png"
			var key := "textures/" + file
			if not cast.catalog.files.has(key):
				return false
			var original := Image.load_from_file(cast.directory.path_join(key))
			var loaded := texture.get_image()
			if not loaded or loaded.get_size() != Vector2i(1024, 1024):
				return false
			original.convert(Image.FORMAT_RGBA8)
			loaded.convert(Image.FORMAT_RGBA8)
			if loaded.get_data() != original.get_data():
				return false
			seen[texture] = key
		var streams := mesh.surface_get_arrays(i)
		for index in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES,
				Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
			var bytes: PackedByteArray = streams[index].to_byte_array()
			output.store_32(bytes.size())
			output.store_buffer(bytes)
	return seen.size() == 9
