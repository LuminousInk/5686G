extends SceneTree

# Quaternius UAL Standard, CC0. Optional local, animation-only bake.
# godot --headless --path src -s ../tools/first_watch/bake_stances.gd -- /abs/UAL1_Standard.glb /abs/UAL2_Standard.glb
# Pass - in place of either donor to bake only the other one.
# Keep donor scenes outside res://. Only the two small native motion libraries
# belong in the ignored archive. Existing local assets are never overwritten.
const SOURCES := [
	["Pistol_Idle_Loop","69591853d817488edaa8fd9bf8fc1d821eaeaf789f8627b3cd23b41c4ed67997","female"],
	["Walk_Carry_Loop","8cee20ab1bc55130092447e810e26df22dd2803eccc54f52137a7d54d7ab88a8","male"]]
const STANCE = preload("res://first_watch/actors/watch_stance.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=SOURCES.size() or (args[0]=="-" and args[1]=="-"):
		print("Supply the original Unreal-Godot Standard GLBs, UAL1 then UAL2. Use - to skip one.")
		quit(2)
		return
	var outputs := {}
	for i in SOURCES.size():
		if args[i]=="-":
			continue
		var row: Array = SOURCES[i]
		var path: String = STANCE.LIBRARY % row[2]
		if FileAccess.file_exists(path) or not FileAccess.file_exists(args[i]) or FileAccess.get_sha256(args[i])!=row[1]:
			print("Refusing existing output or mismatched donor for ",row[0])
			quit(2)
			return
		var motion := extract(args[i],row[0],row[2])
		if not motion:
			print("Cannot map ",row[0])
			quit(2)
			return
		var library := AnimationLibrary.new()
		library.add_animation(row[0],motion)
		outputs[path] = library
	for path in outputs:
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))!=OK or ResourceSaver.save(outputs[path],path)!=OK:
			print("Cannot save ",path,". Use - for any donor already baked when retrying.")
			quit(2)
			return
		print("WATCH_BAKE ",path," ",outputs[path].get_animation_list())
	quit()


func extract(path: String, id: String, form: String) -> Animation:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path,state)!=OK:
		return null
	var source := doc.generate_scene(state)
	if not source:
		return null
	var scene := load("res://first_watch/actors/"+form+".glb") as PackedScene
	if not scene:
		source.free()
		return null
	var actor := scene.instantiate()
	var skeleton := actor.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	var donor := source.get_node_or_null("Armature/Skeleton3D") as Skeleton3D
	var player := source.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var clip: Animation
	if skeleton and donor and player and player.has_animation(id):
		clip = retarget(player.get_animation(id),donor,skeleton)
	actor.free()
	source.free()
	return clip


# Keep the optional command-line bake behavior; native mapping is shared
# with the focused source-only retarget witness.
func retarget(source: Animation, donor: Skeleton3D, target: Skeleton3D) -> Animation:
	return preload("res://first_watch/actors/stance_retarget.gd").retarget(source,donor,target)
