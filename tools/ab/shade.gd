extends RefCounted
func set_on(tree, zone, on: bool) -> void:
	var game = zone.get_node("Game")
	var shade = game.get_node_or_null("GroundShade")
	if not shade:
		print("AB no shade on this renderer")
		return
	# Time stands still in this tool, so ask for the rows by hand.
	shade.gather()
	shade.tick = 6
	shade.draw()
	shade.visible = on
	print("AB shade rows=",shade.multimesh.visible_instance_count)
