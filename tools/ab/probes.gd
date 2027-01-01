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
		print("AB memory with no probe: ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576)
		var rooms: Array = zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false)
		for probe in rooms:
			probe.visible = true
		for i in 60:
			await tree.process_frame
		print("AB memory with ",rooms.size()," room probes: ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576," slots=",ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count"))
	step += 1
	probes.visible = on
	# The world is paused here, so open the nearest ones by hand and let them draw.
	for probe in probes.get_children():
		probe.visible = true
	for i in 24:
		await tree.process_frame
