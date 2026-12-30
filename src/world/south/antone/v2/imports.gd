extends RefCounted

# These resources have already been imported by Godot and verified at the
# owner's pack boundary. Let the engine prepare the PackedScenes, but leave
# instantiation and registration to the usual one-page publication queue.
const City = preload("res://world/south/austin_stock.gd")
const ReviewGate = preload("res://world/south/antone/v2/review_gate.gd")
const Counters = preload("res://world/south/antone/v2/counters.gd")
const Neighbours = preload("res://world/south/antone/v2/neighbours.gd")
var paths := {}
var pending: Array[String] = []
var cache: Array[Resource] = []


func collect(batches: Dictionary) -> void:
	var kit = ReviewGate.kit()
	for batch: Dictionary in batches.values():
		var key: String = batch.model
		if City.records.has(key) and not City.meshes.has(key):
			paths[City.ROOT+City.records[key].group+"/model.glb"] = true
	if kit.loaded:
		for block: Array in Counters.FIXTURES.values():
			for fixture: Array in block:
				if not kit.stock.has(fixture[0]):
					paths["res://"+kit.Collection.PIECES[fixture[0]][0]+".glb"] = true
	if Neighbours.records:
		for block: Array in Neighbours.POSTS.values():
			for role: Array in block:
				paths[Neighbours.ROOT+"models/"+role[1]+".glb"] = true


func busy() -> bool:
	return not paths.is_empty() or not pending.is_empty()


func clear() -> void:
	paths.clear()
	cache.clear()


func close() -> void:
	clear()
	for path: String in pending:
		ResourceLoader.load_threaded_get(path)
	pending.clear()


func poll(keep: bool) -> String:
	# Match the North library's headless dummy renderer path: one actual
	# synchronous PackedScene per publication unit. Never start a threaded
	# render-resource import on the dummy backend. Graphical behavior below
	# remains byte-for-byte the original four-request queue.
	if DisplayServer.get_name()=="headless":
		if not pending.is_empty():
			return "district error"
		if paths.is_empty():
			return "poll"
		var path: String = paths.keys()[0]
		paths.erase(path)
		var resource := ResourceLoader.load(path,"PackedScene") as PackedScene
		if not resource:
			return "district error"
		if keep:
			cache.append(resource)
		return "district import"
	if paths and pending.size()<4:
		var path: String = paths.keys()[0]
		paths.erase(path)
		if ResourceLoader.load_threaded_request(path,"PackedScene")!=OK:
			return "district error"
		pending.append(path)
		return "district request"
	for path: String in pending:
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var resource := ResourceLoader.load_threaded_get(path)
		pending.erase(path)
		if not resource is PackedScene:
			return "district error"
		if keep:
			cache.append(resource)
		return "district import"
	return "poll"
