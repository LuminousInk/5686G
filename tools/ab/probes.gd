extends RefCounted
var calls := 0
# Four tries at the same view, with a mirror ball in the road:
# the street probes as built, drawn always, seeing every layer, and sky reflection off.
func set_on(tree, zone, on: bool) -> void:
	var probes = zone.get_node("Game").town.get_node("Probes")
	if calls==0:
		var ball := MeshInstance3D.new()
		ball.mesh = SphereMesh.new()
		ball.scale = Vector3.ONE*2
		var chrome := StandardMaterial3D.new()
		chrome.metallic = 1
		chrome.roughness = .05
		ball.material_override = chrome
		zone.add_child(ball)
		ball.global_position = Vector3(135,zone.get_node("Game").town.streets.height(135,83.6)+1.2,83.6)
	var go := calls/2
	calls += 1
	probes.visible = on
	for probe in probes.get_children():
		probe.visible = true
		if go>=1:
			probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		if go>=2:
			probe.cull_mask = 0xFFFFF
	if go==3:
		zone.lighting.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	for i in 130 if on else 4:
		await tree.process_frame
	if on:
		var eye: Vector3 = tree.root.get_camera_3d().global_position
		print("AB try ",go," reflected=",zone.lighting.env.reflected_light_source," ssr=",zone.lighting.env.ssr_enabled," sky=",zone.lighting.env.background_mode)
		for probe in probes.get_children():
			if probe.global_position.distance_to(eye)<40:
				print("AB probe at ",probe.global_position.snappedf(.1)," size ",probe.size," seen=",probe.is_visible_in_tree()," layers=",probe.layers," mask=",probe.reflection_mask," tree=",probe.is_inside_tree())
