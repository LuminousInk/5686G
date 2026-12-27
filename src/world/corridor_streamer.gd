extends Node3D

# Read sector payloads off the scene thread. Only the main thread attaches physics.
signal instantiated(id: String, part: Node3D)
signal sector_started(id: String, entries: Array)

const Civic = preload("res://world/civic.gd")
const SLICE_US := 2000
var catalog := {}
var loaded := {}
var jobs := {}
var building := {}
var wanted := {}
var profile
var atlas_offset: Vector3
var resolver
var peak_us := 0
var published_frames := 0
var overshoots := 0
var total_us := 0
var peak_stage := ""
var failed := false
var pending: Node3D
var room: Node3D
var sector := ""


func setup(owner_world) -> void:
	profile = owner_world.relief
	atlas_offset = owner_world.position
	top_level = true
	global_transform = Transform3D.IDENTITY
	resolver = owner_world.resolver
	for entry in owner_world.plan.sectors:
		catalog[entry.id] = entry


func request(at: Vector3, radius := 900.) -> void:
	var here := Vector2(at.x,at.z)
	for id in catalog:
		var p: Array = catalog[id].xz
		var distance := here.distance_to(Vector2(p[0],p[1]))
		if distance>radius+150:
			wanted.erase(id)
			if loaded.has(id):
				loaded[id].queue_free()
				loaded.erase(id)
				building.erase(id)
		elif distance<radius and not wanted.has(id):
			wanted[id] = true
			if not jobs.has(id):
				var output := {}
				var task := WorkerThreadPool.add_task(read_zone.bind(id,output))
				jobs[id] = {"task":task,"output":output}


func read_zone(id: String, output: Dictionary) -> void:
	var file := ProjectSettings.globalize_path("res://../content/zones/"+id+".json")
	var decoded = JSON.parse_string(FileAccess.get_file_as_string(file))
	if decoded is Dictionary and decoded.get("id","")==id and decoded.get("xz",[])==catalog[id].xz:
		var lattice := {}
		decoded.origin = location(id,[0,0,0],lattice)
		decoded.spawn_offset = location(id,decoded.vehicle_spawn,lattice)-decoded.origin
		# Keep the resources alive until publication. Parsing and disk I/O
		# happen on the worker. Scene instantiation stays on the main thread.
		for entry in decoded.get("objects",[]):
			entry.position_in_sector = location(id,entry.transform.pos,lattice)-decoded.origin
			var path: String = resolver.lookup(entry)
			entry.resolved = path
			if not path.is_empty():
				entry.prefetched = load(path)
			var tag: String = entry.asset_tag.get_slice(".",1)
			if path.is_empty() and Civic.supports(tag):
				var dims: Array = entry.fallback_greybox.size
				var kit := Civic.new()
				kit.prepare(entry.id,tag,Vector3(dims[0],dims[1],dims[2]),entry.fallback_greybox.label)
				entry.prepared_civic = kit
			if not tag in preload("res://world/garden.gd").ROOMS:
				continue
			var room := "res://interiors/"+tag+".tscn"
			if ResourceLoader.exists(room,"PackedScene"):
				entry.room = load(room)
		output.merge(decoded)


func discard_pending() -> void:
	if pending:
		pending.free()
		pending = null
	if room:
		room.free()
		room = null


func _exit_tree() -> void:
	discard_pending()
	for job in jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)


func location(id: String, offset: Array, lattice: Dictionary = profile.route_nodes) -> Vector3:
	var origin: Array = catalog[id].xz
	var at := Vector3(origin[0]+offset[0],0,origin[1]+offset[2])
	var local: Vector3 = at-atlas_offset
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
	sector_started.emit(id,data.objects)


func place(id: String, entry: Dictionary) -> void:
	var part: Node3D = resolver.create(entry)
	part.set_meta("sector_id",id)
	if entry.has("room"):
		part.set_meta("interior_scene",entry.room)
	if entry.has("local_position"):
		var pos: Array = entry.local_position
		part.position = Vector3(pos[0],pos[1],pos[2])
	else:
		part.position = entry.position_in_sector
	pending = part
	sector = id
	if entry.asset_tag.begins_with("npc.") or (entry.get("sign",false) and not Civic.supports(entry.asset_tag.get_slice(".",1))):
		var label := Label3D.new()
		label.text = entry.fallback_greybox.label
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = entry.fallback_greybox.size[1]+.5
		label.pixel_size = .01
		label.visibility_range_end = 6 if entry.asset_tag.begins_with("npc.") else 55
		part.add_child(label)
	if entry.has("light"):
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0,entry.fallback_greybox.size[1],1)
		lamp.light_color = Color(entry.light)
		lamp.omni_range = 14
		part.add_child(lamp)


func _process(_delta: float) -> void:
	if jobs.is_empty() and building.is_empty() and pending==null:
		return
	var start := Time.get_ticks_usec()
	var stage := publish(start)
	var elapsed := Time.get_ticks_usec()-start
	published_frames += 1
	total_us += elapsed
	if elapsed>SLICE_US:
		overshoots += 1
	if elapsed>peak_us:
		peak_us = elapsed
		peak_stage = stage


func publish(start: int) -> String:
	if pending:
		if not building.has(sector):
			discard_pending()
			return "cancel"
		# A static room can contain dozens of physics and rendering nodes.
		# Instantiate it detached, then publish it with its anchor on the next tick.
		if pending.has_meta("interior_scene"):
			room = pending.get_meta("interior_scene").instantiate()
			pending.remove_meta("interior_scene")
			return "room instantiation"
		if room:
			pending.set_meta("prepared_room",room)
		loaded[sector].add_child(pending)
		instantiated.emit(sector,pending)
		if building[sector].is_empty():
			building.erase(sector)
		if room:
			pending.remove_meta("prepared_room")
			if not room.get_parent():
				room.free()
			room = null
			pending = null
			return "room attachment"
		pending = null
		if Time.get_ticks_usec()-start>=SLICE_US/8:
			return "attachment"
	for id in jobs.keys():
		if not WorkerThreadPool.is_task_completed(jobs[id].task):
			continue
		WorkerThreadPool.wait_for_task_completion(jobs[id].task)
		var data: Dictionary = jobs[id].output
		jobs.erase(id)
		if wanted.has(id):
			start_sector(id,data)
		return "sector"
	for id in building.keys():
		var entries: Array = building[id]
		if not entries.is_empty() and Time.get_ticks_usec()-start<SLICE_US/8:
			place(id,entries.pop_back())
		if entries.is_empty() and not pending:
			building.erase(id)
		return "placement"
	return "poll"


func clear() -> void:
	discard_pending()
	for node in loaded.values():
		node.queue_free()
	loaded.clear()
	building.clear()
	wanted.clear()
