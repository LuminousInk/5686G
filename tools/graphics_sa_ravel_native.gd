extends SceneTree

# Material-only public A/B. Inject the exact reviewed Antone survey data in
# this disposable terrain shader, NOT the live V2 generation/provider gate.
# Keep source terrain geometry, lights, camera, maps and all other uniforms.
const Survey = preload("res://world/cities/survey.gd")
const Plan = preload("res://world/cities/plan.gd")
const V2Grade = preload("res://world/south/antone/v2/grade.gd")
const Dispatch = preload("res://world/south/antone/dispatch.gd")
const Roads = preload("res://world/south/roads.gd")
const FIXED := "float edge = min(1.,(1.-verge)+.87*fringe)*smoothstep(.018,.18,max(road,apron_mask));"
const QA := "float edge = min(1.,(1.-verge)+.87*fringe)*(qa_ravel_fix ? smoothstep(.018,.18,max(road,apron_mask)) : 1.);"
const EYE := Vector3(-820.52,39.1,7716.35)
const AIM := Vector3(-910.59,-7.03,7620.12)
const SIZE := Vector2i(960,540)
# Exact existing tools/south/antone/v2/views.gd Crater camera (not the distant Scout).
# Primary authored V2 impact is (-942,7136), radius 60 m. The crater-only
# physical ray grid uses distinct 4 px points; the old Flyover keeps 12 px.
const CRATER_EYE := Vector3(-939.,67.,7254.)
const CRATER_AIM := Vector3(-922.,3.,7130.)
var folder := OS.get_environment("QA_DIR")
var failed := 0
var passed := 0
var rows: Array[Dictionary] = []
var shots: Dictionary = {}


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
	var debug_shader := Shader.new()
	var debug_code := gpu_classification_code(code)
	if not check(not debug_code.is_empty(),"exact native fragment classification source anchors"):
		finish()
		return
	debug_shader.code = debug_code
	var survey_count := map_witness(mask)
	check(survey_count.offroad>0 and survey_count.road>0 and survey_count.math_valid,"actual scout raster zero-road gate, full-road parity and bounded transition")
	check(JSON.stringify(world.relief.urban.antone)==original_urban,"no live V2 geography or provider mutation")
	var process_before: Node.ProcessMode = game.process_mode
	for shot in [["flyover",EYE,AIM,51.],["crater",CRATER_EYE,CRATER_AIM,45.]]:
		game.process_mode = process_before
		camera.global_position = game.town.to_global(shot[1])
		camera.look_at(game.town.to_global(shot[2]))
		camera.fov = shot[3]
		await world.refresh(camera.global_position)
		world.director.update(camera.global_position,5.)
		RenderingServer.render_loop_enabled = false
		settled = loader.settle(world)
		RenderingServer.render_loop_enabled = true
		if not check(settled and not world.sectors.failed and world.terrain==terrain,"same native terrain provider at exact camera "+shot[0]):
			break
		apply_qa_material(material,native_shader,original_params,fixture_grid)
		for frame in 12:
			await process_frame
		await physics_frame
		var sample_step := 4 if shot[0]=="crater" else 12
		var points := terrain_points(camera,terrain,game,sample_step)
		var heights := height_witness(terrain,camera.global_position)
		var tiles: Array = terrain.tiles.keys()
		check(not heights.is_empty() and not tiles.is_empty(),"actual streamed native height witness "+shot[0])
		# Native physical points only restrict possible terrain fragments; GPU code
		# below determines actual mip/road/apron class, not the collision proxy.
		game.process_mode = Node.PROCESS_MODE_DISABLED
		var attributes = world.daylight.camera_attributes
		var old_adapt: bool = attributes.auto_exposure_enabled
		attributes.auto_exposure_enabled = false
		var env: Environment = world.daylight.environment
		var lighting := [env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation]
		for entry in [["before",false],["after",true],["repeat",false]]:
			material.set_shader_param("qa_ravel_fix",entry[1])
			check(material.get_shader_param("qa_ravel_fix")==entry[1] and material.get_shader_param("city_grid")==fixture_grid,"actual material switch and same real survey raster "+shot[0]+" "+entry[0])
			for frame in 16:
				await process_frame
			await RenderingServer.frame_post_draw
			check(heights==height_witness(terrain,camera.global_position) and terrain.tiles.keys()==tiles,"native terrain geometry and tile identity unchanged "+shot[0]+" "+entry[0])
			check(lighting==[env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation],"existing atmosphere and grade unchanged")
			var image := root.get_texture().get_image()
			if not record(image,shot[0]+"_"+entry[0],entry[1],shot[0]):
				check(false,"actual native frame "+entry[0])
				break
		# Separate technical mask render after the matched beauty frames. Only
		# this disposable debug material is unshaded and unfogged; no source change.
		apply_qa_material(material,debug_shader,original_params,fixture_grid)
		var previous_debug := [env.tonemap_mode,env.adjustment_enabled,env.fog_enabled]
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.adjustment_enabled = false
		env.fog_enabled = false
		for frame in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		var debug := root.get_texture().get_image()
		var debug_path := folder.path_join(shot[0]+"_mask.png")
		if not check(debug!=null and not debug.is_empty() and debug.get_size()==SIZE and debug.save_png(debug_path)==OK,"actual same camera GPU classification frame "+shot[0]):
			break
		check(heights==height_witness(terrain,camera.global_position) and terrain.tiles.keys()==tiles,"native terrain geometry unchanged on debug frame")
		shots[shot[0]]={"physical_points":points,"physical_sample_step_px":sample_step,"mask_file":shot[0]+"_mask.png","mask_sha256":FileAccess.get_sha256(debug_path),"eye":[camera.global_position.x,camera.global_position.y,camera.global_position.z],"aim":[shot[2].x,shot[2].y,shot[2].z],"forward":[-camera.global_transform.basis.z.x,-camera.global_transform.basis.z.y,-camera.global_transform.basis.z.z],"fov":camera.fov}
		env.tonemap_mode = previous_debug[0]
		env.adjustment_enabled = previous_debug[1]
		env.fog_enabled = previous_debug[2]
		attributes.auto_exposure_enabled = old_adapt
		apply_qa_material(material,native_shader,original_params,fixture_grid)
		game.process_mode = process_before
	material.shader_override = original_shader
	for key in original_params:
		material.set_shader_param(key,original_params[key])
	game.process_mode = process_before
	check(JSON.stringify(world.relief.urban.antone)==original_urban,"restore original material; no world data write")
	var f := FileAccess.open(folder.path_join("sa_ravel.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"scope":"public terrain material fixture with exact current V2 survey inputs; not private V2 scene activation","renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"passed":passed,"failed":failed,"owner_road_source":road_source,"mask_counts":survey_count,"shots":shots,"rows":rows}))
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
	# Independently prove both actual shader sample channels retain full support.
	for road_support in [0.,.018,.06,.18,.82,1.]:
		for apron_support in [0.,.018,.06,.18,.82,1.]:
			var gate := smoothstep(.018,.18,maxf(road_support,apron_support))
			if maxf(road_support,apron_support)<=.018:
				math_valid = math_valid and is_zero_approx(gate)
			elif maxf(road_support,apron_support)>=.18:
				math_valid = math_valid and is_equal_approx(gate,1.)
			else:
				math_valid = math_valid and gate>0. and gate<1.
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


# Generate a separate actual GPU class image from the same terrain fragment.
# Classes are binary RGB: red offroad, green center, cyan supported shoulder,
# blue transition, magenta crater core, yellow scar, black inactive.
func gpu_classification_code(code: String) -> String:
	const MODE := "render_mode blend_mix,depth_draw_opaque,cull_back,diffuse_burley,specular_schlick_ggx,skip_vertex_transform;"
	const POS := "vec2 pos = v_vertex.xz;"
	const SCAR := "float scar = 1.-smoothstep(.61,1.34,lip);"
	const FINAL := "AO = clamp(ao, 0., 1.);"
	if code.count(MODE)!=1 or code.count(POS)!=1 or code.count(SCAR)!=1 or code.count(FINAL)!=1:
		return ""
	code = code.replace(MODE,"render_mode blend_mix,depth_draw_opaque,cull_back,skip_vertex_transform,unshaded,fog_disabled;")
	code = code.replace(POS,POS+"\nvec3 qa_class = vec3(0.);")
	code = code.replace(SCAR,SCAR+"""
		float actual_support = max(road,apron_mask);
		if (broken>=.999) qa_class = vec3(1.,0.,1.);
		else if (scar>=.8) qa_class = vec3(1.,1.,0.);
		else if (district*intact*(1.-broken)>=.1) {
			if (road<=.018 && apron_mask<=.018) qa_class = vec3(1.,0.,0.);
			else if (road>=.82 && verge>=.6) qa_class = vec3(0.,1.,0.);
			else if (actual_support>=.18) qa_class = vec3(0.,1.,1.);
			else qa_class = vec3(0.,0.,1.);
		}
	""")
	code = code.replace(FINAL,"ALBEDO = qa_class;\nEMISSION = vec3(0.);\n"+FINAL)
	return code


func apply_qa_material(material, shader: Shader, original_params: Dictionary, fixture_grid: ImageTexture) -> void:
	material.shader_override = shader
	for key in original_params:
		material.set_shader_param(key,original_params[key])
	material.set_shader_param("city_grid",fixture_grid)
	material.set_shader_param("qa_ravel_fix",false)


func terrain_points(camera: Camera3D, terrain, game, step: int) -> Array:
	var result := []
	var space := camera.get_world_3d().direct_space_state
	for y in range(12,SIZE.y-12,step):
		for x in range(12,SIZE.x-12,step):
			var p := Vector2(x,y)
			var ray_origin := camera.project_ray_origin(p)
			var direction := camera.project_ray_normal(p)
			var query := PhysicsRayQueryParameters3D.create(ray_origin,ray_origin+direction*650.)
			if game.player is CollisionObject3D:
				var excluded: Array[RID] = []
				excluded.append(game.player.get_rid())
				query.exclude = excluded
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				continue
			var h: float = terrain.data.get_height(hit.position)
			if not is_finite(h) or absf(h-hit.position.y)>.8:
				continue
			result.append([x,y])
	return result

func record(image: Image, id: String, enabled: bool, shot: String) -> bool:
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
	rows.append({"file":id+".png","sha256":FileAccess.get_sha256(path),"ravel_fix":enabled,"shot":shot,"mean":mean,"draw_calls":draws,"primitives":tris,"video_bytes":vram})
	return true


func finish() -> void:
	print("SA_RAVEL_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)
