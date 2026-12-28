extends SceneTree
## After importing a host checkout, load the lab's scripts and scenes with
## that host's global classes. Do not start scenes or read any private files.

const LAB := "res://tests/mutant_lab"
var failures := PackedStringArray()
var names := {}
var scripts: Array[Script] = []
var scenes := 0


func _script(path: String) -> void:
	var code := load(path) as GDScript
	if not code or not code.can_instantiate():
		failures.append("unavailable script " + path)
		return
	# A local alias can be valid in an expression while a typed variable
	# or an 'is' check resolves to the host's class of the same name.
	var aliases := code.get_script_constant_map()
	for key in aliases:
		if names.has(key) and aliases[key] is Script:
			failures.append("%s shadows %s from %s" % [path, key, names[key]])
	scripts.append(code)


func _initialize() -> void:
	for entry in ProjectSettings.get_global_class_list():
		names[entry["class"]] = entry.path
	for file in DirAccess.get_files_at(LAB):
		var path := LAB.path_join(file)
		if file.get_extension() == "gd":
			_script(path)
		elif file.get_extension() == "tscn":
			var scene := load(path) as PackedScene
			if not scene or not scene.can_instantiate():
				failures.append("unavailable scene " + path)
			else:
				scenes += 1
	if scripts.size() < 2 or scenes == 0:
		failures.append("incomplete lab source tree")
	if failures.is_empty():
		print("PASS lab load | scripts=", scripts.size(), " scenes=", scenes)
	else:
		printerr("FAIL lab load ", failures)
	quit(int(not failures.is_empty()))
