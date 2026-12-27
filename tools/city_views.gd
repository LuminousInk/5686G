extends SceneTree

const Plan = preload("res://world/cities/plan.gd")
var folder := OS.get_environment("CITY_DIR")


func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	var w = game.corridor
	game.hud.hide()
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	zone.get_node("Player/Eyes/WeaponView").hide()
	w.set_physics_process(false)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	cam.far = 6500.
	cam.near = 10.
	cam.fov = 46.
	cam.rotation_degrees.x = -90
	var ids := ["dfw","austin","waco","antone"]
	for id in ids:
		var bounds: Rect2 = Plan.AREAS[id]
		var mid := bounds.get_center()
		var player := Vector3(mid.x,0,mid.y)
		var span := maxf(bounds.size.y,bounds.size.x*root.size.y/root.size.x)
		cam.position = player+Vector3.UP*(span*1.26+40.)
		game.player.position = player
		w.refresh(player)
		w.sectors.request(player,1300.)
		w.director.update(player,5.)
		# Survey mode keeps upper atmosphere out of the street plan.
		var env: Environment = w.daylight.environment
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
		env.tonemap_exposure = .77
		w.daylight.sun.directional_shadow_max_distance = 3500.
		w.daylight.sun.shadow_bias = .03
		for tick in 10000:
			if not w.cities.busy() and w.sectors.jobs.is_empty() and w.sectors.building.is_empty():
				break
			w.cities._process(.016)
			w.sectors._process(.016)
			OS.delay_msec(1)
		if w.cities.busy() or w.sectors.failed or not w.cities.active.has(id):
			push_error("City not ready "+id)
			quit(1)
			return
		for mesh in w.sectors.find_children("*","GeometryInstance3D",true,false):
			if mesh is MeshInstance3D or mesh is MultiMeshInstance3D:
				mesh.visibility_range_end = 0.
		for tick in 16:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := folder.path_join(id+".png")
		if image.save_png(path)!=OK:
			quit(1)
			return
		print("Survey ",id," ",w.cities.totals[id]," sites, ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," draws, ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," primitives")
	quit()
