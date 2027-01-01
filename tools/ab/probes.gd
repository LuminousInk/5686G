extends RefCounted
func set_on(tree, zone, on: bool) -> void:
	var probes = zone.get_node("Game").town.get_node_or_null("Probes")
	if not probes:
		print("AB no probes on this renderer")
		return
	probes.visible = on
	# The world is paused here, so open the nearest ones by hand and let them draw.
	for probe in probes.get_children():
		probe.visible = true
	for i in 24:
		await tree.process_frame
