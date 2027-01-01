extends SceneTree

# Bounded public yard height-fog experiment only; no production default. The
# same actual authored camera, scene, preset and exposure remain across A/B/A.
const Shot = preload("res://rendering/bookmarks.gd")
var failed := 0
var passed := 0
var rows: Array[Dictionary] = []
var masks: Dictionary = {}
var folder := OS.get_environment("QA_DIR")


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("GROUND_HAZE ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1


func run() -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"actual display required for fog pilot")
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
	camera.make_current()
	await process_frame
	var prior := int(game.visual_preset)
	var env: Environment = zone.lighting.env
	var original_height := env.fog_height
	var original_density := env.fog_height_density
	check(is_zero_approx(original_density),"current authored source has no height fog")
	check(env.fog_mode==Environment.FOG_MODE_EXPONENTIAL,"authored exponential mode for physical mask estimate")
	var original_process: Node.ProcessMode = game.process_mode
	for preset in [0,1]:
		game.process_mode = original_process
		if not yard.request_visual_preset(preset):
			check(false,"exact original named preset available "+str(preset))
			break
		check(game.visual_preset==preset,"real selected named preset "+str(preset))
		for frame in 16:
			await process_frame
		var preset_height := env.fog_height
		var preset_density := env.fog_height_density
		check(env.fog_enabled and env.fog_mode==Environment.FOG_MODE_EXPONENTIAL and is_zero_approx(preset_density),"actual selected preset baseline uses authored exponential distance fog only")
		zone.lighting.exposure.auto_exposure_min_exposure_value = 4.
		zone.lighting.exposure.auto_exposure_max_exposure_value = 4.
		var prefix := "claude" if preset==0 else "hyperrealism"
		var display := [root.scaling_3d_scale,root.scaling_3d_mode,root.use_taa,root.msaa_3d,root.use_hdr_2d,root.use_debanding]
		for shot_index in [3,0]:
			game.process_mode = original_process
			camera.position = Shot.SHOTS[shot_index][1]
			camera.look_at(Shot.SHOTS[shot_index][2])
			for frame in 4:
				await process_frame
			await physics_frame
			var label := prefix+"_shot"+str(shot_index)
			masks[label] = physical_mask(camera,game,env.fog_density)
			# Sample actual settled collider state first; freeze the scene clock only during the image pair.
			game.process_mode = Node.PROCESS_MODE_DISABLED
			var prior_env := snapshot(zone)
			for entry in [["before",false],["after",true],["repeat",false]]:
				env.fog_height = 1.8 if entry[1] else preset_height
				env.fog_height_density = .018 if entry[1] else preset_density
				check(is_equal_approx(env.fog_height_density,.018 if entry[1] else preset_density) and is_equal_approx(env.fog_height,1.8 if entry[1] else preset_height),label+" native fog state "+entry[0])
				check(display==[root.scaling_3d_scale,root.scaling_3d_mode,root.use_taa,root.msaa_3d,root.use_hdr_2d,root.use_debanding],"paired display settings unchanged")
				check(prior_env==snapshot(zone),"paired other environment and fixed exposure unchanged")
				for frame in 16:
					await process_frame
				await RenderingServer.frame_post_draw
				check(prior_env==snapshot(zone),"paired other environment stable after settle")
				var image := root.get_texture().get_image()
				if not record(image,label+"_"+entry[0],preset,masks[label],camera,env):
					check(false,"native frame capture")
					break
			env.fog_height = preset_height
			env.fog_height_density = preset_density
	env.fog_height = original_height
	env.fog_height_density = original_density
	game.process_mode = original_process
	check(yard.request_visual_preset(prior),"restore original in-memory preset")
	env.fog_height = original_height
	env.fog_height_density = original_density
	check(is_equal_approx(env.fog_height,original_height) and is_equal_approx(env.fog_height_density,original_density),"restore original in-memory fog exactly")
	await process_frame
	finish()


func snapshot(zone: Node) -> Array:
	var e: Environment = zone.lighting.env
	return [e.tonemap_mode,e.tonemap_exposure,e.fog_enabled,e.fog_mode,e.fog_density,e.fog_light_color,e.fog_sky_affect,e.volumetric_fog_enabled,e.ssao_enabled,e.adjustment_enabled,e.adjustment_contrast,e.adjustment_saturation,zone.lighting.exposure.auto_exposure_min_exposure_value,zone.lighting.exposure.auto_exposure_max_exposure_value]


# Physical first-hit mask only: collision can differ from visible art. Report
# these samples as an approximate diagnostic, never as semantic segmentation.
func physical_mask(camera: Camera3D, game, density: float) -> Dictionary:
	var hit_groups := {"near_ground":[],"mid_ground":[],"high_structure":[],"far":[],"height_dominant":[]}
	var world := camera.get_world_3d().direct_space_state
	for y in range(24,696,24):
		for x in range(24,1256,24):
			var p := Vector2(x,y)
			var ray_origin := camera.project_ray_origin(p)
			var direction := camera.project_ray_normal(p)
			var query := PhysicsRayQueryParameters3D.create(ray_origin,ray_origin+direction*120.)
			if game.player is CollisionObject3D:
				var excluded: Array[RID] = []
				excluded.append(game.player.get_rid())
				query.exclude = excluded
			var hit := world.intersect_ray(query)
			if hit.is_empty():
				continue
			var distance := ray_origin.distance_to(hit.position)
			# Godot 4.6.3 fog shader chooses max(distance, height), not sum.
			var height_factor := 1.-exp(minf(0.,(hit.position.y-1.8)*.018))
			var distance_factor := 1.-exp(-distance*density)
			if height_factor-distance_factor>.005:
				hit_groups.height_dominant.append([x,y])
			var group := ""
			if hit.normal.y>.65 and absf(hit.position.y)<=.5:
				group = "near_ground" if distance<18. else "mid_ground" if distance<35. else "far"
			elif hit.position.y>=2.5 and distance>8.:
				group = "high_structure"
			elif distance>=35.:
				group = "far"
			if not group.is_empty():
				hit_groups[group].append([x,y])
	return hit_groups


func record(image: Image, id: String, preset: int, mask: Dictionary, camera: Camera3D, env: Environment) -> bool:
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
	var samples := {}
	for group in mask:
		var values: Array = []
		for p in mask[group]:
			var c := image.get_pixel(p[0],p[1])
			values.append([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.)])
		samples[group] = values
	rows.append({"file":id+".png","sha256":FileAccess.get_sha256(path),"preset":preset,"height_active":id.ends_with("_after"),"fog_height":env.fog_height,"fog_height_density":env.fog_height_density,"base_distance_density":env.fog_density,"camera_pos":[camera.global_position.x,camera.global_position.y,camera.global_position.z],"camera_z":[camera.global_basis.z.x,camera.global_basis.z.y,camera.global_basis.z.z],"fov":camera.fov,"mean":mean,"draw_calls":draws,"primitives":tris,"video_bytes":vram,"physical_sample_rgb8":samples})
	return true


func finish() -> void:
	if not folder.is_empty():
		var file := FileAccess.open(folder.path_join("ground_haze.json"),FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"passed":passed,"failed":failed,"rows":rows,"mask_groups":masks,"candidate_height":1.8,"candidate_density":.018}))
	print("GROUND_HAZE_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)
