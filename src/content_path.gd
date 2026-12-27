class_name ContentPath
extends RefCounted

static func resolve(relative: String) -> String:
	if FileAccess.file_exists("res://content/" + relative):
		return "res://content/" + relative
	return ProjectSettings.globalize_path("res://../content/" + relative)
