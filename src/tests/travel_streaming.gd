extends SceneTree

# Fresh XDG_DATA_HOME, Godot 4.6.3 --headless --path src --script res://tests/travel_streaming.gd
# Use -- --opening for the separate New game entry. Wall timings are diagnostic.
const Budget = preload("res://world/publish_budget.gd")
const Resolver = preload("res://world/asset_tag_resolver.gd")
const Ground = preload("res://world/caliche.gd")
const Cached = preload("res://world/travel_tiles.gd")
const Dispatch = preload("res://world/south/antone/dispatch.gd")
const FURNITURE := {
	"capitol":[191,2,6], "mission":[216,1,6], "river_walk":[492,3,5],
	"stockyards":[444,6,15], "dealey":[300,2,12]
}
var driver := preload("res://beta/check.gd").new()
var host
var failed := 0
var first_mission := {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("STREAM ", "PASS " if ok else "FAIL ", label)
	failed += int(not ok)
	return ok


func budgets() -> void:
	var b := Budget.new()
	b.begin()
	b.finish(1100,false)
	check(b.begin()==400,"live sector cost reduces the city's allowance")
	b.finish(600,true)
	check(b.begin()==0 and b.over==1 and b.peak==1700,"live overrun counted once")
	b.travel = true
	b.start_pump()
	OS.delay_usec(Budget.TRAVEL_US+1000)
	check(b.begin()==0,"both publishers stop at the same travel deadline")
	b.end_pump()
	check(b.travel_pumps==1 and b.travel_over==1 and b.travel_peak>Budget.TRAVEL_US
		and b.over==1 and b.updates==2 and b.begin()==Budget.TRAVEL_US,
		"travel overrun isolated from live play and manual ticks still advance")


func ranges(furniture: Node) -> bool:
	# Exercise the resolver on a detached copy of real streamed meshes.
	var copy := furniture.duplicate()
	var parts := copy.find_children("*","MultiMeshInstance3D",true,false)
	var ok := false
	if parts.size()>=3:
		parts[0].visibility_range_end = 440
		parts[0].visibility_range_end_margin = 5
		parts[1].visibility_range_begin = 430
		parts[1].visibility_range_end = 0
		parts[2].visibility_range_end = 0
		Resolver.apply_ranges(copy,Vector3.ONE)
		ok = parts[0].visibility_range_end==440 and parts[0].visibility_range_end_margin==5 \
			and parts[1].visibility_range_end==0 and parts[1].visibility_range_begin==430 \
			and parts[2].visibility_range_end==380 and parts[2].visibility_range_end_margin==24
	copy.free()
	return ok


func publication_queue(w, furniture: Node) -> bool:
	# A pending mount blocks the next packet even when its worker finished.
	# Use a detached copy of a real static body without changing live queues.
	var body := furniture.duplicate()
	var ready := {"page":[],"task":-1}
	var queue := {"sectors":w.sectors,"cities":{"kit":{"body":body},"jobs":{"antone":ready}}}
	var blocked: bool = not host.transit.has_work(queue)
	queue.cities.kit.body = null
	body.free()
	return blocked and host.transit.has_work(queue)


func regional_sources() -> bool:
	var pins := Dispatch.ReviewGate.SOURCE_PINS
	for path: String in pins:
		if FileAccess.get_sha256("res://"+path)!=pins[path]:
			print("STREAM receipt mismatch ",path)
			return false
	return pins.has("world/corridor_streamer.gd")


func regional_setup(w) -> bool:
	var optional := {"forecourts":["wattz","capitol"],"metroplex":["dealey","robco","stockyards","carswell"]}
	for folder in optional:
		for id in optional[folder]:
			var path := "res://archive/%s/%s.tscn"%[folder,id]
			var expected := path if ResourceLoader.exists(path,"PackedScene") else ""
			if not w.sectors.catalog.has(id) or w.sectors.forecourts.get(id,"")!=expected:
				return false
	var generation: String = w.relief.antone_generation
	var publisher = Dispatch.publisher_for(generation)
	return w.sectors.southern.get_script()==publisher.get_script() and w.relief.Antone==Dispatch.grade_for(generation)


func inspect_stop(index: int) -> bool:
	var w = host.game.corridor
	var id: String = host.IDS[index]
	if not w.sectors.loaded.has(id) or not w.active or not w.chunks.has(w.cell):
		return false
	var sector: Node3D = w.sectors.loaded[id]
	var furniture := sector.find_child("StreetFurniture",true,false)
	if not furniture or not sector.has_node("VehicleSpawn") or not w.terrain.tasks.is_empty():
		return false
	var pieces := 0
	for part in furniture.find_children("*","MultiMeshInstance3D",true,false):
		if not part.is_visible_in_tree() or part.multimesh.mesh==null:
			return false
		pieces += part.multimesh.instance_count
	var counts := [pieces,furniture.find_children("*","Label3D",true,false).size(),
		furniture.find_children("*","CollisionShape3D",true,false).size()]
	var rows: Array = host.game.data("zones/"+id).objects
	for row: Dictionary in rows:
		var node := sector.get_node_or_null(NodePath(row.id))
		if not node or node.get_meta("instance_id","")!=row.instance_id or node.get_meta("asset_tag","")!=row.asset_tag:
			return false
	if id=="mission":
		check(ranges(furniture),"authored near/far handoff survives default culling")
		check(publication_queue(w,furniture),"pending mount yields before the next city packet")
		check(mission_heights(w),"Mission terrain matches uncached Caliche byte for byte")
	print("STREAM ",id," objects=",rows.size()," furniture/labels/colliders=",counts," cache hits=",w.terrain.hits)
	return counts==FURNITURE[id] and w.terrain.cache.size()<=w.terrain.MAX_CACHED


func mission_heights(w) -> bool:
	var maps := {}
	for tile in w.terrain.tiles:
		maps[tile] = w.terrain.data.get_region(tile).height_map.get_data()
	if not first_mission.is_empty():
		return maps==first_mission
	# Reference generator has its own physics world and uses the same relief.
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	var reference := Ground.new()
	reference.setup(w.relief)
	viewport.add_child(reference)
	for tile in maps:
		reference.generate(tile)
		first_mission[tile] = reference.data.get_region(tile).height_map.get_data()
	viewport.free()
	return not maps.is_empty() and maps==first_mission


func apron_heights(w) -> bool:
	# Four tiles meet at the depot. Include the northeast bench
	# at (92, -92) even when the apron lives in the relief sampler.
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	var reference := Ground.new()
	var cached := Cached.new()
	for terrain in [reference,cached]:
		terrain.setup(w.relief)
		viewport.add_child(terrain)
	var at := Vector3.ZERO
	cached.prefetch(at)
	await cached.wait_for_tiles(func(): return true)
	check(cached.tasks.is_empty() and cached.cache.is_empty() and cached.misses==4,
		"cancelled prefetch joined and discarded before retry")
	cached.prefetch(at)
	await cached.wait_for_tiles(func(): return false)
	reference.stream(at)
	cached.stream(at)
	var ok: bool = reference.tiles.size()==4 and cached.tiles==reference.tiles and cached.relief==w.relief
	for tile: Vector2i in reference.tiles:
		if not ok or not cached.cache.has(tile):
			ok = false
			break
		var original: Image = reference.data.get_region(tile).height_map
		var current: Image = cached.data.get_region(tile).height_map
		ok = original.get_data()==current.get_data()
	viewport.free()
	return ok


func visit(index: int, cancel := false) -> bool:
	var anchor: int = host.current
	if host.game:
		driver.press(host,KEY_F1)
	for i in host.IDS.size():
		if host.menu.selected==index: break
		driver.press(host,KEY_DOWN)
	var start := Time.get_ticks_usec()
	var last := start
	var peak := 0
	var sent := false
	driver.press(host,KEY_ENTER)
	if not host.menu.loading:
		return false
	while host.menu.loading and Time.get_ticks_usec()-start<90000000:
		await process_frame
		var now := Time.get_ticks_usec()
		peak = maxi(peak,now-last)
		last = now
		if cancel and not sent and host.game and host.game.corridor.budget.travel:
			driver.press(host,KEY_ESCAPE)
			sent = true
	if host.menu.loading or not host.game or paused or sent!=cancel:
		return false
	var w = host.game.corridor
	for i in 5: await physics_frame
	print("STREAM stop=",index," cancelled=",sent," elapsed_ms=",(last-start)/1000.," max_gap_ms=",peak/1000.,
		" hud_peak_ms=",host.get_node("PerformanceHUD").trip_peak/1000.)
	var expected := anchor if cancel else index
	if w.budget.travel or w.budget.pump_deadline or host.current!=expected or host.loading_world(w) or w.sectors.failed:
		return false
	return inspect_stop(expected) if expected else w.sectors.loaded.has("boneyard")


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("STREAM FAIL isolated empty user directory required")
		quit(2)
		return
	OS.set_environment("LONESTAR_FIRST_WATCH","1")
	OS.set_environment("LONESTAR_FRONT","1")
	budgets()
	check(regional_sources(),"regional streamer and all V2 source receipts match")
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	host = current_scene
	for i in 5: await process_frame
	if not check(host.startup and host.startup.title.visible and host.startup.title.cursor=="new","First Watch title"):
		quit(2)
		return
	if "--opening" in OS.get_cmdline_user_args():
		driver.press(host,KEY_ENTER)
		var deadline := Time.get_ticks_msec()+60000
		while host.menu.loading and Time.get_ticks_msec()<deadline: await process_frame
		if check(host.game and host.game.watch and host.game.watch.opening.phase=="treatment"
				and not host.game.corridor.budget.travel,"New game reaches medical opening"):
			check(await apron_heights(host.game.corridor),"all four yard tiles match uncached Caliche byte for byte")
	else:
		driver.press(host,KEY_DOWN)
		driver.press(host,KEY_ENTER)
		if not check(host.menu.exploring and not host.startup.title.visible,"Travel desk from title"):
			quit(2)
			return
		var previous_hits := -1
		for stop in [0,-1,1,2,-5,3,4,5,2,0]:
			if not check(await visit(absi(stop),stop<0),"travel "+str(stop)): break
			if stop==0:
				check(regional_setup(host.game.corridor),"regional registrations and generation agree after travel")
			if stop==2 and previous_hits>=0:
				check(host.game.corridor.terrain.hits==previous_hits+first_mission.size(),"Mission revisited with cache hits")
			if stop==5:
				previous_hits = host.game.corridor.terrain.hits
				check(host.game.corridor.terrain.misses>0,"cache filled on cold travel")
		if not failed:
			var hud = host.get_node("PerformanceHUD")
			driver.press(host,KEY_F10)
			hud.update_stats()
			var b = host.game.corridor.budget
			check(hud.label.visible and "Travel publish peak" in hud.label.text and "Loading frame peak" in hud.label.text
				and hud.latest.travel_publish_pumps==b.travel_pumps and b.travel_pumps>0
				and hud.latest.travel_publish_peak_ms==b.travel_peak/1000. and hud.latest.travel_publish_over_budget==b.travel_over
				and hud.latest.loading_frame_peak_ms>=hud.latest.last_loading_frame_peak_ms and hud.latest.last_loading_frame_peak_ms>0
				and b.travel_sector_peak>0 and b.travel_city_peak>0,"F10 separates loading and publishing")
			print("STREAM pumps=",b.travel_pumps," over=",b.travel_over," peak_us=",b.travel_peak)
			print("STREAM regional generation=",host.game.corridor.relief.antone_generation)
	print("STREAM RESULT failed=",failed)
	if failed: quit(1)
	else: await host.shutdown()
