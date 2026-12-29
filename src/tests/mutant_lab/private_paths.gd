extends RefCounted
## Guard against accidentally sending private lab I/O to a project, Git tree,
## virtual Godot path or linked directory. Use the real path on this machine.


static func external(path: String) -> bool:
	if not path.is_absolute_path() or "://" in path or path != path.simplify_path():
		return false
	var checkout := ProjectSettings.globalize_path("res://..").simplify_path().to_lower()
	var current := path
	while not current.is_empty():
		if current.to_lower() == checkout:
			return false
		var parent := current.get_base_dir()
		if parent == current or parent.is_empty():
			break
		var directory := DirAccess.open(parent)
		if not directory or directory.is_link(current.get_file()):
			return false
		if directory.dir_exists(".git") or directory.file_exists(".git"):
			return false
		current = parent
	return true


static func folder(path: String) -> bool:
	return external(path) and DirAccess.dir_exists_absolute(path)


static func unused(file: String) -> bool:
	return external(file) and not FileAccess.file_exists(file) and not DirAccess.dir_exists_absolute(file)
