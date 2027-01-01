extends Marker3D

# Optional sibling of TaylorReceiving, BlacklandSeed and RelayHill. Call
# bind_site on the corridor once. No changes to the canonical sector list,
# forecourts scene, save objects, traffic, ground profile or site transforms.
const Plat = preload("plat.gd")
const Stock = preload("stock.gd")
const Store = preload("store.gd")
const Streets = preload("streets.gd")
const SITE := "TaylorCompanyTown"
var plat
var specs := {}
var stock := {}
var loading := ""
var waiting := []
var lots := {}
var store_frames := {}
var done := false
var verification := -1
var result := {}
var peak_step_us := 0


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
	var models := Plat.candidates(stream.resolver)
	if models.is_empty():
		return
	var site := new()
	site.name = SITE
	site.plat = Plat.new(stream)
	site.specs = models
	sector.add_child(site)
	site.verification = WorkerThreadPool.add_task(verify.bind(models,stream.resolver,site.result))
	stream.steps.append(site.step)


# The same read-only reference and mount tables as the sector workers.
# Keep digest passes off the frame that attaches the original factory.
static func verify(models: Dictionary, resolver, out: Dictionary) -> void:
	if Plat.approved(models):
		out.fixtures = Store.records(resolver)


func _exit_tree() -> void:
	if verification!=-1:
		WorkerThreadPool.wait_for_task_completion(verification)
		verification = -1
	if loading!="":
		ResourceLoader.load_threaded_get(loading)
		loading = ""


# Publish through the ordinary sector queue so the travel desk waits for
# collision even when gameplay is paused. Unload cancels remaining steps.
func step() -> void:
	if is_queued_for_deletion() or plat.stream.loaded.get("wattz")!=get_parent():
		return
	var start := Time.get_ticks_usec()
	var accepted := advance()
	peak_step_us = maxi(peak_step_us,Time.get_ticks_usec()-start)
	if not accepted:
		queue_free()
		push_warning("Held Taylor housing. Check the fitted archive scenes and grade.")
	elif not done:
		plat.stream.steps.append(step)


func advance() -> bool:
	if verification!=-1:
		if not WorkerThreadPool.is_task_completed(verification):
			return true
		WorkerThreadPool.wait_for_task_completion(verification)
		verification = -1
		if not result.has("fixtures"):
			return false
		if not result.fixtures.is_empty():
			store_frames = Store.poses(plat)
			if not store_frames.is_empty():
				specs.merge(result.fixtures)
		waiting = specs.keys()
		return true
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
		# These fixed addresses do not consume procedural placement IDs.
		var ref: Dictionary = plat.stream.resolver.references[spec.ls_tag]
		for key in ["asset_tag","archive_key","mesh_path","instance_id","ls_tag","fit_sha256"]:
			house.set_meta(key,spec[key])
		for key in ["provider_id","tier"]:
			house.set_meta(key,ref[key])
		house.set_meta("resolved_path",spec.mesh_path)
		house.set_meta("placeholder_pending",false)
		add_child(house)
	if not store_frames.is_empty():
		Store.publish(self,stock,store_frames)
	Streets.build(self,plat)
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
