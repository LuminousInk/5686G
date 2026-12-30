extends SceneTree

# Run with Godot 4.6 compiled for the game. Keep the clip data outside the project.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var source = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var lib := AnimationLibrary.new()
	for record in source:
		var clip := Animation.new()
		clip.resource_name = record.name
		clip.length = record.duration
		clip.step = 1./record.fps
		clip.loop_mode = Animation.LOOP_LINEAR if record.loop else Animation.LOOP_NONE
		for target in record.tracks:
			var hips: bool = target == "position"
			var idx := clip.add_track(Animation.TYPE_POSITION_3D if hips else Animation.TYPE_ROTATION_3D)
			var site: String = "Hips" if hips else target
			clip.track_set_path(idx,NodePath("Skeleton3D:"+site))
			for entry in record.tracks[target]:
				var at: float = entry[0]/record.fps
				if hips:
					clip.position_track_insert_key(idx,at,Vector3(entry[1],entry[2],entry[3]))
				else:
					var q := Quaternion(entry[1],entry[2],entry[3],entry[4]).normalized()
					clip.rotation_track_insert_key(idx,at,q)
		lib.add_animation(record.name,clip)
	var err := ResourceSaver.save(lib,args[1],ResourceSaver.FLAG_COMPRESS)
	print("Converted ",lib.get_animation_list().size()," clips to ",args[1]," status ",err)
	quit(err)
