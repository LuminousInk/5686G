extends Node3D

# Workers own decoded data and geometry buffers until their task completes.
# All scene instantiation, rendering resources and physics stay on the main thread.
signal instantiated(id: String, part: Node3D)
signal sector_started(id: String, entries: Array)

const Civic = preload("res://world/civic.gd")
const OriginalMission = preload("res://world/owner_mission/kit.gd")
const ContentPath = preload("res://content_path.gd")
const Budget = preload("res://world/publish_budget.gd")
const Resolver = preload("res://world/asset_tag_resolver.gd")
const Relief = preload("res://world/relief.gd")
const SLICE_US := Budget.LIMIT_US
const MOBILE_PREFETCH_PER_SECTOR := 2
const MOBILE_PREFETCH_TOTAL := 4
var mobile_prefetch := OS.has_feature("android") or OS.has_feature("ios")
const AntoneDispatch = preload("res://world/south/antone/dispatch.gd")
var southern = preload("res://world/south/antone/publisher.gd").new()
var budget: Budget
var prepare_sector: Callable
var catalog: Dictionary[String, Dictionary] = {}
var centers: Dictionary[String, Vector2] = {}
var loaded: Dictionary[String, Node3D] = {}
var jobs: Dictionary[String, Dictionary] = {}
var building: Dictionary[String, Array] = {}
var scenes: Dictionary[String, Dictionary] = {}
var wanted: Dictionary[String, bool] = {}
var rooms: Dictionary[String, String] = {}
var forecourts: Dictionary[String, String] = {}
var profile: Relief
var atlas_offset: Vector3
var resolver: Resolver
var peak_us := 0
var published_frames := 0
var overshoots := 0
var total_us := 0
var peak_stage := ""
var failed := false
var steps: Array[Callable] = []
var pending: Node3D
var room: Node3D
var sector := ""

func setup(owner_world: Node3D) -> void:
	profile = owner_world.relief
	if AntoneDispatch.uses_v2(profile.antone_generation):
		southern = AntoneDispatch.publisher_for(profile.antone_generation)
	budget = owner_world.budget
	atlas_offset = owner_world.position
	top_level = true
	global_transform = Transform3D.IDENTITY
	resolver = owner_world.resolver
	for entry: Dictionary in owner_world.plan.sectors:
		catalog[entry.id] = entry
		centers[entry.id] = Vector2(entry.xz[0],entry.xz[1])
	for id in ["wattz","capitol"]:
		var site := "res://archive/forecourts/%s.tscn" % id
		if ResourceLoader.exists(site,"PackedScene"):
			forecourts[id] = site
	# Optional owner scenes use the same prefetch, budget and unload path as Taylor.
	for id in ["dealey","robco","stockyards","carswell"]:
		var district := "res://archive/metroplex/%s.tscn" % id
		if ResourceLoader.exists(district,"PackedScene"):
			forecourts[id] = district
	for tag: String in preload("res://world/garden.gd").ROOMS:
		var path := "res://interiors/"+tag+".tscn"
		if ResourceLoader.exists(path,"PackedScene"):
			rooms[tag] = path

func request(at: Vector3, radius := 900.) -> void:
	var here := Vector2(at.x,at.z)
	for id: String in centers:
		var distance := here.distance_squared_to(centers[id])
		if distance>(radius+150.)*(radius+150.):
			wanted.erase(id)
			if loaded.has(id):
				if sector==id:
					discard_pending()
				loaded[id].queue_free()
				loaded.erase(id)
				building.erase(id)
				scenes.erase(id)
		elif distance<radius*radius and not wanted.has(id):
			wanted[id] = true
			if not jobs.has(id):
				var output := {}
				var task := WorkerThreadPool.add_task(read_zone.bind(id,output,prepare_sector))
				jobs[id] = {"task":task,"output":output,"scenes":{}}
	if profile.antone:
		southern.request(wanted.has("river_walk"),profile)

func read_zone(id: String, output: Dictionary, prepare: Callable) -> void:
	var file := ContentPath.file("zones/"+id+".json")
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not decoded is Dictionary or decoded.get("id","")!=id or decoded.get("xz",[])!=catalog[id].xz:
		return
	var lattice := {}
	decoded.origin = location(id,[0,0,0],lattice)
	decoded.spawn_offset = location(id,decoded.vehicle_spawn,lattice)-decoded.origin
	var paths: Dictionary[String, bool] = {}
	if forecourts.has(id):
		paths[forecourts[id]] = true
	for entry: Dictionary in decoded.objects:
		# Keep the university behind the dome and clear the west hotel block.
		if id=="capitol" and profile.austin and entry.id=="ut_tower_12":
			entry.transform.pos = [-17,0,-137]
			entry.transform.scale = [.61,.61,.61]
		entry.position_in_sector = location(id,entry.transform.pos,lattice)-decoded.origin
		var path := resolver.lookup(entry)
		entry.resolved = path
		if not path.is_empty():
			paths[path] = true
		var tag: String = entry.asset_tag.get_slice(".",1)
		if path.is_empty() and Civic.supports(tag):
			var dims: Array = entry.fallback_greybox.size
			var kit: Civic = OriginalMission.new() if resolver.original_mission_ready and OriginalMission.original_slot(str(entry.get("instance_id",entry.id)),tag) else Civic.new()
			kit.prepare(entry.id,tag,Vector3(dims[0],dims[1],dims[2]),entry.fallback_greybox.label)
			entry.prepared_civic = kit
		if rooms.has(tag):
			entry.room_path = rooms[tag]
			paths[rooms[tag]] = true
	if prepare.is_valid():
		prepare.call(id,lattice,decoded.objects)
	output.merge(decoded)
	output.requests = paths.keys()
	output.loading = []

# Bound in-flight native scene loading on mobile, including rapid travel
# across several sectors. Worker-owned output is only read after its task
# has been joined by poll(); desktop retains its existing request cadence.
func can_request_prefetch(data: Dictionary) -> bool:
	if not mobile_prefetch:
		return true
	if data.loading.size()>=MOBILE_PREFETCH_PER_SECTOR:
		return false
	var in_flight := 0
	for other: Dictionary in jobs.values():
		if other.task==-1:
			var loading: Array = other.output.get("loading",[])
			in_flight += loading.size()
			if in_flight>=MOBILE_PREFETCH_TOTAL:
				return false
	return true

# Request or collect one unique model per publication unit.
func poll(id: String, job: Dictionary) -> String:
	if job.task!=-1:
		if not WorkerThreadPool.is_task_completed(job.task):
			return ""
		WorkerThreadPool.wait_for_task_completion(job.task)
		job.task = -1
	var data: Dictionary = job.output
	if wanted.has(id) and not data.is_empty() and not data.requests.is_empty() and can_request_prefetch(data):
		var path: String = data.requests.pop_back()
		if ResourceLoader.load_threaded_request(path,"PackedScene")==OK:
			data.loading.append(path)
		else:
			failed = true
		return "request"
	if not data.is_empty() and not data.loading.is_empty():
		var path: String = data.loading.back()
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return ""
		data.loading.pop_back()
		var scene := ResourceLoader.load_threaded_get(path) as PackedScene
		if scene:
			job.scenes[path] = scene
		else:
			failed = true
		return "prefetch"
	# A wanted sector may be waiting for another sector's in-flight
	# requests. Do not start it, erase the job, or drop its unread paths.
	if wanted.has(id) and not data.is_empty() and not data.requests.is_empty():
		return ""
	jobs.erase(id)
	if wanted.has(id):
		if not data.is_empty():
			scenes[id] = job.scenes
		start_sector(id,data)
	return "sector"

func discard_pending() -> void:
	steps.clear()
	if pending:
		pending.free()
		pending = null
	if room:
		room.free()
		room = null

func _exit_tree() -> void:
	southern.close()
	discard_pending()
	for job: Dictionary in jobs.values():
		if job.task!=-1:
			WorkerThreadPool.wait_for_task_completion(job.task)
		# Balance outstanding requests once, even when quitting during travel.
		for path: String in job.output.get("loading",[]):
			ResourceLoader.load_threaded_get(path)

func location(id: String, offset: Array, lattice: Dictionary = profile.route_nodes) -> Vector3:
	var origin: Vector2 = centers[id]
	var at := Vector3(origin.x+offset[0],0,origin.y+offset[2])
	var local := at-atlas_offset
	if id=="waco_bridge":
		at.y = profile.deck(local.x,local.z,lattice)+.21+offset[1]
	else:
		at.y = profile.grade(local.x,local.z,lattice)+offset[1]
	return at

func start_sector(id: String, data: Dictionary) -> void:
	if data.get("id","")!=id or data.get("xz",[])!=catalog[id].xz:
		failed = true
		push_error("Bad sector "+id)
		return
	var root := Node3D.new()
	root.name = id
	root.position = data.origin
	root.set_meta("title",data.title)
	root.set_meta("hooks",data.hooks)
	add_child(root)
	var marker := Marker3D.new()
	marker.name = "VehicleSpawn"
	marker.position = data.spawn_offset
	root.add_child(marker)
	loaded[id] = root
	building[id] = data.objects
	sector = id
	if forecourts.has(id) and scenes[id].has(forecourts[id]):
		root.add_child(scenes[id][forecourts[id]].instantiate())
	sector_started.emit(id,data.objects)
	if id=="capitol" and profile.austin:
		preload("res://world/south/congress.gd").new().schedule(root,profile,steps)

func place(id: String, entry: Dictionary) -> void:
	if not entry.get("resolved","").is_empty():
		entry.prefetched = scenes[id].get(entry.resolved)
	var part := resolver.create(entry,steps)
	part.set_meta("sector_id",id)
	if entry.has("room_path") and scenes[id].has(entry.room_path):
		part.set_meta("interior_scene",scenes[id][entry.room_path])
	if entry.has("local_position"):
		var pos: Array = entry.local_position
		part.position = Vector3(pos[0],pos[1],pos[2])
	else:
		part.position = entry.position_in_sector
	pending = part
	sector = id
	if entry.asset_tag.begins_with("npc.") or (entry.get("sign",false) and not Civic.supports(entry.asset_tag.get_slice(".",1))):
		preload("res://world/sign_paint.gd").on(part,entry)
	if entry.has("light"):
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0,entry.fallback_greybox.size[1],1)
		lamp.light_color = Color(entry.light)
		lamp.omni_range = 14
		part.add_child(lamp)

func busy() -> bool:
	return not jobs.is_empty() or not building.is_empty() or pending!=null or southern.busy()

func _process(_delta: float) -> void:
	if not busy():
		return
	var allowance := budget.begin()
	if allowance<=0:
		return
	var start := Time.get_ticks_usec()
	# Leave time for the city and street publishers while the world is live.
	var limit := start+(allowance if budget.travel or southern.available() else mini(400,allowance))
	var stage := ""
	for step: int in (32 if budget.travel else 4):
		stage = publish()
		if stage in ["poll","room instantiation","room attachment"] or Time.get_ticks_usec()>=limit-100 or not busy() or (not budget.travel and stage in ["placement","sector"]):
			break
	var elapsed := Time.get_ticks_usec()-start
	budget.finish(elapsed,false)
	published_frames += 1
	total_us += elapsed
	if elapsed>SLICE_US:
		overshoots += 1
	if elapsed>peak_us:
		peak_us = elapsed
		peak_stage = stage

func publish() -> String:
	if not steps.is_empty():
		var action: Callable = steps.pop_front()
		if action.is_valid():
			action.call()
		return "detail"
	if pending:
		if pending.has_meta("interior_scene"):
			room = pending.get_meta("interior_scene").instantiate()
			pending.remove_meta("interior_scene")
			return "room instantiation"
		if room:
			pending.set_meta("prepared_room",room)
		loaded[sector].add_child(pending)
		instantiated.emit(sector,pending)
		if room:
			pending.remove_meta("prepared_room")
		if building[sector].is_empty():
			building.erase(sector)
			scenes.erase(sector)
			if sector=="fort_hood":
				preload("res://world/private_fort_hood_aircraft.gd").deferred_mount(loaded[sector])
			if sector=="nukees":
				preload("res://world/private_comanche_scout.gd").deferred_mount(loaded[sector])
		pending = null
		if room:
			if not room.get_parent():
				room.free()
			room = null
			return "room attachment"
		return "attachment"
	for id: String in jobs.keys():
		var stage := poll(id,jobs[id])
		if not stage.is_empty():
			return stage
	for id: String in building.keys():
		var entries: Array = building[id]
		if entries.is_empty():
			building.erase(id)
			scenes.erase(id)
		else:
			place(id,entries.pop_back())
		return "placement"
	return southern.publish(self)

func clear() -> void:
	southern.reset(loaded.get("river_walk"))
	discard_pending()
	for node: Node3D in loaded.values():
		node.queue_free()
	loaded.clear()
	building.clear()
	scenes.clear()
	wanted.clear()
