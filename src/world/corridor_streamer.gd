extends Node3D

# Read sector payloads off the scene thread. Only the main thread attaches physics.
const SLICE_US := 2000
var catalog := {}
var loaded := {}
var jobs := {}
var building := {}
var wanted := {}
var world
var resolver
var peak_us := 0
var failed := false
var pending: Node3D
var sector := ""


func setup(owner_world) -> void:
	world = owner_world
	top_level = true
	global_transform = Transform3D.IDENTITY
	resolver = world.resolver
	for entry in world.plan.sectors:
		catalog[entry.id] = entry


func request(at: Vector3) -> void:
	var here := Vector2(at.x,at.z)
	for id in catalog:
		var p: Array = catalog[id].xz
		var distance := here.distance_to(Vector2(p[0],p[1]))
		if distance>1050:
			wanted.erase(id)
			if loaded.has(id):
				loaded[id].queue_free()
				loaded.erase(id)
				building.erase(id)
		elif distance<900 and not wanted.has(id):
			wanted[id] = true
			if not jobs.has(id):
				var thread := Thread.new()
				jobs[id] = thread
				thread.start(read_zone.bind(id))


func read_zone(id: String) -> Dictionary:
	var file := ProjectSettings.globalize_path("res://../content/zones/"+id+".json")
	var decoded = JSON.parse_string(FileAccess.get_file_as_string(file))
	return decoded if decoded is Dictionary else {}


func _exit_tree() -> void:
	if pending:
		pending.free()
	for thread in jobs.values():
		thread.wait_to_finish()


func location(id: String, offset: Array) -> Vector3:
	var origin: Array = catalog[id].xz
	var at := Vector3(origin[0]+offset[0],0,origin[1]+offset[2])
	var local: Vector3 = at-world.position
	at.y = world.relief.grade(local.x,local.z)+offset[1]
	if id=="waco_bridge":
		at.y = world.relief.deck(local.x,local.z)+.21+offset[1]
	return at


func start_sector(id: String, data: Dictionary) -> void:
	if data.get("id","")!=id or data.get("xz",[])!=catalog[id].xz:
		failed = true
		push_error("Bad sector "+id)
		return
	var root := Node3D.new()
	root.name = id
	root.position = location(id,[0,0,0])
	root.set_meta("title",data.title)
	root.set_meta("hooks",data.hooks)
	add_child(root)
	var marker := Marker3D.new()
	marker.name = "VehicleSpawn"
	marker.position = location(id,data.vehicle_spawn)-root.position
	root.add_child(marker)
	loaded[id] = root
	building[id] = data.objects


func place(id: String, entry: Dictionary) -> void:
	var resource: String = entry.asset_tag.get_slice(".",1)
	if entry.instance_id in world.game.progress.salvaged:
		return
	var part: Node3D = resolver.create(entry)
	if resource in ["metal_scrap","wood_scrap","food","water","rubber","circuitry"]:
		part.set_meta("resource_id",resource)
	part.position = location(id,entry.transform.pos)-loaded[id].position
	pending = part
	sector = id
	if entry.asset_tag.begins_with("npc.") or entry.get("sign",false):
		var label := Label3D.new()
		label.text = entry.fallback_greybox.label
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = entry.fallback_greybox.size[1]+.5
		label.pixel_size = .01
		label.visibility_range_end = 55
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
	if pending:
		if building.has(sector):
			loaded[sector].add_child(pending)
			if building[sector].is_empty():
				building.erase(sector)
		else:
			pending.free()
		pending = null
	for id in jobs.keys():
		if jobs[id].is_alive():
			continue
		var data: Dictionary = jobs[id].wait_to_finish()
		jobs.erase(id)
		if wanted.has(id):
			start_sector(id,data)
		peak_us = maxi(peak_us,Time.get_ticks_usec()-start)
		return
	for id in building.keys():
		var entries: Array = building[id]
		var done := 0
		while not entries.is_empty() and Time.get_ticks_usec()-start<SLICE_US-1300 and done<1:
			place(id,entries.pop_back())
			done += 1
		if entries.is_empty() and not pending:
			building.erase(id)
		break
	peak_us = maxi(peak_us,Time.get_ticks_usec()-start)

func salvage(part: Node) -> bool:
	if not part or not part.has_meta("resource_id"):
		return false
	var key: String = part.get_meta("instance_id")
	if key in world.game.progress.salvaged or not world.game.bag.exchange({part.get_meta("resource_id"):1}):
		return false
	world.game.progress.salvaged.append(key)
	part.queue_free()
	return true


func clear() -> void:
	if pending:
		pending.free()
		pending = null
	for node in loaded.values():
		node.queue_free()
	loaded.clear()
	building.clear()
	wanted.clear()
