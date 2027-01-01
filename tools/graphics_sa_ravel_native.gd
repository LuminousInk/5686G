extends SceneTree

# Material-only public A/B. Inject the exact reviewed Antone survey data in
# this disposable terrain shader, NOT the live V2 generation/provider gate.
# Keep source terrain geometry, lights, camera, maps and all other uniforms.
const Survey = preload("res://world/cities/survey.gd")
const Plan = preload("res://world/cities/plan.gd")
const V2Grade = preload("res://world/south/antone/v2/grade.gd")
const Dispatch = preload("res://world/south/antone/dispatch.gd")
const Roads = preload("res://world/south/roads.gd")
const FIXED := "float edge = min(1.,(1.-verge)+.87*fringe)*smoothstep(.018,.18,apron_mask);"
const QA := "float edge = min(1.,(1.-verge)+.87*fringe)*(qa_ravel_fix ? smoothstep(.018,.18,apron_mask) : 1.);"
const EYE := Vector3(-820.52,39.1,7716.35)
const AIM := Vector3(-910.59,-7.03,7620.12)
const SIZE := Vector2i(960,540)
var folder := OS.get_environment("QA_DIR")
var failed := 0
var passed := 0
var rows: Array[Dictionary] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("SA_RAVEL ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1
	return ok


func run() -> void:
	if not check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility" and not folder.is_empty(),"actual Compatibility display; private owner packs absent by launch"):
		finish()
		return
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	var world = game.corridor
	world.set_physics_process(false)
	game.hud.hide()
	zone.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	for child in zone.get_node("Player").get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").visible = false
	var camera := Camera3D.new()
	camera.fov = 51
	root.add_child(camera)
	camera.global_position = game.town.to_global(EYE)
	camera.look_at(game.town.to_global(AIM))
	camera.make_current()
	await process_frame
	if not check(not Dispatch.uses_v2(world.relief.antone_generation),"public fixture has not activated a private V2 provider"):
		finish()
		return
	await world.refresh(camera.global_position)
	world.director.update(camera.global_position,5.)
	RenderingServer.render_loop_enabled = false
	var loader = load(get_script().resource_path.get_base_dir().path_join("capture_load.gd"))
	var settled: bool = loader!=null and loader.settle(world)
	RenderingServer.render_loop_enabled = true
	if not check(settled and not world.sectors.failed and not world.sectors.busy() and not world.cities.busy(),"real public source stream settled"):
		finish()
		return
	var terrain = world.terrain
	if not check(is_instance_valid(terrain) and terrain.get_script().resource_path=="res://world/travel_tiles.gd","actual current Terrain3D corridor provider"):
		finish()
		return
	if not check(is_instance_valid(world.daylight) and is_instance_valid(world.daylight.environment) and is_instance_valid(world.daylight.camera_attributes),"actual public exterior lighting ready"):
		finish()
		return
	var material = terrain.material
	var original_shader: Shader = material.shader_override
	var original_params: Dictionary = material.get("_shader_parameters").duplicate()
	var original_urban := JSON.stringify(world.relief.urban.antone)
	var road_source := Roads.city()!=null
	var baseline_streets: String = Survey.streets(world.relief.urban,road_source)
	var fixture_urban: Dictionary = world.relief.urban.duplicate(true)
	fixture_urban.antone.radiant = true
	fixture_urban.antone.roads.append_array(V2Grade.STREETS)
	fixture_urban.antone.impacts.append_array(V2Grade.IMPACTS)
	var fixture_streets: String = Survey.streets(fixture_urban,road_source)
	var code: String = original_shader.code
	if not check(code.count(baseline_streets)==1 and fixture_streets.count(FIXED)==1 and code.count("shader_type spatial;")==1,"exact current native shader and single production ravel expression"):
		finish()
		return
	var old_city_grid: ImageTexture = Survey.texture
	Survey.texture = null
	var fixture_grid: ImageTexture = Survey.raster(fixture_urban)
	Survey.texture = old_city_grid
	var mask := fixture_grid.get_image()
	if not check(mask!=null and mask.get_size()==Vector2i(2048,2048),"actual existing source surveyed city mask raster"):
		finish()
		return
	var native_shader := Shader.new()
	code = code.replace(baseline_streets,fixture_streets)
	code = code.replace(FIXED,QA)
	code = code.replace("shader_type spatial;","shader_type spatial;\nuniform bool qa_ravel_fix = false;")
	native_shader.code = code
	material.shader_override = native_shader
	for key in original_params:
		material.set_shader_param(key,original_params[key])
	material.set_shader_param("city_grid",fixture_grid)
	material.set_shader_param("qa_ravel_fix",false)
	for frame in 12:
		await process_frame
	await physics_frame
	var masks := physical_masks(camera,terrain,game,mask)
	var heights := height_witness(terrain,camera.global_position)
	var tiles: Array = terrain.tiles.keys()
	var survey_count := map_witness(mask)
	check(survey_count.offroad>0 and survey_count.road>0 and survey_count.math_valid,"actual scout raster zero-road gate, full-road parity and bounded transition")
	check(not heights.is_empty() and not tiles.is_empty(),"actual streamed native height witness")
	check(JSON.stringify(world.relief.urban.antone)==original_urban,"no live V2 geography or provider mutation")
	# Scene and exposure are identical for A/B/A. Freeze only this disposable frame sequence.
	var process_before: Node.ProcessMode = game.process_mode
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var attributes = world.daylight.camera_attributes
	var old_adapt: bool = attributes.auto_exposure_enabled
	attributes.auto_exposure_enabled = false
	var env: Environment = world.daylight.environment
	var lighting := [env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation]
	for entry in [["before",false],["after",true],["repeat",false]]:
		material.set_shader_param("qa_ravel_fix",entry[1])
		check(material.get_shader_param("qa_ravel_fix")==entry[1] and material.get_shader_param("city_grid")==fixture_grid,"actual material switch and same real survey raster "+entry[0])
		for frame in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		check(heights==height_witness(terrain,camera.global_position) and terrain.tiles.keys()==tiles,"native terrain geometry and tile identity unchanged "+entry[0])
		check(lighting==[env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation],"existing atmosphere and grade unchanged")
		var image := root.get_texture().get_image()
		if not record(image,entry[0],entry[1],masks):
			check(false,"actual native frame "+entry[0])
			break
	material.shader_override = original_shader
	for key in original_params:
		material.set_shader_param(key,original_params[key])
	attributes.auto_exposure_enabled = old_adapt
	game.process_mode = process_before
	check(JSON.stringify(world.relief.urban.antone)==original_urban,"restore original material; no world data write")
	var f := FileAccess.open(folder.path_join("sa_ravel.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"scope":"public terrain material fixture with exact current V2 survey inputs; not private V2 scene activation","renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"passed":passed,"failed":failed,"owner_road_source":road_source,"mask_counts":survey_count,"physical_mask":masks,"eye":[camera.global_position.x,camera.global_position.y,camera.global_position.z],"fov":camera.fov,"rows":rows}))
	await process_frame
	finish()


func street_pixel(p: Vector2) -> Vector2i:
	var area: Rect2 = Plan.AREAS.antone
	var q := (p-area.position)/area.size
	if minf(q.x,q.y)<0. or maxf(q.x,q.y)>1.:
		return Vector2i(-1,-1)
	# Antone is the fourth (index 3) actual source quadrant.
	return Vector2i((q*1017.+Vector2(1027.5,1027.5)).floor())


func map_witness(mask: Image) -> Dictionary:
	var zero := 0
	var road := 0
	var transition := 0
	var math_valid := true
	for z in range(7480,7741,8):
		for x in range(-1030,-680,8):
			var p := street_pixel(Vector2(x,z))
			if p.x<0:
				continue
			var value := mask.get_pixelv(p).r
			# Exercise the exact edge factor independently on actual generated mask
			# inputs; renderer samples its existing mips in the full shader.
			var gate := smoothstep(.018,.18,value)
			if value<=.018:
				zero += 1
				math_valid = math_valid and is_zero_approx(gate)
			elif value>=.18:
				road += 1
				math_valid = math_valid and is_equal_approx(gate,1.)
			else:
				transition += 1
				math_valid = math_valid and gate>=0. and gate<=1.
			for verge in [0.,.25,.5,.75,1.]:
				for fringe in [0.,.5,1.]:
					var old_edge := minf(1.,(1.-verge)+.87*fringe)
					var new_edge := old_edge*gate
					math_valid = math_valid and new_edge>=0. and new_edge<=old_edge
	return {"offroad":zero,"road":road,"transition":transition,"math_valid":math_valid}


func height_witness(terrain, centre: Vector3) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for z in range(-180,61,60):
		for x in range(-120,121,60):
			var h: float = terrain.data.get_height(centre+Vector3(x,0,z))
			if not is_finite(h):
				return PackedFloat32Array()
			values.append(h)
	return values


func physical_masks(camera: Camera3D, terrain, game, mask: Image) -> Dictionary:
	var result := {"offroad_clear":[],"road_support":[]}
	var space := camera.get_world_3d().direct_space_state
	for y in range(12,SIZE.y-12,16):
		for x in range(12,SIZE.x-12,16):
			var p := Vector2(x,y)
			var ray_origin := camera.project_ray_origin(p)
			var direction := camera.project_ray_normal(p)
			var query := PhysicsRayQueryParameters3D.create(ray_origin,ray_origin+direction*240.)
			if game.player is CollisionObject3D:
				var excluded: Array[RID] = []
				excluded.append(game.player.get_rid())
				query.exclude = excluded
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				continue
			var h: float = terrain.data.get_height(hit.position)
			if not is_finite(h) or absf(h-hit.position.y)>.8:
				continue # Terrain-only approximate first-hit diagnostic, not image segmentation.
			var pixel := street_pixel(Vector2(hit.position.x,hit.position.z))
			if pixel.x<0:
				continue
			var maximum := 0.
			for dz in range(-2,3):
				for dx in range(-2,3):
					maximum=maxf(maximum,mask.get_pixelv(pixel+Vector2i(dx,dz)).r)
			if maximum<=.018:
				result.offroad_clear.append([x,y])
			elif mask.get_pixelv(pixel).r>=.33:
				result.road_support.append([x,y])
	return result


func record(image: Image, id: String, enabled: bool, masks: Dictionary) -> bool:
	if image==null or image.is_empty() or image.get_size()!=SIZE:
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
	check(mean>.01 and mean<.9,"real nonblank frame "+id)
	check(draws>0 and draws<=2000 and tris>0 and tris<=4500000 and vram<=6000000000,"original budget caps "+id)
	var samples := {}
	for group in masks:
		var values: Array = []
		for p in masks[group]:
			var c := image.get_pixel(p[0],p[1])
			values.append([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.)])
		samples[group]=values
	rows.append({"file":id+".png","sha256":FileAccess.get_sha256(path),"ravel_fix":enabled,"mean":mean,"draw_calls":draws,"primitives":tris,"video_bytes":vram,"physical_sample_rgb8":samples})
	return true


func finish() -> void:
	print("SA_RAVEL_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)
