extends Node3D

const Plan = preload("res://world/cities/plan.gd")
const Blocks = preload("res://world/cities/blocks.gd")
const Budget = preload("res://world/publish_budget.gd")
const Mount = preload("res://world/cities/tile_mount.gd")
# Reserve time for the last non-preemptible physics or buffer submission.
const RESERVE_US := 480


class Producer:
	var worker := Blocks.new()
	var task: int
	var page: Array[Blocks.Packet] = []


var budget: Budget
var layout := Plan.new()
var kit := Mount.new()
var jobs: Dictionary[String, Producer] = {}
var active: Dictionary[String, Node3D] = {}
var totals: Dictionary[String, int] = {}
var cancelled: Array[Producer] = []
var peak_us := 0
var over := 0
var ticks := 0
var travel_peak_us := 0
var travel_ticks := 0


func setup(world: Node3D) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	budget = world.budget
	layout.setup(world)
	kit.setup(world.resolver)


func request(at: Vector3) -> void:
	var p := Vector2(at.x,at.z)
	for id: String in Plan.AREAS:
		var bounds: Rect2 = Plan.AREAS[id]
		if bounds.grow(540).has_point(p):
			if not jobs.has(id) and not active.has(id):
				var source := Producer.new()
				source.worker.id = id
				source.worker.layout = layout
				source.worker.focus = p
				source.worker.fallback = kit.fallback.duplicate()
				source.worker.utility = kit.utility.duplicate(true)
				source.task = WorkerThreadPool.add_task(source.worker.survey)
				jobs[id] = source
		elif not bounds.grow(710).has_point(p):
			if kit.district==id:
				kit.discard()
			if jobs.has(id):
				if jobs[id].task>=0:
					cancelled.append(jobs[id])
				jobs.erase(id)
			if active.has(id):
				active[id].queue_free()
				active.erase(id)


func reap() -> void:
	for i in range(cancelled.size()-1,-1,-1):
		var task := cancelled[i].task
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			cancelled.remove_at(i)


func next_packet() -> bool:
	for id: String in jobs.keys():
		var source := jobs[id]
		if source.page.is_empty():
			if source.task<0:
				jobs.erase(id)
				continue
			if not WorkerThreadPool.is_task_completed(source.task):
				continue
			WorkerThreadPool.wait_for_task_completion(source.task)
			# Swap ownership after joining. The worker can prepare the next
			# page without touching any array being consumed on the main thread.
			var worker := source.worker
			source.page = worker.ready
			worker.ready = []
			if not active.has(id):
				var hub := Node3D.new()
				hub.name = id
				add_child(hub)
				active[id] = hub
				totals[id] = worker.total
			source.task = -1
			if not worker.queue.is_empty():
				source.task = WorkerThreadPool.add_task(worker.prepare)
			if source.page.is_empty():
				continue
		kit.start(id,source.page.pop_back())
		return true
	return false


func busy() -> bool:
	return kit.body!=null or not jobs.is_empty() or not cancelled.is_empty()


func _process(_delta: float) -> void:
	if not busy():
		return
	var remaining := budget.begin()
	if remaining<=RESERVE_US:
		return
	var start := Time.get_ticks_usec()
	var allowance := mini(Budget.LIMIT_US,remaining)-RESERVE_US
	# Leave margin for scheduler jitter during normal gameplay. An explicit
	# loading screen can consume full slices, still reporting actual time.
	var deadline := start+(8500 if budget.travel else mini(allowance,550))
	reap()
	for step in (16 if budget.travel else 2):
		if Time.get_ticks_usec()>=deadline:
			break
		if kit.body==null and not next_packet():
			break
		if not kit.advance(active[kit.district],deadline):
			break
	var elapsed := Time.get_ticks_usec()-start
	budget.finish(elapsed,true)
	if budget.travel:
		travel_peak_us = maxi(travel_peak_us,elapsed)
		travel_ticks += 1
	else:
		peak_us = maxi(peak_us,elapsed)
		over += int(elapsed>Budget.LIMIT_US)
		ticks += 1


func _exit_tree() -> void:
	kit.discard()
	for source: Producer in jobs.values():
		if source.task>=0:
			WorkerThreadPool.wait_for_task_completion(source.task)
	for source in cancelled:
		WorkerThreadPool.wait_for_task_completion(source.task)
