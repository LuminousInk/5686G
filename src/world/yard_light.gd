class_name YardLight
extends RefCounted

# Afternoon light for the photographed yard: a low amber sun through hanging dust, and shade warm enough to belong to it.
# Shade is lit by the open sky so nothing falls to black, but the sky it is lit by is full of Texas.
const SHADE := Color("d2bd9c")
const STALL := .42


static func set_day(zone: Node3D, dressing: Node3D) -> void:
	var rig = zone.lighting
	var env: Environment = rig.env
	rig.sun.light_color = Color("ffc78a")
	rig.sun.light_volumetric_fog_energy = .9
	rig.sun.shadow_normal_bias = 1.4
	# Packaged phone Front applies its selected simple-renderer atlas in the
	# same setup transaction. Keep the existing project atlas (2048) until
	# that final choice instead of allocating a transient desktop 4096 atlas.
	var phone_front_owns_atlas := OS.has_feature("mobile") and OS.has_feature("beta") and RenderingServer.get_current_rendering_method()!="forward_plus"
	if DisplayServer.get_name()!="headless" and not phone_front_owns_atlas:
		RenderingServer.directional_shadow_atlas_set_size(4096,true)
	# The open sky lights the shade. Real-time bounce on top of baked bounce only cost memory.
	env.sdfgi_enabled = false
	env.ambient_light_sky_contribution = .35
	env.ambient_light_color = SHADE
	env.ambient_light_energy = .68
	env.ssao_intensity = 1.6
	env.fog_light_color = Color("dcb681")
	env.fog_density = .0013
	env.volumetric_fog_density = .0014
	env.volumetric_fog_albedo = Color("e8c594")
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.16
	for probe in zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false):
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = SHADE
		probe.ambient_color_energy = STALL
	# One ambient for everything: the wide fills only stand in for light off the ground, which props have no bake for.
	var fills: Array = dressing.get_children().filter(func(node): return node is OmniLight3D and node.omni_range>600)
	fills[0].light_energy = .06
	fills[1].light_energy = .22
	for dust in zone.find_children("*","FogVolume",true,false):
		dust.material.density = .014
		dust.material.albedo = Color("e6c799")


# The stalls' own share of the sky, turned down with everything else after sunset.
static func dim(zone: Node3D, level: float) -> void:
	for probe in zone.get_node("RoundhouseBays").find_children("*","ReflectionProbe",true,false):
		if probe.ambient_mode==ReflectionProbe.AMBIENT_COLOR:
			probe.ambient_color_energy = STALL*level
