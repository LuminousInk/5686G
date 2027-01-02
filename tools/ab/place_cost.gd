extends SceneTree
# Draw calls and triangles all round the player at every stop, on whichever renderer this runs. Measures only.
var game
var zone


func _initialize() -> void:
	run.call_deferred()


func count() -> Array:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]


func look_round(name: String) -> void:
	var worst := [0,0]
	var at := 0.0
	var sum := 0
	for i in 8:
		game.player.rotation.y = i*PI/4
		game.player.camera.rotation.x = -.04
		var now := await count()
		sum += now[0]
		if now[0]>worst[0]:
			worst = now
			at = i*PI/4
	print("PLACE %s worst %d draws, %d triangles facing %.2f, mean %d, memory %d MB, at %s" % [name,worst[0],worst[1],at,sum/8,RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576,game.player.position.snapped(Vector3.ONE)])
	if worst[0]>1500:
		game.player.rotation.y = at
		await weigh(zone,worst[0],0)


# What in this view costs the most.
func weigh(node: Node, total: int, depth: int) -> void:
	for child in node.get_children():
		if not (child is Node3D) or not child.visible or child==game.player:
			if child==game or not child is Node3D and child.get_child_count() and depth<5:
				await weigh(child,total,depth+1)
			continue
		if child.find_children("*","GeometryInstance3D",true,false).is_empty() and not child is GeometryInstance3D and not child is Light3D:
			continue
		child.visible = false
		var less: int = total-(await count())[0]
		child.visible = true
		if less>=90:
			print("PLACE %s%d %s [%s]" % ["    ".repeat(depth+1),less,child.name,child.get_class()])
			if depth<4:
				await weigh(child,total,depth+1)


func run() -> void:
	zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for i in 30:
		await physics_frame
	if game.front:
		game.front.show_state("")
	game.news.pages = []
	paused = true
	Engine.time_scale = 0
	var world = game.corridor
	world.set_physics_process(false)
	print("PLACE renderer=%s" % RenderingServer.get_current_rendering_method())
	for spot in [["yard, gate",Vector3(0,.1,20)],["yard, turntable",Vector3(9,.1,9)],["yard, shed",Vector3(0,.1,-17)],["temple, main street",Vector3(148.6,.1,45)],["temple, avenue",Vector3(128,.1,83)]]:
		game.player.position = spot[1]
		if spot[1].x>85:
			game.player.position.y = game.town.streets.height(spot[1].x,spot[1].z)+.1
		await look_round(spot[0])
	var settle = load(get_script().resource_path.get_base_dir().path_join("../capture_load.gd").simplify_path())
	for id in world.sectors.catalog:
		if id=="boneyard":
			continue
		if not id in game.progress.beacons:
			game.progress.beacons.append(id)
		if not world.travel(id):
			print("PLACE %s no travel" % id)
			continue
		world.refresh(game.player.position)
		world.director.update(game.player.position,5)
		RenderingServer.render_loop_enabled = false
		var ok: bool = settle.settle(world)
		RenderingServer.render_loop_enabled = true
		await look_round(id+("" if ok else " (not settled)"))
	print("PLACE end")
	quit()
