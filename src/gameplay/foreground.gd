extends CanvasLayer

# A native-size foreground pass keeps first-person art clear of depth blur,
# terrain fog and temporal upscaling. Only visuals enter this small world.
# The eye, fire marker and gameplay ray remain in the main viewport.
var scene := SubViewport.new()
var pose := Node3D.new()
var key := DirectionalLight3D.new()
var flash := OmniLight3D.new()
var rig: Node3D
var remaining := 0.


func setup(mount: Node3D,lens: float) -> void:
	rig = mount
	name = "FirstPerson"
	layer = -1
	scene.own_world_3d = true
	scene.transparent_bg = true
	scene.gui_disable_input = true
	scene.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	scene.msaa_3d = Viewport.MSAA_2X
	scene.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(scene)
	scene.add_child(pose)
	var camera := Camera3D.new()
	camera.near = .013
	camera.far = 4.
	camera.fov = lens
	camera.environment = light_box()
	scene.add_child(camera)
	key.rotation_degrees = Vector3(-43.,-38.,0.)
	key.light_color = Color("ffe4bf")
	key.light_energy = 1.8
	key.light_specular = .65
	scene.add_child(key)
	var edge := DirectionalLight3D.new()
	edge.rotation_degrees = Vector3(-18.,131.,0.)
	edge.light_color = Color("d0e9ff")
	edge.light_energy = 1.1
	edge.light_specular = .72
	scene.add_child(edge)
	flash.omni_range = 1.2
	flash.light_bake_mode = Light3D.BAKE_DISABLED
	flash.hide()
	scene.add_child(flash)
	var panel := TextureRect.new()
	panel.texture = scene.get_texture()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	get_viewport().size_changed.connect(resize)
	rig.visibility_changed.connect(sync)
	resize()
	sync()


func light_box() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d6e1ed")
	env.ambient_light_energy = .58
	env.ambient_light_sky_contribution = 0.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var sky := Sky.new()
	var horizon := ProceduralSkyMaterial.new()
	horizon.sky_top_color = Color("a7c0d1")
	horizon.sky_horizon_color = Color("ffe4bf")
	horizon.ground_horizon_color = Color("bea68a")
	horizon.ground_bottom_color = Color("423529")
	sky.sky_material = horizon
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	return env


func resize() -> void:
	var size := Vector2i(get_viewport().get_texture().get_size())
	if size.x>1 and size.y>1:
		scene.size = size


func sync() -> void:
	visible = rig.is_visible_in_tree() and pose.get_child_count()>0


func mount(art: Node3D) -> void:
	art.reparent(pose,false)
	sync()


func clear() -> void:
	for child in pose.get_children():
		child.free()
	remaining = 0.
	flash.hide()
	hide()


func align(relative: Transform3D,aim: float,delta := 0.) -> void:
	if not visible:
		return
	pose.transform = relative
	var weather := rig.get_world_3d().environment
	var warmth := Color("ffe5ca")
	if weather and weather.fog_enabled:
		warmth = warmth.lerp(weather.fog_light_color,.24)
	key.light_color = warmth
	key.light_energy = 1.7+.32*aim
	remaining = maxf(0.,remaining-delta)
	flash.visible = remaining>0.


func ignite(marker: Vector3,tint: Color) -> void:
	remaining = .04
	flash.position = pose.transform*marker
	flash.light_color = tint.lerp(Color("ffbf84"),.75)
	flash.light_energy = 1.4
	flash.show()
