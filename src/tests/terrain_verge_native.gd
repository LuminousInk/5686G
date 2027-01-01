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
var crossings := 0
var banks := 0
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
	var code: String = world.terrain.material.shader_override.code
	if not code.contains(preload("res://world/cities/badlands.gd").GRADE):
		return fail("missing terrain grade in live shader")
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


# Probe below the baked yard lip where the end of the screen overlaps it.
# Terrain3D.get_height alone can return a nearby node instead of the Jolt face.
func check_bench() -> bool:
	var sector = world.sectors.loaded.get("boneyard")
	if not sector:
		return fail("cutout sector not loaded")
	var corners := 0
	for part in ["mast","screen","dynamo","set","return"]:
		var body = sector.get_node_or_null("cutout_"+part)
		if not body:
			return fail("missing cutout "+part)
		var size: Array = body.get_meta("fallback_greybox").size
		for x in [-.5,.5]:
			for z in [-.5,.5]:
				var p: Vector3 = body.global_position+body.basis*Vector3(x*size[0],0.,z*size[2])
				var ground := floors(p)
				var hit: Dictionary = game.ray(p+Vector3.UP*.15,p-Vector3.UP*.15,[body.get_rid()])
				if not ground.is_finite() or (ground-Vector2.ONE*p.y).length()>.01:
					return fail("cutout bench at "+str(p))
				if hit.get("collider")!=world.terrain or absf(hit.position.y-p.y)>.01:
					return fail("cutout collision at "+str(p))
				corners += 1
	print("TERRAIN_BENCH_PASS corners=",corners)
	return true


# Reconstruct the far shader's bilinear offset from the actual half-float
# samples. Probe between texels and on both sides of the depot, not just
# the aligned 64 m grid where the value is exact by construction.
func check_horizon() -> bool:
	var params: Dictionary = world.terrain.material.get("_shader_parameters")
	var tex: Texture2D = params.get(&"horizon_folds")
	var profile = world.relief
	var image: Image = profile.horizon_offsets()
	if not tex or tex.get_size()!=Vector2(image.get_size()) or image!=profile.horizon_offsets():
		return fail("missing or uncached horizon relief")
	var before := 0.
	var after := 0.
	var count := 0
	for z in range(-14000,200,97):
		for x in range(-1480,3450,113):
			var uv := Vector2(x+7168,z+18432)/64.
			var cell := Vector2i(uv.floor())
			var f := uv-Vector2(cell)
			var a := image.get_pixelv(cell).r
			var b := image.get_pixelv(cell+Vector2i.RIGHT).r
			var c := image.get_pixelv(cell+Vector2i.DOWN).r
			var d := image.get_pixelv(cell+Vector2i.ONE).r
			var delta := lerpf(lerpf(a,b,f.x),lerpf(c,d,f.x),f.y)
			var gap: float = profile.land(x,z)-profile.sample(x,z)*profile.RELIEF
			before += gap*gap
			after += (gap-delta)*(gap-delta)
			count += 1
	print("TERRAIN_HORIZON samples=",count," RMS before=",sqrt(before/count)," after=",sqrt(after/count))
	return (after<before*.05 and sqrt(after/count)<2.) or fail("distant relief discontinuity")


# The toe and terrain are linear between lattice edges and the diagonals
# of each cell. Check every slope change, including off-centre low spots.
func buried(a: Vector3, b: Vector3) -> bool:
	var step: float = world.terrain.vertex_spacing
	for axis in [Vector3.RIGHT,Vector3.BACK,Vector3(1,0,1),Vector3(1,0,-1)]:
		var start: float = axis.dot(a)
		var end: float = axis.dot(b)
		var cut := (floorf(minf(start,end)/step)+1.)*step
		while cut<maxf(start,end):
			var point := a.lerp(b,inverse_lerp(start,end,cut))
			var height := floors(point)
			if not height.is_finite() or point.y>minf(height.x,height.y)-.005:
				return fail("daylight under shoulder at "+str(point))
			crossings += 1
			cut += step
	return true


func inspect(body: StaticBody3D, lane, cell: int) -> bool:
	var view := body.get_child(0) as MeshInstance3D
	if view.material_override.get_shader_parameter("graded_verge")!=true:
		return fail("unbound verge material")
	var arrays := view.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in range(0,pts.size(),6):
		var along := 2 if uv[i].x<0. else 1
		var outer := i+3-along
		if absf(absf(uv[i].x)-lane.half)>.001 or absf(uv[outer].x)<lane.half+.001:
			continue
		if i+12>pts.size() or pts[outer]!=pts[i+6] or pts[i+5]!=pts[i+6+along]:
			return fail("split shoulder")
		for t in [i,i+3,i+6,i+9]:
			if (pts[t+2]-pts[t]).cross(pts[t+1]-pts[t]).y<=0.:
				return fail("back-facing shoulder at "+str(pts[t]))
		var on_ground := true
		var at_bank := false
		for j in [0,1]:
			var edge := pts[i+j*along]
			var corner := outer if j==0 else i+5
			var crest := pts[corner]
			var toe := pts[corner+6]
			var width := Vector2(toe.x-edge.x,toe.z-edge.z).length()
			if absf(absf(uv[corner+6].x)-lane.half-width)>.002:
				return fail("shoulder UV width at "+str(edge))
			var station := [lane.name,uv[i+j*along]]
			if seen.has(station) and seen[station][0]!=cell:
				if seen[station].slice(1)!=[edge,crest,toe]:
					return fail("cell seam at "+str(edge))
				seams += 1
			seen[station] = [cell,edge,crest,toe]
			var lift: float = edge.y-world.relief.grade(edge.x,edge.z)
			on_ground = on_ground and lift<=.65
			at_bank = at_bank or (lift>.26 and lift<1.)
			if lift>=.65:
				var depth := edge.y-toe.y
				if width>.021 or depth<.648 or depth>1.22 or (lift>=1. and absf(depth-.65)>.002):
					return fail("bridge cut at "+str(edge))
				var out := Vector3(toe.x-edge.x,0.,toe.z-edge.z).normalized()
				if j==0 and (normals[i].dot(out)<.85 or normals[i+6].dot(out)<.85):
					return fail("inward bridge normal at "+str(edge))
				spans += 1
			elif lift<=.26:
				var heights := floors(body.to_global(toe))
				var lower := minf(heights.x,heights.y)
				if not heights.is_finite() or lower-toe.y<.02 or lower-toe.y>.23:
					return fail("unsupported toe at "+str(toe)+" floors "+str(heights))
				if crest.y>maxf(lower,edge.y)+.001 or crest.y<minf(lower,edge.y)-.001:
					return fail("sharp crown at "+str(crest))
				if absf(heights.x-heights.y)>.06:
					saddles += 1
				ordinary += 1
		if on_ground and not buried(body.to_global(pts[outer+6]),body.to_global(pts[i+11])):
			return false
		if at_bank:
			for t in [0.,.25,.5,.75,1.]:
				var p := pts[i].lerp(pts[i+along],t)
				if p.y-world.relief.grade(p.x,p.z)>.65:
					continue
				var toe := body.to_global(pts[outer+6].lerp(pts[i+11],t))
				var heights := floors(toe)
				if not heights.is_finite() or minf(heights.x,heights.y)-toe.y<.005:
					return fail("exposed bridge footing at "+str(toe))
				banks += 1
	return true


func run() -> void:
	if not await launch() or not await walk() or not check_bench() or not check_horizon():
		quit(1)
		return
	var access = world.get_node("access")
	if not inspect(world.chunks[14].get_node("accessPavement"),access,14):
		quit(1)
		return
	seen.clear()
	var lane = world.roads[0]
	for north in [2370,3950,9300]:
		game.player.position = world.position+lane.at_north(north)+Vector3.UP*.5
		game.player.velocity = Vector3.ZERO
		for tick in 8:
			await physics_frame
		var cell := floori(north/world.plan.chunk)
		for k in [cell,cell+1]:
			if not inspect(world.chunks[k].get_node("i35Pavement"),lane,k):
				quit(1)
				return
		if north==2370:
			if not inspect(world.chunks[4].get_node("sh130Pavement"),world.get_node("sh130"),4):
				quit(1)
				return
			if not inspect(world.chunks[3].get_node("swPavement"),world.get_node("sw"),3):
				quit(1)
				return
	if ordinary<500 or spans<20 or banks<20 or saddles<10 or seams<6 or crossings<100:
		fail("insufficient coverage")
		quit(1)
		return
	print("TERRAIN_VERGE_PASS ordinary=",ordinary," fascia=",spans," saddles=",saddles,
		" seams=",seams," interior=",crossings," banks=",banks)
	quit()
