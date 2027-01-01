extends RefCounted
var step := 0
func set_on(tree, zone, on: bool) -> void:
	var probes = zone.get_node("Game").town.get_node_or_null("Probes")
	if not probes:
		print("AB no probes on this renderer")
		return
	if step==0:
		# What the roundhouse's own room probes cost before any street has one.
		probes.visible = false
		for probe in probes.get_children():
			probe.visible = false
	step += 1
	probes.visible = on
	# The world is paused here, so open the nearest ones by hand and let them draw.
	for probe in probes.get_children():
		probe.visible = true
	# Probes take turns, a face or a blur step each frame.
	for i in 260 if on else 4:
		await tree.process_frame
	print("AB memory ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576)
