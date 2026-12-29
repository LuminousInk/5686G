extends SceneTree

# Matched, fixed-time frames using the real dialogue lens and streamed game.
const Views = preload("stops.gd")
var folder := OS.get_environment("LIGHT_FRAMES")
var world
var game
var zone
var eye := Camera3D.new()
var failures := 0
var baseline := OS.get_environment("LIGHT_BASELINE")=="1"


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for tick in 12:
		await physics_frame
	game = zone.get_node("Game")
	world = game.corridor
	world.set_physics_process(false)
	game.player.set_physics_process(false)
	game.player.get_node("Eyes/WeaponView").hide()
	for layer in zone.find_children("*","CanvasLayer",true,false):
		layer.hide()
	zone.add_child(eye)
	eye.far = 1600.
	var shots := OS.get_cmdline_user_args()
	if shots.is_empty() or "portrait" in shots:
		var fixture := OS.get_environment("LIGHT_PORTRAIT")
		if not fixture.is_empty():
			var body: Node3D = game.conversation.dealer
			var mesh := body.get_node("Mesh") as Node3D
			var gltf := GLTFDocument.new()
			var state := GLTFState.new()
			if not mesh.visible or gltf.append_from_file(fixture,state)!=OK:
				push_error("Expected the empty dealer slot and a readable portrait fixture")
				quit(1)
				return
			# Optional private still of Rocketbox Business_Male_04 in metres.
			var model := gltf.generate_scene(state)
			if not model:
				quit(1)
				return
			body.get_node("VisualRoot").add_child(model)
			body.set_meta("eyes",1.686)
			mesh.hide()
			print("PORTRAIT fixture sha256=",FileAccess.get_sha256(fixture))
		var previous: CameraAttributes = game.player.camera.attributes
		game.player.position = game.conversation.dealer.global_position+Vector3(0,-1,2.6)
		game.conversation.focus(game.conversation.dealer)
		for tick in 45:
			await physics_frame
		if not baseline:
			var lens = game.conversation.camera.attributes
			check(lens is CameraAttributesPractical and lens.dof_blur_far_enabled
				and not lens.dof_blur_near_enabled and lens.dof_blur_amount>.1
				and is_equal_approx(lens.dof_blur_far_distance,2.54),"sharp speaker, softened distance")
			var source := zone.get_node("Sky").camera_attributes as CameraAttributesPhysical
			check(source!=null and lens.auto_exposure_enabled==source.auto_exposure_enabled
				and is_equal_approx(lens.auto_exposure_min_sensitivity,100.*pow(2.,source.auto_exposure_min_exposure_value))
				and is_equal_approx(lens.auto_exposure_max_sensitivity,100.*pow(2.,source.auto_exposure_max_exposure_value)),
				"yard exposure bounds preserved")
		await take("portrait",game.conversation.camera)
		await game.conversation.close()
		check(game.player.camera.current and game.player.camera.attributes==previous
			and game.conversation.camera.attributes==null,"return to unmodified player camera")
		if not baseline:
			var quality = GameSettings.book.quality
			for level in [0.,1.]:
				GameSettings.book.quality = level
				game.conversation.set_lens(1.)
				check(game.conversation.camera.attributes==null,"no focus on level "+str(level))
			GameSettings.book.quality = quality
	eye.make_current()
	for stop in ["seed","drumlin","relay"]:
		for shot in Views.views(stop):
			if (shots.is_empty() and shot[0] in ["seed-glass","seed-door","drumlin-wide","relay-log"]) or shot[0] in shots:
				await location(stop,shot)
	zone.queue_free()
	for tick in 3:
		await process_frame
	print("LIGHT failures=",failures)
	quit(int(failures!=0))


func location(stop: String, shot: Array) -> void:
	var spec: Dictionary = Views.DATA[stop]
	var at: Vector3 = world.sectors.location(spec.sector,[0,0,0])
	# Bookmark Y is already absolute. Only X and Z are sector offsets.
	at.y = 0.
	eye.position = at+shot[1]
	eye.look_at(at+shot[2])
	eye.fov = shot[3]
	eye.reset_physics_interpolation()
	game.player.position = eye.position
	world.refresh(eye.position)
	world.director.update(eye.position,6.)
	for tick in 6000:
		await process_frame
		if not world.sectors.busy() and not world.cities.busy():
			break
	var sector = world.sectors.loaded.get(spec.sector)
	if not sector or not sector.has_node(spec.root) or world.sectors.busy() or world.cities.busy():
		push_error("Stage the owner pack and settle "+stop)
		failures += 1
		return
	if not baseline:
		var site := sector.get_node(spec.root) as Node3D
		if stop in ["seed","drumlin"]:
			var dust := site.get_node_or_null("SuspendedDust") as FogVolume
			check(dust!=null and dust.material.density>0.,stop+" local dust")
		if stop in ["seed","relay"]:
			var painted := site.get_node_or_null("Works_enamel") as MultiMeshInstance3D
			check(painted!=null and painted.material_override.get_shader_parameter("enamel")
				and painted.material_override.get_shader_parameter("orm") is Texture2D,stop+" coated iron")
		var env: Environment = world.daylight.environment
		check(env.fog_light_color.b>env.fog_light_color.r and env.volumetric_fog_enabled
			and world.daylight.sun.shadow_enabled,stop+" warm direct light and cool haze")
	await take(shot[0],eye)
	if not baseline and shot[0]=="seed-door":
		var original := world.daylight.camera_attributes as CameraAttributesPractical
		game.conversation.set_lens(.86)
		var lens := game.conversation.camera.attributes as CameraAttributesPractical
		check(lens!=null and original!=null and lens!=original
			and not original.dof_blur_far_enabled and is_equal_approx(lens.dof_blur_far_distance,1.3)
			and is_equal_approx(original.auto_exposure_scale,lens.auto_exposure_scale),
			"outdoor close-up uses independent exposure-matched lens")
		await game.conversation.close()
		var quality = GameSettings.book.quality
		GameSettings.book.quality = 0.
		GameSettings.grade(game)
		check(not world.daylight.environment.volumetric_fog_enabled,"Low disables volume rendering")
		GameSettings.book.quality = quality
		GameSettings.grade(game)
		check(world.daylight.environment.volumetric_fog_enabled,"High restores volume rendering")


func take(id: String, camera: Camera3D) -> void:
	if not camera.current:
		failures += 1
		return
	print("SHOT ",id," at=",camera.global_position," fov=",camera.fov," quality=",GameSettings.book.quality)
	if folder.is_empty():
		return
	root.disable_3d = false
	for tick in 4:
		print("DRAW ",id," ",tick," ms=",Time.get_ticks_msec())
		RenderingServer.force_draw(true,1./60.)
		await process_frame
	var img := root.get_texture().get_image()
	var reduced := img.duplicate() as Image
	reduced.resize(32,18,Image.INTERPOLATE_BILINEAR)
	var luma := 0.
	for x in 32:
		for y in 18:
			luma += reduced.get_pixel(x,y).get_luminance()/576.
	print("FRAME ",id," mean=",luma," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if img.save_png(folder.path_join(id+".png"))!=OK or luma<.015 or luma>.94:
		failures += 1
	root.disable_3d = true
