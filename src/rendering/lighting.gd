extends RefCounted

const MODES := ["Full Hybrid Lighting", "Indirect GI Only", "Direct Sunlight Only", "Albedo / Roughness"]
var mode := 0
var env := Environment.new()
var sun := DirectionalLight3D.new()
var lamp := OmniLight3D.new()
var headlamp := SpotLight3D.new()
var exposure := CameraAttributesPhysical.new()
var headlamp_on := false
var hybrid := preload("res://rendering/hybrid.gd").new()
var surfaces: Array[MeshInstance3D] = []
var originals := []


func setup(root: Node3D, zone: Dictionary, camera: Camera3D) -> void:
	# The compatibility and mobile renderers have ordinary distance fog,
	# but not the Forward+ volumetric shader/material pipeline.
	var advanced := RenderingServer.get_current_rendering_method()=="forward_plus"
	var sky := PhysicalSkyMaterial.new()
	sky.rayleigh_coefficient = 2.5
	# Let the warm sun scatter low across the tracks without bleaching
	# the whole sky or coloring every shadow orange.
	sky.mie_coefficient = .009
	sky.mie_eccentricity = 0.82
	sky.turbidity = 10
	sky.energy_multiplier = 1.35
	sky.ground_color = Color("99674c")
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.54
	env.ambient_light_sky_contribution = .46
	env.ambient_light_color = Color("d1ccbf")
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = advanced
	env.ssao_radius = 1.45
	env.ssao_intensity = 1.7
	env.ssr_enabled = advanced
	env.glow_enabled = true
	env.glow_intensity = 0.16
	env.glow_hdr_luminance_cap = 2.4
	env.fog_enabled = true
	# Keep the first few sidings clear. Ordinary exponential fog also
	# carries the distant dust on renderers without the near volumes.
	env.fog_density = .00145
	env.fog_light_color = Color("dfbf98")
	env.fog_sky_affect = .08
	env.volumetric_fog_enabled = advanced
	env.volumetric_fog_length = 36
	env.volumetric_fog_density = .00165
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_ambient_inject = 0.12
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.sdfgi_energy = .22
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.22
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = false
	exposure.auto_exposure_enabled = advanced
	# Bound gain across the dark depot and the bright west yard.
	exposure.auto_exposure_min_exposure_value = 2.0
	exposure.auto_exposure_max_exposure_value = 4.5
	exposure.auto_exposure_speed = 1.8
	exposure.auto_exposure_scale = 1.05
	exposure.frustum_focal_length = 19
	var sky_node := WorldEnvironment.new()
	sky_node.name = "Sky"
	sky_node.environment = env
	sky_node.camera_attributes = exposure
	root.add_child(sky_node)

	sun.name = "Sun"
	sun.rotation_degrees = root.vector(zone.sun.rotation)
	sun.light_color = Color(zone.sun.color)
	sun.light_energy = zone.sun.energy
	# Static solar bounce is already in the five-bounce atlases.
	sun.light_indirect_energy = 0.0
	sun.light_angular_distance = 0.55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 64
	# Keep the high-resolution split on feet and rail ties near the player.
	sun.directional_shadow_split_1 = .13
	sun.directional_shadow_split_2 = .32
	sun.directional_shadow_split_3 = .63
	sun.directional_shadow_fade_start = .82
	sun.shadow_normal_bias = 1.25
	sun.directional_shadow_blend_splits = true
	sun.shadow_enabled = true
	sun.light_volumetric_fog_energy = 1.4
	root.add_child(sun)
	if advanced:
		for point in zone.dust:
			var volume := FogVolume.new()
			var dust := FogMaterial.new()
			dust.density = 0.012
			dust.albedo = Color("ffdab0")
			dust.edge_fade = 0.45
			volume.material = dust
			volume.size = Vector3(10,10,12)
			volume.position = root.vector(point)
			root.add_child(volume)

	lamp.name = "Amber"
	lamp.position = root.vector(zone.amber.position)
	lamp.light_color = Color(zone.amber.color)
	lamp.light_energy = zone.amber.energy
	lamp.omni_range = zone.amber.range
	lamp.shadow_enabled = true
	root.add_child(lamp)
	headlamp.name = "Headlamp"
	headlamp.position = Vector3(0.12, -0.08, -0.38)
	headlamp.spot_range = 22
	headlamp.spot_angle = 29
	headlamp.light_energy = 18
	headlamp.shadow_enabled = true
	camera.add_child(headlamp)
	for child in root.find_children("*", "MeshInstance3D", true, false):
		surfaces.append(child)
		var materials := []
		for i in child.mesh.get_surface_count():
			materials.append(child.get_active_material(i))
		originals.append(materials)
	apply_mode()


func toggle_headlamp() -> void:
	headlamp_on = not headlamp_on
	headlamp.visible = headlamp_on and mode == 0


func cycle() -> void:
	mode = (mode + 1) % MODES.size()
	apply_mode()
	print("Lighting ", mode, " — ", MODES[mode])


func apply_mode() -> void:
	var bounce := mode <= 1
	var advanced := RenderingServer.get_current_rendering_method()=="forward_plus"
	env.sdfgi_enabled = bounce and advanced
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if bounce else Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if bounce else Environment.REFLECTION_SOURCE_DISABLED
	sun.light_cull_mask = 0 if mode == 1 else 1
	sun.visible = mode != 3
	lamp.visible = mode == 0
	headlamp.visible = headlamp_on and mode == 0
	env.volumetric_fog_enabled = mode == 0 and advanced
	env.ssr_enabled = mode == 0 and advanced
	env.ssao_enabled = mode == 0 and advanced
	env.glow_enabled = mode == 0
	for i in surfaces.size():
		var instance := surfaces[i]
		for j in originals[i].size():
			var mat: StandardMaterial3D = originals[i][j]
			if mat == null:
				continue
			if mode == 3:
				var debug := ShaderMaterial.new()
				debug.shader = preload("res://rendering/inspect.gdshader")
				debug.set_shader_parameter("color", mat.albedo_color)
				debug.set_shader_parameter("value", mat.roughness)
				instance.set_surface_override_material(j, debug)
				instance.material_override = null
			else:
				instance.material_override = null
				var surface := hybrid.surface(instance,mat)
				instance.set_surface_override_material(j,surface)
				finishes[mat.resource_name] = surface
	hybrid.enable(bounce)


var finishes := {}
