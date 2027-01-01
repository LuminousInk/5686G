extends SceneTree

# Optional normal-start launcher. Observe each new corridor before the first
# travel request. Never patch the desk, stream, forecourt pack or project.
const Town = preload("res://world/taylor/company_town.gd")
const Corridor = preload("res://world/corridor.gd")


func _initialize() -> void:
	start.call_deferred()


func start() -> void:
	node_added.connect(entering)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		push_error("Cannot open the game's configured starting scene")
		quit(2)


func entering(node: Node) -> void:
	if node.get_script()==Corridor:
		node.ready.connect(Town.bind_site.bind(node),CONNECT_ONE_SHOT)
