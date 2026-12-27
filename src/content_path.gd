extends RefCounted

# The editor uses the checkout. A packaged PCK contains the same data under res://.
static func file(relative: String) -> String:
	if OS.has_feature("editor") and not DirAccess.dir_exists_absolute("res://content"):
		return ProjectSettings.globalize_path("res://../content/"+relative)
	return "res://content/"+relative.replace(".dialogue",".txt")
