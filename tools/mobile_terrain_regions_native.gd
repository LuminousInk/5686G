extends "res://tests/terrain_verge_native.gd"

# Native public source diagnostic. Exercise exactly the same Android helper
# with explicit test-only true. Never set an environment override in production.
const Caliche = preload("res://world/caliche.gd")
const SIZE := Vector2i(960,540)
var folder := OS.get_environment("QA_DIR")
var passed := 0
var failed := 0
var rows := []
var shots := {}
var spawn_budget_ok := false

func check(ok: bool,label: String) -> bool:
	print("REGION_BUDGET ", "PASS " if ok else "FAIL ",label)
	if ok: passed+=1
	else: failed+=1
	return ok

func finish() -> void:
	print("REGION_BUDGET_RESULT passed=%d failed=%d frames=%d" % [passed,failed,rows.size()])
	quit(1 if failed else 0)

func run() -> void:
	if not check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility" and not folder.is_empty(),"actual public graphical Compatibility"):
		finish()
		return
	if not check(await launch(),"ordinary fresh First Watch treatment and get-up"):
		finish()
		return
	for frame in 12: await process_frame
	await RenderingServer.frame_post_draw
	check(record(root.get_texture().get_image(),"spawn_reference",false),"ordinary first spawn reference, not terrain claim")
	var initial := {"corridor_active":world.active,"terrain_present":is_instance_valid(world.terrain)}
	if not check(await walk(),"actual player off access pavement and on original Terrain3D collision"):
		finish()
		return
	var terrain = world.terrain
	if not check(is_instance_valid(terrain) and terrain.get_script().resource_path=="res://world/travel_tiles.gd","actual current Terrain3D, not replacement plane"):
		finish()
		return
	var material: Terrain3DMaterial = terrain.material
	var original: Shader = material.shader_override
	var original_params: Dictionary = material.get("_shader_parameters").duplicate()
	var original_code: String = original.code
	if not check(material.max_regions==Terrain3DMaterial.MAX_REGIONS_1024 and original_code.count("#define MAX_REGIONS 1024")==1 and original_code.contains("uniform int _region_map[1024];"),"unchanged actual desktop default with exact 32x32 lookup"):
		finish()
		return
	check(Caliche.region_budget(material,original_code,false)==original_code and material.max_regions==Terrain3DMaterial.MAX_REGIONS_1024,"false helper is exact identity")
	var limited: String = Caliche.region_budget(material,original_code,true)
	if not check(material.max_regions==Terrain3DMaterial.MAX_REGIONS_128 and limited.count("#define MAX_REGIONS 128")==1 and limited.replace("#define MAX_REGIONS 128","#define MAX_REGIONS 1024")==original_code,"actual native 128 property and only exact define change"):
		finish()
		return
	var limited_shader := Shader.new()
	limited_shader.code = limited
	apply_material(material,original,original_params,false)
	var player = game.player
	var player_camera: Camera3D = player.camera
	var route_start: Vector3 = player.get_parent().to_global(Vector3(100.,0.,35.))
	var movement: Vector3 = player.global_position-route_start
	movement.y = 0.
	if not check(movement.length()>5. and player.is_on_floor(),"actual existing access walk gives capture direction"):
		finish()
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.global_transform = player_camera.global_transform
	camera.fov = player_camera.fov
	camera.near = player_camera.near
	camera.far = player_camera.far
	camera.look_at(player.global_position+movement.normalized()*8.+Vector3.UP*.05)
	camera.make_current()
	check(camera.global_position.is_equal_approx(player_camera.global_position),"capture-only camera starts at actual player eye")
	for shot in ["access"]:
		var phys := physics_witness(terrain,camera)
		var at: Vector3 = player.global_position
		var heights := height_witness(terrain,at)
		var tiles: Array = terrain.tiles.keys()
		check(not heights.is_empty() and not tiles.is_empty() and tiles.size()<=4,"resident tile / height witness "+shot)
		var transform: Transform3D = camera.global_transform
		var old_process: Node.ProcessMode = game.process_mode
		var old_player: Node.ProcessMode = player.process_mode
		var old_corridor: bool = world.is_physics_processing()
		game.process_mode = Node.PROCESS_MODE_DISABLED
		player.process_mode = Node.PROCESS_MODE_DISABLED
		world.set_physics_process(false)
		var env: Environment = world.daylight.environment if is_instance_valid(world.daylight) else game.get_parent().lighting.env
		var attr = world.daylight.camera_attributes if is_instance_valid(world.daylight) else game.get_parent().lighting.exposure
		var auto: bool = attr.auto_exposure_enabled
		attr.auto_exposure_enabled = false
		var lighting := [env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation]
		for state in [["before",false],["after",true],["repeat",false]]:
			apply_material(material,limited_shader if state[1] else original,original_params,state[1])
			for frame in 16: await process_frame
			await RenderingServer.frame_post_draw
			check(camera.global_transform.is_equal_approx(transform),"same actual camera "+shot)
			check(heights==height_witness(terrain,at) and tiles==terrain.tiles.keys(),"same native terrain samples and resident tiles "+shot)
			check(lighting==[env.tonemap_mode,env.fog_density,env.fog_light_color,env.adjustment_contrast,env.adjustment_saturation],"same lighting "+shot)
			check(material.max_regions==(Terrain3DMaterial.MAX_REGIONS_128 if state[1] else Terrain3DMaterial.MAX_REGIONS_1024),"actual material property "+shot)
			check(record(root.get_texture().get_image(),shot+"_"+state[0],state[1]),"real frame "+shot+" "+state[0])
		# Actual visibility contribution control. No replacement geometry: only
		# hide the same Terrain3D briefly after the beauty A/B/A, then restore.
		var was_visible: bool = terrain.visible
		terrain.visible = false
		for frame in 12: await process_frame
		await RenderingServer.frame_post_draw
		check(record(root.get_texture().get_image(),shot+"_hidden",false,true),"actual hidden-terrain control "+shot)
		terrain.visible = was_visible
		apply_material(material,original,original_params,false)
		game.process_mode = old_process
		player.process_mode = old_player
		world.set_physics_process(old_corridor)
		attr.auto_exposure_enabled = auto
		await physics_frame
		var after := physics_witness(terrain,camera)
		check(phys.rays==after.rays,"exact physical ray height/collider witness "+shot)
		shots[shot] = {"points":phys.points,"nearby_collision":phys.rays,"tile_count":tiles.size(),"height_count":heights.size(),"camera":[transform.origin.x,transform.origin.y,transform.origin.z],"walk_direction":[movement.normalized().x,movement.normalized().y,movement.normalized().z],"capture_forward":[-transform.basis.z.x,-transform.basis.z.y,-transform.basis.z.z]}
	player_camera.make_current()
	camera.queue_free()
	var f := FileAccess.open(folder.path_join("mobile_regions.json"),FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"rows":rows,"shots":shots,"initial_spawn":initial,"full_world_spawn_budget_ok":spawn_budget_ok,"passed":passed,"failed":failed,"scope":"public normal First Watch and actual access terrain; Android GLES helper explicitly invoked in desktop software GL only"}))
	await process_frame
	finish()

func apply_material(mat: Terrain3DMaterial, shader: Shader, params: Dictionary, reduced: bool) -> void:
	mat.max_regions = Terrain3DMaterial.MAX_REGIONS_128 if reduced else Terrain3DMaterial.MAX_REGIONS_1024
	mat.shader_override = shader
	for key in params: mat.set_shader_param(key,params[key])

func height_witness(terrain, centre: Vector3) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for z in range(-48,49,16):
		for x in range(-48,49,16):
			var h: float = terrain.data.get_height(centre+Vector3(x,0,z))
			if not is_finite(h): return PackedFloat32Array()
			values.append(h)
	return values

func physics_witness(terrain,camera: Camera3D) -> Dictionary:
	var points := []
	var rays := []
	var space := camera.get_world_3d().direct_space_state
	var excluded: Array[RID] = [game.player.get_rid()]
	for y in range(20,SIZE.y-20,8):
		for x in range(20,SIZE.x-20,8):
			var at := Vector2(x,y)
			var origin := camera.project_ray_origin(at)
			var direction := camera.project_ray_normal(at)
			var query := PhysicsRayQueryParameters3D.create(origin,origin+direction*300.)
			query.exclude = excluded
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and hit.collider==terrain: points.append([x,y])
	# Fixed world-space probes, independent of renderer or viewport.
	var centre: Vector3 = game.player.global_position
	for z in range(-24,25,8):
		for x in range(-24,25,8):
			var p := centre+Vector3(x,0,z)
			var query := PhysicsRayQueryParameters3D.create(p+Vector3.UP*30.,p-Vector3.UP*30.)
			query.exclude = excluded
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and hit.collider==terrain: rays.append([x,z,hit.position.y])
	return {"points":points,"rays":rays}

func record(image: Image,id: String,enabled: bool,hidden := false) -> bool:
	if image==null or image.is_empty() or image.get_size()!=SIZE: return false
	var path := folder.path_join(id+".png")
	if image.save_png(path)!=OK: return false
	var reduced: Image = image.duplicate()
	reduced.resize(64,36,Image.INTERPOLATE_LANCZOS)
	var energy := 0.
	for y in 36:
		for x in 64: energy+=reduced.get_pixel(x,y).get_luminance()
	var mean := energy/2304.
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	check(mean>.005 and mean<.95,"real nonblank frame")
	if not hidden:
		var budget_ok := draws>0 and draws<=2000 and tris>0 and tris<=4500000 and vram<=6000000000
		if id=="spawn_reference":
			spawn_budget_ok = budget_ok
			print("REGION_BUDGET_FULL_WORLD_SPAWN ", "PASS" if budget_ok else "HOLD", " draws=",draws," triangles=",tris," vram=",vram)
		else:
			check(budget_ok,"original access budget caps")
	rows.append({"file":id+".png","sha256":FileAccess.get_sha256(path),"reduced":enabled,"hidden":hidden,"mean":mean,"draw_calls":draws,"triangles":tris,"video_bytes":vram})
	return true
