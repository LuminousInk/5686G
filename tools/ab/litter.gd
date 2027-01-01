extends RefCounted
func set_on(_tree, zone, on: bool) -> void:
	zone.get_node("Game").town.get_node("Litter").visible = on
