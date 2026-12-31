extends SceneTree

# Run with a fresh XDG_DATA_HOME, LONESTAR_FRONT=1, LONESTAR_FIRST_WATCH=1
# and --fixed-fps 60. The title, treatment prompts and verge walk use input.
# Only the set-downs at the access road and distant survey sites are staged.
var game
var world
var ordinary := 0
var spans := 0
var saddles := 0
var seams := 0
var seen := {}


func _initialize() -> void:
	run.call_deferred()


func fail(reason: String) -> bool:
	printerr("TERRAIN_VERGE_FAIL ",reason)
	return false


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func enter() -> void:
	key(KEY_ENTER,true)
	await process_frame
	key(KEY_ENTER,false)
	await process_frame


func launch() -> bool:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		return fail("new isolated profile required")
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		return fail("player entry")
	await scene_changed
	var beta = current_scene
	await process_frame
	if not is_instance_valid(beta.startup) or beta.startup.title.cursor!="new":
		return fail("First Watch New game")
	await enter()
	for frame in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not is_instance_valid(game) or not is_instance_valid(game.watch) or game.watch.opening.phase!="treatment":
		return fail("treatment")
	await enter()
	await enter()
	for frame in 160:
		if not game.watch.opening.phase:
			break
		await physics_frame
	world = game.corridor
	return (not game.watch.opening.phase and not paused) or fail("get up")


func walk() -> bool:
	var player = game.player
	player.position = Vector3(100,.75,35)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	for tick in 48:
		await physics_frame
	if not world.active or not world.terrain or not player.is_on_floor():
		return fail("access road activation")
	var hit: Dictionary = game.ray(player.position+Vector3.UP,player.position-Vector3.UP,[player.get_rid()])
	if not hit or hit.collider.name!=&"accessPavement":
		return fail("start on access deck")
	var start: Vector3 = player.position
	var last := start
	key(KEY_S,true)
	for tick in 180:
		await physics_frame
		if absf(player.position.y-last.y)>FPSController.STEP:
			key(KEY_S,false)
			return fail("unexpected step at "+str(player.position))
		last = player.position
		if last.z>42.5:
			break
	key(KEY_S,false)
	for tick in 30:
		await physics_frame
	hit = game.ray(player.position+Vector3.UP,player.position-Vector3.UP,[player.get_rid()])
	print("TERRAIN_VERGE_WALK ",start," -> ",player.position," ground=",hit.get("collider"))
	return (last.z>42.5 and player.is_on_floor() and hit.get("collider")==world.terrain) or fail("walk off the deck")


# Read the streamed height map independently of the planner and verge helper.
func floors(p: Vector3) -> Vector2:
	var step: float = world.terrain.vertex_spacing
	var a := (p/step).floor()*step
	var u := (p.x-a.x)/step
	var v := (p.z-a.z)/step
	var data = world.terrain.data
	var nw: float = data.get_height(a)
	var ne: float = data.get_height(a+Vector3.RIGHT*step)
	var sw: float = data.get_height(a+Vector3.BACK*step)
	var se: float = data.get_height(a+Vector3(step,0.,step))
	var jolt := nw*(1.-maxf(u,v))+se*minf(u,v)+ne*maxf(u-v,0.)+sw*maxf(v-u,0.)
	var planned := nw*(1.-u-v)+ne*u+sw*v if u+v<=1. else se*(u+v-1.)+ne*(1.-v)+sw*(1.-u)
	return Vector2(jolt,planned)


func inspect(body: StaticBody3D, lane, cell: int) -> bool:
	var view := body.get_child(0) as MeshInstance3D
	if view.material_override.get_shader_parameter("graded_verge")!=true:
		return fail("unbound verge material")
	var arrays := view.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in range(0,pts.size(),6):
		if absf(absf(uv[i].x)-lane.half)>.001 or absf(uv[i+2].x)<lane.half+.001:
			continue
		if i+12>pts.size() or pts[i+2]!=pts[i+6] or pts[i+5]!=pts[i+7]:
			return fail("split shoulder")
		for j in [0,1]:
			var edge := pts[i+j]
			var crest := pts[i+2+j*3]
			var toe := pts[i+8+j*3]
			var width := Vector2(toe.x-edge.x,toe.z-edge.z).length()
			if absf(absf(uv[i+8+j*3].x)-lane.half-width)>.002:
				return fail("shoulder UV width at "+str(edge))
			var station := Vector2(uv[i+j].x,uv[i+j].y)
			if seen.has(station) and seen[station][0]!=cell:
				if seen[station].slice(1)!=[edge,crest,toe]:
					return fail("cell seam at "+str(edge))
				seams += 1
			seen[station] = [cell,edge,crest,toe]
			var lift: float = edge.y-world.relief.grade(edge.x,edge.z)
			if lift>=.65:
				if width>.021 or absf(edge.y-toe.y-.65)>.002:
					return fail("bridge cut at "+str(edge))
				spans += 1
			elif lift<=.26:
				var heights := floors(body.to_global(toe))
				var lower := minf(heights.x,heights.y)
				if not heights.is_finite() or absf(lower-toe.y-.058)>.003:
					return fail("unsupported toe at "+str(toe)+" floors "+str(heights))
				if crest.y>maxf(lower,edge.y)+.001 or crest.y<minf(lower,edge.y)-.001:
					return fail("sharp crown at "+str(crest))
				if absf(heights.x-heights.y)>.06:
					saddles += 1
				ordinary += 1
	return true


func run() -> void:
	if not await launch() or not await walk():
		quit(1)
		return
	var access = world.get_node("access")
	if not inspect(world.chunks[14].get_node("accessPavement"),access,14):
		quit(1)
		return
	seen.clear()
	var lane = world.roads[0]
	for north in [2370,9300]:
		game.player.position = world.position+lane.at_north(north)+Vector3.UP*.5
		game.player.velocity = Vector3.ZERO
		for tick in 8:
			await physics_frame
		var cell := floori(north/world.plan.chunk)
		for k in [cell,cell+1]:
			if not inspect(world.chunks[k].get_node("i35Pavement"),lane,k):
				quit(1)
				return
	if ordinary<500 or spans<20 or saddles<10 or seams<4:
		fail("insufficient coverage")
		quit(1)
		return
	print("TERRAIN_VERGE_PASS ordinary=",ordinary," fascia=",spans," saddles=",saddles," seams=",seams)
	quit()
