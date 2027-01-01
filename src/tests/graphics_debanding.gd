extends SceneTree

# Focused native policy + real public yard same-camera A/B/A in each existing
# preset. A/B changes only the production viewport policy, not quality or art.
const Shot = preload("res://rendering/bookmarks.gd")
var failed := 0
var passed := 0
var rows: Array[Dictionary] = []
var folder := OS.get_environment("QA_DIR")


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("DEBAND ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func policy() -> void:
	var saved := root.use_debanding
	var quality := [root.scaling_3d_scale,root.scaling_3d_mode,root.use_taa,root.msaa_3d,root.use_hdr_2d]
	var options := GameSettings.book.duplicate(true)
	var advanced := not Picture.simple()
	for level in [0,1,2,0]:
		Picture.apply_debanding(root,level)
		check(root.use_debanding==(level>=1 if advanced else saved),"actual renderer policy at level "+str(level))
	check(quality==[root.scaling_3d_scale,root.scaling_3d_mode,root.use_taa,root.msaa_3d,root.use_hdr_2d],"existing render scale, antialiasing and 2D HDR unchanged")
	check(options==GameSettings.book,"saved preferences untouched")
	root.use_debanding = saved


func run() -> void:
	policy()
	if DisplayServer.get_name()=="headless":
		check(Picture.simple(),"headless run is actual non-Forward+ policy only")
		finish()
		return
	if Picture.simple() or folder.is_empty():
		check(false,"real Forward+ display and QA_DIR required")
		finish()
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	zone.garden.apply_quality(true)
	var game = zone.get_node("Game")
	var yard = game.get_node("YardSet")
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	for child in zone.get_node("Player").get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").visible = false
	var camera := Camera3D.new()
	camera.fov = 70
	root.add_child(camera)
	camera.position = Shot.SHOTS[3][1]
	camera.look_at(Shot.SHOTS[3][2])
	camera.make_current()
	await process_frame
	var prior := int(game.visual_preset)
	var original_process: Node.ProcessMode = game.process_mode
	for preset in [0,1]:
		game.process_mode = original_process
		if not yard.request_visual_preset(preset):
			check(false,"exact original named preset available "+str(preset))
			break
		check(game.visual_preset==preset,"real selected named preset "+str(preset))
		for frame in 16:
			await process_frame
		# Freeze the scene clock for paired capture only, not gameplay settings.
		game.process_mode = Node.PROCESS_MODE_DISABLED
		zone.lighting.exposure.auto_exposure_min_exposure_value = 4.
		zone.lighting.exposure.auto_exposure_max_exposure_value = 4.
		var prefix := "claude" if preset==0 else "hyperrealism"
		var display := [root.scaling_3d_scale,root.scaling_3d_mode,root.use_taa,root.msaa_3d,root.use_hdr_2d]
		var prior_env := snapshot(zone)
		for entry in [["before",0],["after",2],["repeat",0]]:
			Picture.apply_debanding(root,entry[1])
			check(root.use_debanding==(entry[1]>=1),prefix+" native viewport "+entry[0])
			check(display==[root.scaling_3d_scale,root.scaling_3d_mode,root.use_taa,root.msaa_3d,root.use_hdr_2d],"paired display settings unchanged")
			check(prior_env==snapshot(zone),"paired environment and fixed exposure unchanged")
			for frame in 16:
				await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if not record(image,prefix+"_"+entry[0],preset):
				check(false,"native frame capture")
				break
	game.process_mode = original_process
	# Exercise actual settings route, separately from the matched pairs.
	var quality_before: float = GameSettings.book.quality
	GameSettings.book.quality = 2.
	GameSettings.grade(game)
	check(root.use_debanding,"manual High settings route")
	Picture.apply(game,0)
	check(not root.use_debanding,"automatic Low route")
	GameSettings.book.quality = quality_before
	check(yard.request_visual_preset(prior),"restore original in-memory preset")
	await process_frame
	finish()


func snapshot(zone: Node) -> Array:
	var e: Environment = zone.lighting.env
	return [e.tonemap_mode,e.tonemap_exposure,e.fog_enabled,e.fog_density,e.fog_height,e.fog_height_density,e.fog_light_color,e.fog_sky_affect,e.volumetric_fog_enabled,e.ssao_enabled,e.adjustment_enabled,e.adjustment_contrast,e.adjustment_saturation,zone.lighting.exposure.auto_exposure_min_exposure_value,zone.lighting.exposure.auto_exposure_max_exposure_value]


func record(image: Image, id: String, preset: int) -> bool:
	if image==null or image.is_empty() or image.get_size()!=Vector2i(1280,720):
		return false
	var path := folder.path_join(id+".png")
	if image.save_png(path)!=OK:
		return false
	var reduced: Image = image.duplicate()
	reduced.resize(64,36,Image.INTERPOLATE_LANCZOS)
	var energy := 0.
	for y in 36:
		for x in 64:
			energy += reduced.get_pixel(x,y).get_luminance()
	var mean := energy/2304.
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	check(mean>.01 and mean<.9,"nonblank actual frame "+id)
	check(draws>0 and draws<=2000 and tris>0 and tris<=4500000 and vram<=6000000000,"unchanged native budget bounds "+id)
	rows.append({"file":id+".png","sha256":FileAccess.get_sha256(path),"preset":preset,"deband":root.use_debanding,"mean":mean,"draw_calls":draws,"primitives":tris,"video_bytes":vram})
	return true


func finish() -> void:
	if not folder.is_empty():
		var file := FileAccess.open(folder.path_join("deband.json"),FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"passed":passed,"failed":failed,"rows":rows}))
	print("DEBAND_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)
