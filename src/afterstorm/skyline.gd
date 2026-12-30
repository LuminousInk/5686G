extends Node3D

# The playtest host opts into this rig. The authored light inspector retains
# the same stage, atlases, materials and sun for its diagnostic views.
const Landscape = preload("landscape/coatings.gd")
const Panorama = preload("landscape/maps/evening_road_01_puresky_2k.hdr")
const ORIGINAL := [&"sky", &"ambient_light_color", &"ambient_light_sky_contribution", &"ambient_light_energy",
	&"fog_density", &"fog_light_color", &"fog_light_energy", &"fog_sky_affect", &"volumetric_fog_density",
	&"volumetric_fog_anisotropy", &"volumetric_fog_albedo", &"background_energy_multiplier"]
var game
var rig
var flash_origin := Vector3(42, 115, -129)
var coatings := Landscape.new()
var cloud_layer := ShaderMaterial.new()
var radiance := ShaderMaterial.new()
var panorama := Sky.new()
var dome := MeshInstance3D.new()
var air_mass := Vector2.ZERO
var lighting_mode := -1
var source_energy := 7.
var source_color := Color.WHITE
var original := {}
var hidden := {}
var legacy_skies := {}
var reflection_band := -1
var dust := {}
var bluffs: MeshInstance3D
var workshop := preload("landscape/workshop.gd").new()
var tankers := preload("landscape/tankers.gd").new()
var perimeter := preload("landscape/perimeter.gd").new()
var fasteners := preload("landscape/fasteners.gd").new()
var scrub := preload("landscape/scrub.gd").new()
var pendants := PackedVector3Array()
var power_progress := 0.
var sun_volumetric := 1.


func setup(session) -> void:
	name = "Skyline"
	game = session
	var zone = game.get_parent()
	var yard: Dictionary = game.data("zones/roundhouse_greybox").yard
	rig = zone.lighting
	source_energy = rig.sun.light_energy
	source_color = rig.sun.light_color
	sun_volumetric = rig.sun.light_volumetric_fog_energy
	for property in ORIGINAL:
		original[property] = rig.env.get(property)
	for volume in zone.find_children("*", "FogVolume", false, false):
		if volume.material is FogMaterial:
			dust[volume.material] = volume.material.density
	var dressing = game.get_node("YardSet")
	for item in [zone.get_node("LightProbeDummy"), zone.get_node("Yucca/Mesh"), zone.get_node("Bluffs/Mesh"),
			dressing.get_node_or_null("Bunchgrass"), dressing.get_node_or_null("Sage"), dressing.get_node_or_null("MesaWalls")]:
		if item:
			hidden[item] = item.visible
	for ball in [dressing.dome, game.director.hours.yard.dome]:
		if ball:
			legacy_skies[ball] = ball.mesh
	setup_sky()
	bluffs = preload("landscape/escarpment.gd").build(zone.get_node("Bluffs/Mesh").mesh)
	add_child(bluffs)
	workshop.build(self, yard, game.plots.plan)
	tankers.build(self, workshop.trim.skin, zone.get_node("RollingStock/Mesh"))
	perimeter.setup(game.plots, workshop.truss.skin)
	fasteners.build(self, zone, yard)
	scrub.build(self, game, yard, fasteners.rails)
	pendants = workshop.drops
	coatings.setup(game, yard)
	update_weather(1., .08, 0., 0., Vector3.ZERO, 0.)


# Give the rain, the yard materials and the listener the same roof geometry.
# Slope is XZ travel for every metre of vertical fall. One means open sky.
func exposure_at(point: Vector3, slope: Vector2 = Vector2.ZERO) -> float:
	return coatings.exposure_at(point, slope)


func bind_shelter(material: ShaderMaterial) -> void:
	coatings.bind_shelter(material)


func setup_sky() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 300.
	sphere.height = 600.
	sphere.radial_segments = 32
	sphere.rings = 16
	dome.name = "ShelfCloud"
	dome.mesh = sphere
	cloud_layer.shader = preload("landscape/shelf.gdshader")
	var water := FastNoiseLite.new()
	water.seed = 1871
	water.frequency = .027
	water.fractal_octaves = 5
	water.fractal_gain = .53
	water.fractal_lacunarity = 2.12
	water.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	# Use a single-channel field. Packed terrain compression would leave
	# large blocks in the low-frequency underside of the moving shelf.
	var turbulence := water.get_seamless_image(384, 384, false, false, .19, true)
	turbulence.generate_mipmaps()
	cloud_layer.set_shader_parameter("vapour", ImageTexture.create_from_image(turbulence))
	cloud_layer.render_priority = -100
	dome.material_override = cloud_layer
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(dome)
	radiance.shader = preload("landscape/radiance.gdshader")
	for shader in [radiance, cloud_layer]:
		shader.set_shader_parameter("panorama", Panorama)
		shader.set_shader_parameter("sun", rig.sun.global_basis.z)
	panorama.sky_material = radiance
	panorama.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	panorama.radiance_size = Sky.RADIANCE_SIZE_128


func toggle(live: bool) -> void:
	visible = live
	perimeter.toggle(live)
	for item in hidden:
		item.visible = false if live else hidden[item]
	for mat in dust:
		mat.density = .0075 if live else dust[mat]
	if live:
		coatings.bind()
		rig.env.sky = panorama
		rig.env.fog_sky_affect = .035
		rig.env.volumetric_fog_anisotropy = .54
		rig.env.volumetric_fog_albedo = Color("f3e9d3")
		rig.env.ambient_light_sky_contribution = .67
		rig.sun.light_volumetric_fog_energy = 1.06
	else:
		for property in original:
			rig.env.set(property, original[property])
		rig.sun.light_color = source_color
		rig.sun.light_energy = source_energy
		rig.sun.light_volumetric_fog_energy = sun_volumetric


func update_weather(daylight: float, cloud: float, rain: float, wetness: float, wind: Vector3, flash: float) -> void:
	if lighting_mode != rig.mode:
		lighting_mode = rig.mode
		toggle(lighting_mode == 0)
	var outside: bool = game.corridor.daylight != null
	dome.visible = not outside
	# YardSet and NightYard still animate their own visibility. Park their
	# meshes here while the storm deck owns the sky. Reassigning active
	# layer masks leaves stale light pairs on Forward+ in Godot 4.6.
	for ball in legacy_skies:
		var shape = null if visible and not outside else legacy_skies[ball]
		if ball.mesh != shape:
			ball.mesh = shape
	if not visible:
		return
	var day := clampf(daylight, 0., 1.)
	var hours: Hours = game.director.hours
	var sun_power := lerpf(.28, 1., day)
	var sun_tint := Color("9fbcff").lerp(Color("ffd39b"), day)
	var bounce := lerpf(.36, 1., day)
	if not hours.now.is_empty():
		sun_power = hours.now[5]
		sun_tint = hours.now[4].lerp(Color("ffd9b2"), .15 * day)
		bounce = hours.now[7]
	var cover := smoothstep(.12, .94, cloud)
	var strength := bounce * (1. - .60 * cover)
	var indirect := 4.29 * strength
	var current := Vector3(wetness, rain, indirect)
	var pulse := Vector4(flash_origin.x, flash_origin.y, flash_origin.z, flash) if flash > .0 else Vector4.ZERO
	coatings.update(current, wind, pulse, get_process_delta_time())
	workshop.update(day, wetness, power_progress)
	tankers.update(day, wetness, pulse)
	for iron in [fasteners.deck, fasteners.chair]:
		iron.skin.set_shader_parameter("weather", Vector3(day, wetness, power_progress))
	for iron in [fasteners.deck, fasteners.chair, workshop.truss, workshop.trim]:
		iron.skin.set_shader_parameter("sky_pulse", pulse)
	bluffs.material_override.set_shader_parameter("atmosphere", Vector3(day, cover, wetness))
	bluffs.get_child(0).material_override.set_shader_parameter("atmosphere", Vector3(day, cover, wetness))
	light(sun_power, sun_tint, cover, strength, day, rain, flash)
	# Three reflection states capture the largest changes without running a
	# real-time cubemap, or repeatedly convolving the sky for every raindrop.
	var band := clampi(roundi(cover * 2.), 0, 2)
	if band != reflection_band:
		radiance.set_shader_parameter("cover", band * .44)
		reflection_band = band
	air_mass += Vector2(wind.x, wind.z) * get_process_delta_time()
	scrub.update(game.player.global_position, wind, air_mass, wetness, get_process_delta_time())
	cloud_layer.set_shader_parameter("travel", air_mass)
	cloud_layer.set_shader_parameter("event", Vector4(day, cloud, rain, flash))
	if flash > .0:
		cloud_layer.set_shader_parameter("flash_origin", flash_origin - game.player.camera.global_position)


func light(power: float, tint: Color, cover: float, strength: float, day: float, rain: float, flash: float) -> void:
	var env: Environment = rig.env
	var sun: DirectionalLight3D = rig.sun
	sun.light_color = tint.lerp(Color("c3d5f4"), .76 * cover)
	sun.light_energy = source_energy * power * (1.03 - .96 * cover)
	env.ambient_light_color = Color("b6c9e7").lerp(Color("adbfdd"), cover)
	env.ambient_light_energy = .72 * strength + .48 * cover * day + .82 * flash
	env.background_energy_multiplier = .12 + .88 * day
	env.fog_light_color = Color("e7c99f").lerp(Color("a3b5c6"), cover)
	env.fog_light_energy = .95 * strength + .49 * flash
	env.fog_density = .00186 + .0024 * rain
	env.volumetric_fog_density = .00175 + .0013 * rain
