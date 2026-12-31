extends Marker3D

# Optional sibling of TaylorReceiving, BlacklandSeed and RelayHill. Call
# bind_site on the corridor once. No changes to the canonical sector list,
# forecourts scene, save objects, traffic, ground profile or site transforms.
const Plat = preload("plat.gd")
const Stock = preload("stock.gd")
const Store = preload("store.gd")
const Streets = preload("streets.gd")
const Pavement = preload("../forecourts/pavement.gd")
const SITE := "TaylorCompanyTown"
var plat
var specs := {}
var stock := {}
var loading := ""
var waiting := []
var lots := {}
var store_frames := {}
var done := false


static func bind_site(corridor) -> void:
	var stream = corridor.sectors
	var callback := begin.bind(stream)
	if not stream.sector_started.is_connected(callback):
		stream.sector_started.connect(callback)


static func begin(id: String, _entries: Array, stream) -> void:
	if id!="wattz":
		return
	var sector: Node3D = stream.loaded[id]
	if sector.has_node(SITE):
		return
	var models := Plat.available(stream.resolver)
	if models.is_empty():
		return
	var site := new()
	site.name = SITE
	site.plat = Plat.new(stream)
	site.specs = models
	var fixtures := Store.records(stream.resolver)
	if not fixtures.is_empty():
		site.store_frames = Store.poses(site.plat)
		if not site.store_frames.is_empty():
			site.specs.merge(fixtures)
	site.waiting = site.specs.keys()
	sector.add_child(site)
	stream.steps.append(site.step)


func _exit_tree() -> void:
	if loading!="":
		ResourceLoader.load_threaded_get(loading)
		loading = ""


# Publish through the ordinary sector queue so the travel desk waits for
# collision even when gameplay is paused. Unload cancels remaining steps.
func step() -> void:
	if not advance():
		queue_free()
		push_warning("Held Taylor housing. Check the fitted archive scenes and grade.")
	elif not done:
		plat.stream.steps.append(step)


func advance() -> bool:
	if not waiting.is_empty():
		var code: String = waiting.back()
		var spec: Dictionary = specs[code]
		if loading.is_empty():
			if ResourceLoader.load_threaded_request(spec.mesh_path,"PackedScene")!=OK:
				return reject(code)
			loading = spec.mesh_path
			return true
		if ResourceLoader.load_threaded_get_status(loading)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return true
		var scene := ResourceLoader.load_threaded_get(loading) as PackedScene
		loading = ""
		if not scene or scene.resource_path!=spec.mesh_path:
			return reject(code)
		var entry := Stock.inspect(scene)
		if entry.is_empty():
			return reject(code)
		if Plat.SOURCES.has(code):
			if not Stock.fitted(entry,code):
				return false
		elif entry.triangles!=spec.triangles:
			return reject(code)
		stock[code] = entry
		waiting.pop_back()
		return true
	if lots.size()<Plat.HOMES.size():
		var lot: Array = Plat.HOMES[lots.size()]
		var frame: Transform3D = plat.home_pose(lot)
		if not frame.is_finite() or lots.has(lot[0]):
			return false
		lots[lot[0]] = global_transform.affine_inverse()*frame
		return true
	for lot in Plat.HOMES:
		var spec: Dictionary = specs[lot[1]].duplicate()
		spec.id = "taylor_"+lot[0]
		spec.instance_id = "wattz_"+spec.id
		var house := Stock.body(stock[lot[1]],spec.id)
		house.transform = lots[lot[0]]
		plat.stream.resolver.tag(house,spec,spec.mesh_path)
		add_child(house)
	if not store_frames.is_empty():
		Store.publish(self,stock,store_frames)
	Streets.build(self,Pavement)
	done = true
	return true

# A failed optional counter removes all its props. It cannot substitute
# for a missing house or suppress independently verified architecture.
func reject(code: String) -> bool:
	if Plat.SOURCES.has(code):
		return false
	store_frames.clear()
	for key in Store.MEMBERS:
		waiting.erase(key)
		stock.erase(key)
	return true
