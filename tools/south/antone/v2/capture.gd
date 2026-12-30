extends SceneTree

# The shot list and the motion pass share local camera coordinates.
const VIEWS := preload("views.gd").VIEWS
var world
var game
var camera: Camera3D
var loader
var folder: String
var results := {}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	if not preload("res://world/south/antone/dispatch.gd").v2_source_receipt() and not preload("res://world/south/antone/dispatch.gd").v2_review_source_receipt():
		printerr("HOLD Lavaca V2 | exact activation receipt and companions required")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name()=="headless":
		printerr("Use a renderer and specify an absolute output directory followed by shot names")
		quit(1)
		return
	folder = args[0]
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	var base := ProjectSettings.globalize_path("res://")
	loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	RenderingServer.render_loop_enabled = false
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	zone.garden.apply_quality(false)
	game = zone.get_node("Game")
	world = game.corridor
	if world.relief.antone_generation!=preload("res://world/south/antone/dispatch.gd").v2_expected_generation():
		printerr("HOLD Lavaca V2 | current world selected another generation")
		zone.queue_free()
		await process_frame
		quit(1)
		return
	game.hud.hide()
	game.news.hide()
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	game.player.get_node("Eyes/WeaponView").hide()
	world.set_physics_process(false)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var names := Array(args).slice(1) if args.size()>1 else VIEWS.keys()
	for id: String in names:
		if not VIEWS.has(id) or not await photograph(id,VIEWS[id]):
			printerr("Capture failed ",id)
			quit(1)
			return
	var file := FileAccess.open(folder.path_join("metrics.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"  "))
	file.close()
	RenderingServer.render_loop_enabled = false
	zone.queue_free()
	await process_frame
	camera.queue_free()
	preload("res://world/south/stock.gd").stock.clear()
	preload("res://world/south/temple.gd").shapes.clear()
	await process_frame
	print("Saved ",names.size()," San Antonio views")
	quit()


func load_street(eye: Vector3) -> bool:
	camera.position = game.town.to_global(eye)
	game.player.position = camera.position
	world.refresh(camera.position)
	if not loader.settle(world):
		return false
	world.terrain.collision_target = camera
	var street: Node3D = world.sectors.loaded.get("river_walk")
	return street!=null and street.has_node("SanAntonio") and world.relief.antone


func photograph(id: String,pose: Array) -> bool:
	RenderingServer.render_loop_enabled = false
	camera.fov = pose[2]
	if not load_street(pose[0]):
		return false
	world.director.update(camera.position,5.)
	await physics_frame
	await physics_frame
	if pose[0].y<2. or pose.size()>3 and pose[3]:
		var floor_hit: Dictionary = game.ray(camera.position,camera.position-Vector3.UP*6,
			[game.player.get_rid()])
		if not floor_hit:
			return false
		camera.position = floor_hit.position+Vector3.UP*1.65
		print(id," eye ",camera.position," over ",floor_hit.collider.name)
	camera.look_at(game.town.to_global(pose[1]))
	game.player.position = camera.position
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var cost := counters()
	results[id] = cost
	print(id," ",cost)
	return img.save_png(folder.path_join(id+".png"))==OK


func counters() -> Dictionary:
	return {"eye":[camera.position.x,camera.position.y,camera.position.z],
		"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"geometry":root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"shadow":root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
