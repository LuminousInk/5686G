extends RefCounted
## Independent camera and local lighting controls in the isolated test scene.
## Keep the observer on the platform side of the existing walls.

const Yard = preload("res://tests/mutant_lab/rail_yard.gd")
const Roster = preload("res://tests/mutant_lab/lineup_roster.gd")
# Clear concrete between the two sidings and in front of the switch gear.
const MARK := Vector3(0.0, 0.0, 12.5)
var camera: Camera3D
var edge: DirectionalLight3D
var env: Environment
var key: DirectionalLight3D
var rim: DirectionalLight3D
var dusk := true
var turn := 0.0
var zoom := 0.0
var height := 0.0


func prepare(stage: Node3D) -> void:
	camera = Camera3D.new()
	edge = DirectionalLight3D.new()
	Yard.build(stage)
	# Only the detached review copy has a camera in the service lane.
	# Keep its foreground equipment and foliage out of the sightline.
	for id in ["Services", "Yucca"]:
		var foreground := stage.get_node_or_null(NodePath(id)) as MeshInstance3D
		if foreground:
			foreground.hide()
	var world := stage.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
	env = world.environment
	var lights := stage.find_children("*", "DirectionalLight3D", true, false)
	key = lights[0]
	rim = lights[1]
	edge.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	edge.light_cull_mask = Yard.SUBJECT_LAYER
	edge.rotation_degrees = Vector3(-17, 47, 0)
	edge.light_color = Color("bbd1fc")
	stage.add_child(edge)
	stage.add_child(camera)
	camera.current = true
	camera.near = 0.05
	camera.far = 105
	lighting(true)


func lighting(late: bool) -> void:
	dusk = late
	edge.light_energy = 0.84 if late else 0.32
	env.background_energy_multiplier = 0.39 if late else 1.08
	env.ambient_light_color = Color("7190ac" if late else "a0bbdb")
	env.ambient_light_energy = 0.49 if late else 0.65
	env.ambient_light_sky_contribution = 0.12 if late else 0.28
	env.fog_density = 0.019 if late else 0.010
	env.fog_sky_affect = 0.56 if late else 0.04
	env.fog_light_color = Color("687886" if late else "9bacae")
	env.fog_light_energy = 0.45 if late else 1.0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.glow_enabled = late
		env.glow_intensity = 0.71
		env.glow_strength = 1.13
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.18
	key.rotation_degrees = Vector3(-19.0, -52.0, 0.0) if late else Vector3(-18, -63, 0)
	key.light_color = Color("ffad6c" if late else "ffd4a1")
	key.light_energy = 2.26 if late else 3.8
	rim.rotation_degrees = Vector3(-22, 124, 0) if late else Vector3(-22, 137, 0)
	rim.light_color = Color("82cbff" if late else "d0efff")
	rim.light_energy = 3.4 if late else 1.6


func reset() -> void:
	turn = 0.0
	zoom = 0.0
	height = 0.0


func frame(roster: Roster, extent: Vector2) -> void:
	var aspect := maxf(0.35, extent.x / maxf(extent.y, 1.0))
	var count := 1 if roster.solo else roster.members.size()
	var margin := 2.55 if count == 8 else 0.55
	var span := maxf(5.18, (Roster.GAP * count + margin) / aspect)
	if aspect < 1.0:
		# Allow for a second row of controls on short portrait screens.
		span = maxf(span, lerpf(5.18, 6.48, smoothstep(0.56, 1.0, aspect)))
	var distance := clampf(span * 1.26, 5.75, 7.45 if roster.solo else 16.0)
	var target := Vector3(0, 1.77, 0)
	var eye := Vector3(0, 1.47, distance)
	if roster.solo:
		var body := roster.members[roster.selected].body
		body.rotation.y = PI + turn
		# Keep framing predictable on a touch screen. A vertical drag adjusts
		# the point of interest even at maximum magnification.
		var focus := smoothstep(0.0, 1.0, zoom)
		span = lerpf(span, maxf(0.78, 0.57 / aspect), focus)
		target.y = clampf(lerpf(target.y, 2.79, focus) + height, 0.10, 3.36)
		eye.z = lerpf(distance, 2.05, focus)
		eye.y = target.y - lerpf(0.28, 0.035, focus)
	camera.global_position = MARK + eye
	camera.look_at(MARK + target)
	camera.fov = clampf(rad_to_deg(2.0 * atan(0.5 * span / eye.z)), 15.0, 127.0)
