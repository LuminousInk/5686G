extends RefCounted

# Select at most one service profile. Ordinary desktop First Watch has the
# verified public gameplay line; an explicit owner request stays strict.
const GAMEPLAY := "res://afterstorm/current_gameplay_service_access.gd"
const STRICT := "res://afterstorm/current_service_access.gd"


static func choose(request: String, gameplay_only: String, first_watch: bool, desktop: bool, editor: bool) -> String:
	if request=="0":return ""
	if request=="1":
		if gameplay_only=="1":return GAMEPLAY if editor else ""
		return STRICT
	return GAMEPLAY if first_watch and desktop else ""


static func selected_path() -> String:
	var first_watch := OS.has_feature("owner_first_watch") or OS.get_environment("LONESTAR_FIRST_WATCH")=="1"
	var desktop := OS.get_name() in ["Windows","macOS","Linux"]
	return choose(OS.get_environment("LONESTAR_AFTERSTORM_SERVICE"),OS.get_environment("LONESTAR_AFTERSTORM_GAMEPLAY_ONLY"),first_watch,desktop,OS.has_feature("editor"))


static func wants_gameplay() -> bool:
	return selected_path()==GAMEPLAY
