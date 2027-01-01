extends SceneTree

# Diagnostic only: keep exact current public production shader unchanged.
const Plan = preload("res://world/cities/plan.gd")
const Dispatch = preload("res://world/south/antone/dispatch.gd")
const SIZE := Vector2i(960,540)
const ANCHOR := "float damp = 0.;"
const CANDIDATE := """
float qa_dry = (1.-near_mask)*(1.-smoothstep(.025,.12,slope))*(1.-step(.001,wash));
__URBAN_GUARD__
if (qa_far) soil *= 1.+.45*clamp(grit.r-clay.r,-.22,.22)*qa_dry;
"""
var folder := OS.get_environment("QA_DIR")
var failed := 0
var passed := 0
var rows := []
var shots := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	print("DRY_FAR ", "PASS " if ok else "FAIL ",label)
	if ok: passed += 1
	else: failed += 1
	return ok

func finish() -> void:
	print("DRY_FAR_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)

func run() -> void:
	if not check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility" and not folder.is_empty(),"real public Compatibility display"):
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
	root.add_child(camera)
	camera.make_current()
	await process_frame
	if not check(not Dispatch.uses_v2(world.relief.antone_generation),"no private V2 provider activated in public test"):
		finish()
		return
	var road = world.roads[0]
	var ridge: Vector3 = road.at_north(4510)
	var views := [
		["relief",world.position+ridge+Vector3(45,155,30),world.position+ridge+Vector3(-900,-38,-125),64.],
		["highway",world.position+road.at_north(3510)+Vector3(2,3,0),world.position+road.at_north(3600)+Vector3.UP*5,59.],
		["city",game.town.to_global(Vector3(-939.,67.,7254.)),game.town.to_global(Vector3(-922.,3.,7130.)),45.]
	]
	camera.global_position = views[0][1]
	camera.look_at(views[0][2])
	await world.refresh(camera.global_position)
	var terrain = world.terrain
	if not check(is_instance_valid(terrain) and terrain.get_script().resource_path=="res://world/travel_tiles.gd","actual Terrain3D source provider"):
		finish()
		return
	var material = terrain.material
	var original: Shader = material.shader_override
	var params: Dictionary = material.get("_shader_parameters").duplicate()
	var code: String = original.code
	var guard := "bool qa_city = false;\n"
	for id in Plan.AREAS:
		var r: Rect2 = Plan.AREAS[id]
		guard += "qa_city = qa_city || (pos.x >= %f && pos.x <= %f && pos.y >= %f && pos.y <= %f);\n" % [r.position.x,r.end.x,r.position.y,r.end.y]
	guard += "if (qa_city) qa_dry = 0.;\n"
	if not check(code.count(ANCHOR)==1 and code.count("shader_type spatial;")==1 and code.count("AO = clamp(ao, 0., 1.);")==1,"single exact source anchors"):
		finish()
		return
	var expression := CANDIDATE.replace("__URBAN_GUARD__",guard)
	var native := Shader.new()
	code = code.replace("shader_type spatial;","shader_type spatial;\nuniform bool qa_far = false;")
	code = code.replace(ANCHOR,expression+"\n"+ANCHOR)
	native.code = code
	var debug := Shader.new()
	const MODE := "render_mode blend_mix,depth_draw_opaque,cull_back,diffuse_burley,specular_schlick_ggx,skip_vertex_transform;"
	if not check(code.count(MODE)==1,"exact current terrain draw declaration"):
		finish()
		return
	# Binary diagnostic color rendered only by terrain, not class inference from RGB beauty.
	debug.code = code.replace(MODE,"render_mode blend_mix,depth_draw_opaque,cull_back,skip_vertex_transform,unshaded,fog_disabled;").replace("AO = clamp(ao, 0., 1.);", """
	if (qa_city) ALBEDO = vec3(1.,1.,0.);
	else if (dist_m<=55.) ALBEDO = vec3(0.,1.,0.);
	else if (qa_dry<.1) ALBEDO = vec3(0.,0.,0.);
	else if (dist_m<290.) ALBEDO = vec3(0.,1.,1.);
	else ALBEDO = vec3(1.,0.,0.);
	EMISSION = vec3(0.);
	AO = clamp(ao, 0., 1.);
	""")
	var loader = load(get_script().resource_path.get_base_dir().path_join("capture_load.gd"))
	var old_process: Node.ProcessMode = game.process_mode
	for shot in views:
		game.process_mode = old_process
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		camera.fov = shot[3]
		await world.refresh(camera.global_position)
		world.director.update(camera.global_position,5.)
		RenderingServer.render_loop_enabled = false
		var settled: bool = loader!=null and loader.settle(world)
		RenderingServer.render_loop_enabled = true
		if not check(settled and not world.sectors.failed and world.terrain==terrain,"actual world settled "+shot[0]):
			break
		apply_material(material,native,params)
		for frame in 12: await process_frame
		await physics_frame
		var heights := height_witness(terrain,camera.global_position)
		var tiles: Array = terrain.tiles.keys()
		check(not heights.is_empty() and not tiles.is_empty(),"actual height lattice witness "+shot[0])
		var phys := terrain_points(camera,terrain,game)
		game.process_mode = Node.PROCESS_MODE_DISABLED
		var attr = world.daylight.camera_attributes
		var adapt: bool = attr.auto_exposure_enabled
		attr.auto_exposure_enabled = false
		var env: Environment = world.daylight.environment
		var lighting := [env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation]
		for state in [["before",false],["after",true],["repeat",false]]:
			material.set_shader_param("qa_far",state[1])
			check(material.get_shader_param("qa_far")==state[1],"actual diagnostic material state")
			for frame in 16: await process_frame
			await RenderingServer.frame_post_draw
			check(heights==height_witness(terrain,camera.global_position) and tiles==terrain.tiles.keys(),"same terrain geometry and tiles")
			check(lighting==[env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation],"same atmosphere and grade")
			check(record(root.get_texture().get_image(),shot[0]+"_"+state[0],state[1]),"native beauty "+shot[0]+" "+state[0])
		apply_material(material,debug,params)
		var old_debug := [env.tonemap_mode,env.adjustment_enabled,env.fog_enabled]
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.adjustment_enabled = false
		env.fog_enabled = false
		for frame in 12: await process_frame
		await RenderingServer.frame_post_draw
		var mask := root.get_texture().get_image()
		var mask_path := folder.path_join(shot[0]+"_mask.png")
		check(mask!=null and mask.get_size()==SIZE and mask.save_png(mask_path)==OK,"native same-camera terrain class mask")
		shots[shot[0]] = {"mask_sha256":FileAccess.get_sha256(mask_path),"points":phys,"eye":[shot[1].x,shot[1].y,shot[1].z],"aim":[shot[2].x,shot[2].y,shot[2].z],"fov":shot[3]}
		env.tonemap_mode = old_debug[0]
		env.adjustment_enabled = old_debug[1]
		env.fog_enabled = old_debug[2]
		attr.auto_exposure_enabled = adapt
		apply_material(material,native,params)
		game.process_mode = old_process
	material.shader_override = original
	for key in params: material.set_shader_param(key,params[key])
	game.process_mode = old_process
	var f := FileAccess.open(folder.path_join("dry_far.json"),FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"scope":"test-only rural ground. No production shader, map, geometry or water changes.","renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"passed":passed,"failed":failed,"shots":shots,"rows":rows}))
	await process_frame
	finish()

func apply_material(material, shader: Shader, original: Dictionary) -> void:
	material.shader_override = shader
	for key in original: material.set_shader_param(key,original[key])
	material.set_shader_param("qa_far",false)

func height_witness(terrain, centre: Vector3) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for z in range(-180,61,60):
		for x in range(-120,121,60):
			var h: float = terrain.data.get_height(centre+Vector3(x,0,z))
			if not is_finite(h): return PackedFloat32Array()
			values.append(h)
	return values

func terrain_points(camera: Camera3D,terrain,game) -> Dictionary:
	var result := []
	var roads := []
	var space := camera.get_world_3d().direct_space_state
	for y in range(12,SIZE.y-12,8):
		for x in range(12,SIZE.x-12,8):
			var at := Vector2(x,y)
			var origin := camera.project_ray_origin(at)
			var direction := camera.project_ray_normal(at)
			var query := PhysicsRayQueryParameters3D.create(origin,origin+direction*1200.)
			if game.player is CollisionObject3D:
				var excluded: Array[RID] = []
				excluded.append(game.player.get_rid())
				query.exclude = excluded
			var hit := space.intersect_ray(query)
			if hit.is_empty(): continue
			var hit_body = hit.get("collider")
			if hit_body is StaticBody3D and String(hit_body.name).ends_with("Pavement"):
				for child in hit_body.get_children():
					if child is MeshInstance3D and child.material_override is ShaderMaterial and child.material_override.shader.resource_path=="res://world/pavement.gdshader":
						roads.append([x,y])
						break
				continue
			var h: float = terrain.data.get_height(hit.position)
			if is_finite(h) and absf(h-hit.position.y)<=.8: result.append([x,y])
	return {"terrain":result,"road":roads}

func record(image: Image,id: String,enabled: bool) -> bool:
	if image==null or image.is_empty() or image.get_size()!=SIZE:
		return false
	var path := folder.path_join(id+".png")
	if image.save_png(path)!=OK: return false
	var reduced: Image = image.duplicate()
	reduced.resize(64,36,Image.INTERPOLATE_LANCZOS)
	var energy := 0.
	for y in 36:
		for x in 64: energy += reduced.get_pixel(x,y).get_luminance()
	var mean := energy/2304.
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	check(mean>.01 and mean<.9,"nonblank real frame")
	check(draws>0 and draws<=2000 and tris>0 and tris<=4500000 and vram<=6000000000,"original budget caps")
	rows.append({"file":id+".png","sha256":FileAccess.get_sha256(path),"enabled":enabled,"mean":mean,"draw_calls":draws,"primitives":tris,"video_bytes":vram})
	return true
