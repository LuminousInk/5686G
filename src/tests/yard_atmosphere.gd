extends SceneTree

# Godot 4.6.3. Run with LONESTAR_FIRST_WATCH=1, LONESTAR_FRONT=1 and a
# fresh XDG_DATA_HOME. Use -- --sky-only for an isolated real shader draw.
const Historical = preload("res://rendering/hyperrealism_preset.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("ATMOSPHERE ", "PASS " if ok else "FAIL ",label)
	if ok:
		passed += 1
	else:
		failed += 1


func run() -> void:
	if "--sky-only" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			check(false,"a real rendering device is required for --sky-only")
		else:
			await draw_sky()
	else:
		await opening()
	print("ATMOSPHERE_RESULT passed=%d failed=%d" % [passed,failed])
	quit(1 if failed else 0)


func opening() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT) or FileAccess.file_exists(GameSettings.FILE):
		check(false,"fresh isolated user directory required")
		return
	# Exercise Front's saved Low level even when GameSettings still reads High.
	var config := ConfigFile.new()
	config.set_value("video","level",0)
	if config.save(GameSettings.FILE)!=OK or change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		check(false,"load configured main scene")
		return
	await scene_changed
	await process_frame
	var host = current_scene
	if not host.startup or not Front.wanted():
		check(false,"First Watch and Front required")
		return
	var title = host.startup.title
	title.activate("settings")
	title.options.activate("+visual_preset")
	title.options.activate("back")
	title.activate("new")
	for i in 30000:
		await process_frame
		if is_instance_valid(host.game) and host.game.watch and not host.menu.loading:
			break
	var game = host.game
	if not is_instance_valid(game) or not game.watch or host.menu.loading:
		check(false,"First Watch New game arrives")
		return
	var rig = game.get_parent().lighting
	var hours: Hours = game.director.hours
	var watch = game.watch
	var yard: YardSet = game.get_node("YardSet")
	check(watch.opening.phase=="treatment" and hours.goal=="night","medical opening at night")
	check(game.visual_preset==1 and yard.historical_sky.applied,"title preset reaches the session")
	check(is_equal_approx(rig.env.background_energy_multiplier,.12),"alternate sky is already dark while treatment pauses the world")
	check(hours.yard.dome.visible!=Historical.full_render(),"correct night dome before Get up")
	check(night_grade(rig.env,hours,false),"Afterstorm opens with the original night grade")
	watch.sub.activate("advance")
	watch.sub.activate("advance")
	watch.opening.tick(2.)
	await process_frame
	await process_frame
	check(not paused and root.get_camera_3d()==game.player.camera,"Get up returns the player's camera")
	check(yard.historical_owns_sky()==Historical.full_render() and hours.yard.dome.visible!=Historical.full_render(),"one night sky owner")
	switch_preset(watch,"-")
	await process_frame
	await process_frame
	var authored: float = game.data("zones/roundhouse_greybox").sun.energy
	check(game.visual_preset==0 and rig.env.sky.sky_material is PhysicalSkyMaterial and hours.yard.dome.visible,"pause returns to Claude")
	check(is_equal_approx(rig.sun.light_energy,authored*Hours.LOOKS.night[5]) and rig.sun.light_color.b>rig.sun.light_color.r,"moon key uses authored daylight baseline")
	check(is_equal_approx(rig.exposure.auto_exposure_min_exposure_value,3.65) and is_equal_approx(rig.exposure.auto_exposure_scale,.87),"host exposure survives title preset")
	check(rig.env.fog_light_color.b>rig.env.fog_light_color.r and is_equal_approx(rig.env.ambient_light_energy,hours.ambient*hours.filled),"cool haze and night fill")
	check(night_grade(rig.env,hours,true),"Claude separates dark freight without lifting black or bright lamps")
	var storm: Weather = game.storm
	var clear := look(rig)
	check(storm.begin(30.),"storm starts")
	var sky: StormSky = storm.parts[0]
	check(sky.cheap and sky.wall.mesh is ArrayMesh and not sky.murk and sky.billow.width==48,"Low shell and smaller noise volume")
	for level in [1,2,0]:
		game.front.level = level
		game.front.apply()
		await process_frame
		await process_frame
		var simple: bool = Picture.simple() or level==0
		var correct: bool = sky.wall.mesh is ArrayMesh if simple else sky.paint.get_shader_parameter("steps")==[0,30,44][level]
		check(correct and sky.cheap==simple and (sky.murk!=null)==(not simple and level==2) and storm.parts[0]==sky,"active storm follows level %d without restart" % level)
		if level==2:
			storm.seek(35.)
			await process_frame
			await process_frame
			if not simple:
				check(sky.murk.visible and is_equal_approx(rig.env.volumetric_fog_length,62.),"High borrows the volume inside the wall")
	check(is_equal_approx(rig.env.volumetric_fog_length,clear[6]) and is_equal_approx(rig.env.volumetric_fog_density,clear[7]),"Low returns the volume during the storm")
	check(storm.phase==Weather.Phase.INSIDE and Weather.sight<1. and rig.env.fog_density>clear[2] and sky.veil.visible,"storm still obscures vision")
	switch_preset(watch)
	check(GameSettings.visual_pending and game.visual_preset==0,"defer preset during Weather")
	storm.settle(false)
	await process_frame
	await process_frame
	check(game.visual_preset==1 and not GameSettings.visual_pending and Weather.sight==1.,"calm applies pending choice")
	check(night_grade(rig.env,hours,false),"queued Afterstorm restores the original night grade")
	switch_preset(watch,"-")
	await process_frame
	await process_frame
	var after := look(rig)
	check(range(clear.size()).all(func(i):return StormLoan.same(clear[i],after[i])),"Claude light, fog and lamps restored")
	check(night_grade(rig.env,hours,true),"Claude shadow detail returns with the preset")


func night_grade(env: Environment, hours: Hours, lifted: bool) -> bool:
	var lut := env.adjustment_color_correction as GradientTexture1D
	if not lut or hours.now.is_empty():
		return false
	var black: Color = hours.now[2]
	var white: Color = hours.now[3]
	for point in [0.,.3,.6,1.]:
		if not lut.gradient.sample(point).is_equal_approx(black.lerp(white,point)):
			return false
	var expected := black.lerp(white,.065)
	if lifted:
		expected += Color(.028,.028,.028,0.)
	return lut.gradient.sample(.065).is_equal_approx(expected)


func switch_preset(watch, way := "+") -> void:
	watch.take_break()
	watch.pause.activate("settings")
	watch.pause.options.activate(way+"visual_preset")
	watch.pause.options.activate("back")
	watch.pause.activate("resume")


func look(rig) -> Array:
	return [rig.sun.light_energy,rig.sun.light_color,rig.env.fog_density,rig.env.fog_light_color,rig.env.fog_light_energy,
		rig.env.ambient_light_energy,rig.env.volumetric_fog_length,rig.env.volumetric_fog_density,rig.lamp.light_energy]


func sample() -> Array[Color]:
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	return [image.get_pixel(image.get_width()/2,image.get_height()/2),image.get_pixel(image.get_width()/2,image.get_height()/5)]


# The optional photographed freight set isn't required to draw the actual
# procedural dome. Read the framebuffer, never count headless loads as draws.
func draw_sky() -> void:
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 300.
	ball.height = 600.
	var mat := ShaderMaterial.new()
	dome.mesh = ball
	dome.material_override = mat
	root.add_child(dome)
	root.add_child(Camera3D.new())
	mat.shader = preload("res://world/yard_sky.gdshader")
	mat.set_shader_parameter("sun",Vector3(.46,.34,-.78))
	var day := await sample()
	check(day[0].r>day[0].b and day[1].b>day[1].r,"warm horizon, cooler upper sky")
	mat.set_shader_parameter("hour",Vector3(.60,.36,.32))
	for low in [false,true]:
		mat.set_shader_parameter("low_detail",low)
		var evening := await sample()
		check(evening[0].g<day[0].g-.12 and evening[1].r>evening[1].b,"hour tint with low detail = %s" % low)
	mat.shader = preload("res://story/night_sky.gdshader")
	mat.set_shader_parameter("amount",1.)
	var night := await sample()
	check(night[0].b>night[0].r and night[0].b>night[1].b+.07,"night skyline separates from zenith")
	mat.shader = preload("res://weather/veil.gdshader")
	mat.set_shader_parameter("washed",.9)
	var washed := await sample()
	check(washed[0].r>washed[0].b and washed[0].r>night[0].r+.15,"storm veil draws above horizon")
	# A depth probe at eight metres must remain in front of the veil, even
	# with the different far clip value on Compatibility.
	var probe := MeshInstance3D.new()
	probe.mesh = QuadMesh.new()
	probe.position.z = -8.
	var green := StandardMaterial3D.new()
	green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	green.albedo_color = Color.GREEN
	probe.material_override = green
	root.add_child(probe)
	var covered := await sample()
	check(covered[0].g>.8 and covered[0].r<.1,"storm veil respects foreground depth")
