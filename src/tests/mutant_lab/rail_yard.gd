extends RefCounted
## Use the shipped Roundhouse as a scale and lighting reference without loading
## the desktop, game session, travel, other actors or any player's save.

const Depot = preload("res://architecture/depot.glb")
const ZONE := "content/zones/roundhouse_greybox.json"
const Hybrid = preload("res://rendering/hybrid.gd")
const SUBJECT_LAYER := 2


static func build(root: Node3D, omit := PackedStringArray()) -> void:
	var path := "res://" + ZONE
	if OS.has_feature("editor") and not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path("res://../" + ZONE)
	var zone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var library := Depot.instantiate()
	var lit := DisplayServer.get_name() != "headless"
	var surfaces = Hybrid.new() if lit else null
	for id: String in zone.architecture:
		if id in omit:
			continue
		var part: Dictionary = zone.architecture[id]
		var source := library.find_child(part.mesh, true, false) as MeshInstance3D
		var item := MeshInstance3D.new()
		item.mesh = source.mesh.duplicate() if lit else source.mesh
		item.name = id
		item.position = Vector3(part.position[0], part.position[1], part.position[2])
		item.rotation_degrees.y = part.get("yaw", 0.0)
		root.add_child(item)
		if part.collision:
			item.create_trimesh_collision()
		if lit:
			# Only set atlas keys and material overrides on lab-owned objects.
			item.mesh.set_meta("atlas", part.mesh)
			for index in item.mesh.get_surface_count():
				var material := item.mesh.surface_get_material(index).duplicate()
				item.set_surface_override_material(index, surfaces.surface(item, material))
	library.free()
	_light(root)


static func _light(root: Node3D) -> void:
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("214e70")
	sky.sky_horizon_color = Color("e3c7a7")
	sky.sky_curve = 0.14
	sky.ground_bottom_color = Color("61453b")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.sun_angle_max = 12.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_energy_multiplier = 1.08
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.93
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.28
	env.ambient_light_energy = 0.65
	env.ambient_light_color = Color("a0bbdb")
	env.fog_enabled = true
	env.fog_light_color = Color("9bacae")
	env.fog_density = 0.010
	env.fog_sky_affect = 0.04
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_intensity = 2.2
		env.ssao_radius = 0.6
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-18, -63, 0)
	sun.light_color = Color("ffd4a1")
	sun.light_energy = 3.8
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 0.75
	root.add_child(sun)
	# A cool shoulder highlight separates the costume from the sunlit yard.
	var rim := DirectionalLight3D.new()
	rim.light_cull_mask = SUBJECT_LAYER
	rim.rotation_degrees = Vector3(-22, 137, 0)
	rim.light_color = Color("d0efff")
	rim.light_energy = 1.6
	# A broad bounce contributes diffuse light. Keep one sun in the sky.
	rim.light_specular = 0.0
	rim.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	root.add_child(rim)
