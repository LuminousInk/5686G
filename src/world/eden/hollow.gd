extends Node3D

# A single visit owns all render and collision data. Unloading the ordinary
# sector drops it. A source-only checkout keeps the original contract intact.
const Stand = preload("res://world/eden/stand.gd")
const Crowns = preload("res://world/eden/crowns.gd")
const Trunks = preload("res://world/eden/trunks.gd")
const ROOT := "res://archive/eden_canopy/"
const PACK := "LoneStarEden.pck"
const DIGEST := "b2eec2637d5e74887b86b65218b1b95827109d6bf82b4120ffc1ac5c5df7d847"
const TREES := {
	1:"tree_01_umbrella_canopy.glb",2:"tree_02_autumn_orange.glb",4:"tree_04_autumn_crimson.glb",
	5:"tree_05_flattop_amber.glb",9:"tree_09_round_green.glb",10:"tree_10_red_maple.glb",
	12:"tree_12_oak_green.glb",13:"tree_13_autumn_scarlet.glb",14:"tree_14_autumn_rust.glb",
}
static var mounted := false
var world
var task := -1
var ready_to_visit := false
var failed := false
var stand := Stand.new()
var crowns := Crowns.new()
var trunks := Trunks.new()
var loading := ""
var sources: Array[ArrayMesh] = []
var last := Vector3.INF
var contact := Vector3.INF
var pack: String


static func bind_site(corridor) -> void:
	preload("res://world/eden/approach.gd").grade_spur(corridor)
	var works := preload("res://world/eden/waterworks.gd")
	corridor.sectors.sector_started.connect(works.begin.bind(corridor.sectors))
	var directory := OS.get_environment("LONESTAR_MODELS")
	if directory.is_empty():
		if OS.has_feature("editor"):
			return
		directory = OS.get_executable_path().get_base_dir()
	var file := directory.path_join(PACK)
	if FileAccess.file_exists(file):
		corridor.sectors.sector_started.connect(visit.bind(corridor,file))


static func visit(id: String, _entries: Array, corridor, file: String) -> void:
	if id!="eden":
		return
	var sector: Node3D = corridor.sectors.loaded[id]
	if sector.has_node("CrimsonHollow"):
		return
	var trees := new()
	trees.name = "CrimsonHollow"
	trees.world = corridor
	trees.pack = file
	sector.add_child(trees)
	trees.add_to_group("eden_canopy")
	var local_origin: Vector3 = sector.global_position-corridor.position
	trees.task = WorkerThreadPool.add_task(trees.stand.prepare.bind(
			corridor.relief,local_origin,"" if mounted else file,DIGEST))


func _process(_delta: float) -> void:
	if not ready_to_visit:
		if not advance():
			failed = true
			push_warning("Eden pack unavailable or unverified. Keeping existing sector placements.")
			set_process(false)
			return
		if not ready_to_visit:
			return
	var game = world.game
	var position_now: Vector3 = game.car.position if game.car.driving else game.player.position
	var eye := position_now-global_position
	if eye.distance_squared_to(contact)>9.*9.:
		trunks.update(self,eye)
		contact = eye
	var delta_sq := eye.distance_squared_to(last)
	if delta_sq>12.*12.:
		crowns.update(eye)
	elif crowns.publish() and delta_sq>1.15*1.15:
		crowns.schedule(eye)
	else:
		return
	last = eye


func advance() -> bool:
	if task!=-1:
		if not WorkerThreadPool.is_task_completed(task):
			return true
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		if not stand.valid:
			return false
		if not mounted:
			mounted = ProjectSettings.load_resource_pack(pack,false)
			if not mounted:
				return false
	# One threaded file at a time. Several native meshes decoding together
	# can exhaust a small worker pool while waiting for render uploads.
	if sources.size()<stand.MODELS.size():
		if loading.is_empty():
			var next := ROOT+"%02d.res" % stand.MODELS[sources.size()]
			if ResourceLoader.load_threaded_request(next,"ArrayMesh")!=OK:
				return false
			loading = next
			return true
		if ResourceLoader.load_threaded_get_status(loading)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return true
		var model := ResourceLoader.load_threaded_get(loading) as ArrayMesh
		loading = ""
		if not model or model.get_meta("levels",[]).size()!=2 or not model.has_meta("views"):
			return false
		# A non-replacing mount must not bind a different species to these stems.
		if model.get_meta("source","")!=TREES[stand.MODELS[sources.size()]]:
			return false
		sources.append(model)
		return true
	if world.sectors.building.has("eden"):
		return true
	trunks.adopt(get_parent(),stand,crowns,sources)
	crowns.setup(self,stand,sources)
	ready_to_visit = true
	return true


func _exit_tree() -> void:
	crowns.finish()
	if task!=-1:
		WorkerThreadPool.wait_for_task_completion(task)
	if not loading.is_empty():
		ResourceLoader.load_threaded_get(loading)
