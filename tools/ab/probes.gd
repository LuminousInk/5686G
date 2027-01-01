extends RefCounted
var calls := 0
func set_on(tree, zone, on: bool) -> void:
	var probes = zone.get_node("Game").town.get_node_or_null("Probes")
	if not probes:
		return
	if calls==0:
		# Drawn once: six faces, then every blur step of every face, one a frame and one probe at a time.
		for probe in probes.get_children():
			probe.visible = true
		for i in 480:
			await tree.process_frame
	calls += 1
	# Hiding one gives up its slot, so they are turned down instead.
	for probe in probes.get_children():
		probe.intensity = 1.0 if on else 0.0
	for i in 480:
		await tree.process_frame
