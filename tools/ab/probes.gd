extends RefCounted
var calls := 0
# First the street probes, then the sky reflection itself, off and on.
func set_on(tree, zone, on: bool) -> void:
	var env: Environment = zone.lighting.env
	if calls==0:
		# The private yard turns bounced light off, and with it the reflections that replace these.
		env.sdfgi_enabled = false
		print("AB ambient source=",env.ambient_light_source," energy=",env.ambient_light_energy," sky=",env.ambient_light_sky_contribution," sdfgi=",env.sdfgi_enabled," reflected=",env.reflected_light_source," occlusion=",ProjectSettings.get_setting("rendering/reflections/specular_occlusion/enabled"))
	var probes = zone.get_node("Game").town.get_node("Probes")
	if calls<2:
		for probe in probes.get_children():
			probe.visible = on
		for i in 340 if on else 4:
			await tree.process_frame
	else:
		probes.visible = false
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if on else Environment.REFLECTION_SOURCE_DISABLED
	calls += 1
