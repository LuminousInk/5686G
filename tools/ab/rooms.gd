extends RefCounted
# The roundhouse's own room probes, shut and then open.
func set_on(tree, zone, on: bool) -> void:
	var rooms: Array = zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false)
	for probe in rooms:
		probe.visible = on
	# Nine probes take turns, fifty-four frames each.
	for i in 560 if on else 4:
		await tree.process_frame
	print("AB ",rooms.size()," room probes open=",on," slots=",ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count")," memory=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576)
