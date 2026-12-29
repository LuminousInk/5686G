class_name YardLight
extends RefCounted

# Afternoon light for the photographed yard: a sun near white, shade filled by blue sky, clear air.
# The old heavy orange came from three things: a deep amber sun, bounce read at full saturation, and
# stalls whose probes cancelled the sky altogether.
const SHADE := Color("b4c0cf")
const STALL := .55


static func set_day(zone: Node3D, dressing: Node3D) -> void:
	var rig = zone.lighting
	var env: Environment = rig.env
	rig.sun.light_color = Color("ffdfba")
	rig.sun.light_volumetric_fog_energy = .5
	rig.sun.shadow_normal_bias = 1.4
	if DisplayServer.get_name()!="headless":
		RenderingServer.directional_shadow_atlas_set_size(4096,true)
	# The open sky lights the shade. Real-time bounce on top of baked bounce only cost memory.
	env.sdfgi_enabled = false
	env.ambient_light_sky_contribution = .85
	env.ambient_light_color = SHADE
	env.ambient_light_energy = 1.35
	env.ssao_intensity = 1.6
	env.fog_light_color = Color("c3c7c6")
	env.fog_density = .0007
	env.volumetric_fog_density = .0006
	env.volumetric_fog_albedo = Color("e6dccb")
	env.adjustment_saturation = .96
	env.adjustment_contrast = 1.03
	for probe in zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false):
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = SHADE
		probe.ambient_color_energy = STALL
	# One ambient for everything: the wide fills only stand in for light off the ground, which props have no bake for.
	var fills: Array = dressing.get_children().filter(func(node): return node is OmniLight3D and node.omni_range>600)
	fills[0].light_energy = .06
	fills[1].light_energy = .22
	for dust in zone.find_children("*","FogVolume",true,false):
		dust.material.density = .006
		dust.material.albedo = Color("e4dac8")


# The stalls' own share of the sky, turned down with everything else after sunset.
static func dim(zone: Node3D, level: float) -> void:
	for probe in zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false):
		if probe.ambient_mode==ReflectionProbe.AMBIENT_COLOR:
			probe.ambient_color_energy = STALL*level
