extends SceneTree
# What the first view after the First Watch get-up is made of, in draw calls.
# Hides one branch of the scene at a time, counts, and puts it back. Measures only.
var game
var zone
var base := 0
var tests := 0


func _initialize() -> void:
	run.call_deferred()


func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame


func count() -> int:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


func split() -> String:
	return "visible=%d shadow=%d canvas=%d triangles=%d memory=%dMB" % [root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),root.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576]


# The topmost things in this branch that can be hidden.
func parts(node: Node) -> Array:
	if node is Node3D or node is CanvasItem:
		return [node] if node.visible else []
	var list := []
	for child in node.get_children():
		list.append_array(parts(child))
	return list


func inside(nodes: Array) -> Array:
	var list := []
	for node in nodes:
		if node is GeometryInstance3D and node.is_visible_in_tree():
			list.append(node)
		for g in node.find_children("*","GeometryInstance3D",true,false):
			if g.is_visible_in_tree():
				list.append(g)
	return list


func tell(nodes: Array) -> String:
	var surfaces := 0
	var kinds := {}
	var casters := 0
	for g in inside(nodes):
		casters += int(g.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if g is MeshInstance3D and g.mesh:
			surfaces += g.mesh.get_surface_count()
			for i in g.mesh.get_surface_count():
				var m = g.get_active_material(i)
				var id := "%d:%d" % [g.mesh.get_instance_id(),m.get_instance_id() if m else 0]
				kinds[id] = kinds.get(id,0)+1
	return "meshes=%d surfaces=%d distinct=%d casters=%d" % [inside(nodes).size(),surfaces,kinds.size(),casters]


func weigh(node: Node, depth: int) -> void:
	var nodes := parts(node)
	if nodes.is_empty() or inside(nodes).is_empty() and not node is CanvasLayer:
		return
	tests += 1
	for n in nodes:
		n.visible = false
	var less := base-await count()
	for n in nodes:
		n.visible = true
	if absi(less)<12:
		return
	print("SPAWN %s%d  %s  [%s]  %s" % ["  ".repeat(depth),less,node.name,node.get_class(),tell(nodes)])
	if less>=45 and depth<8:
		for child in node.get_children():
			await weigh(child,depth+1)


func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var beta = current_scene
	for i in 5:
		await process_frame
	await key(KEY_ENTER)
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	zone = game.get_parent()
	if game.front:
		game.front.tuned = true
	for i in 4:
		await key(KEY_ENTER)
	for i in 400:
		if not game.watch.opening.phase:
			break
		await physics_frame
	print("SPAWN phase='%s' at %s facing %.2f renderer=%s level=%s quality=%s" % [game.watch.opening.phase,game.player.position,game.player.rotation.y,RenderingServer.get_current_rendering_method(),game.front.level if game.front else -1,GameSettings.value("quality")])
	paused = true
	Engine.time_scale = 0
	for i in 20:
		await process_frame
	base = await count()
	var again := await count()
	print("SPAWN total %d, again %d, %s" % [base,again,split()])
	var sun = zone.lighting.sun
	sun.shadow_enabled = false
	print("SPAWN sun shadows cost %d" % (base-await count()))
	sun.shadow_enabled = true
	for turn in [0.,PI*.5,PI,-PI*.5]:
		game.player.rotation.y = turn
		game.player.camera.rotation.x = 0
		print("SPAWN facing %.2f total %d, %s" % [turn,await count(),split()])
	quit()
	return
	for child in root.get_children():
		if child!=beta:
			await weigh(child,0)
	for child in beta.get_children():
		if child!=zone:
			await weigh(child,0)
	for child in zone.get_children():
		await weigh(child,0)
	# The same mesh in the same material, drawn again and again.
	var eye: Camera3D = game.player.camera
	var rows := {}
	for g in inside([zone]):
		if g is MeshInstance3D and g.mesh and eye.is_position_in_frustum(g.global_transform*g.get_aabb().get_center()):
			for i in g.mesh.get_surface_count():
				var m = g.get_active_material(i)
				var id := "%d:%d:%d" % [g.mesh.get_instance_id(),m.get_instance_id() if m else 0,i]
				if not rows.has(id):
					rows[id] = [0,str(g.get_path()).right(90),g.mesh.resource_path.get_file()]
				rows[id][0] += 1
	var list := rows.values()
	list.sort_custom(func(a,b): return a[0]>b[0])
	print("SPAWN repeats: %d kinds of surface in view" % list.size())
	for row in list.slice(0,40):
		print("SPAWN x%d %s %s" % row)
	print("SPAWN end, again %d, tests %d" % [await count(),tests])
	quit()
