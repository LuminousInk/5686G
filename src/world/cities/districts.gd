extends Node3D

const Plan = preload("res://world/cities/plan.gd")
var layout := Plan.new()
var kit := preload("res://world/cities/blocks.gd").new()
var jobs := {}
var active := {}
var wants := {}
var pending := []
var tiles := {}
var totals := {}
var peak_us := 0
var over := 0
var ticks := 0
var assembly := {}
var current := []


func setup(world) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	layout.setup(world)
	kit.setup(world.resolver,world.relief)


func request(at: Vector3) -> void:
	var p := Vector2(at.x,at.z)
	for id in Plan.AREAS:
		var bounds: Rect2 = Plan.AREAS[id]
		if bounds.grow(540).has_point(p):
			wants[id] = true
			if not jobs.has(id) and not active.has(id):
				var output := {}
				var task := WorkerThreadPool.add_task(layout.generate.bind(id,output,p))
				jobs[id] = {"task":task,"result":output}
		elif not bounds.grow(710).has_point(p):
			wants.erase(id)
			if not current.is_empty() and current[0]==id:
				discard()
			if active.has(id):
				pending = pending.filter(func(item): return item[0]!=id)
				active[id].queue_free()
				active.erase(id)
				tiles.erase(id)


func discard() -> void:
	if not assembly.is_empty():
		assembly.body.free()
		assembly = {}
	current = []


func publish(start: int) -> void:
	for id in jobs.keys():
		var job: Dictionary = jobs[id]
		if not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		jobs.erase(id)
		if wants.has(id):
			var hub := Node3D.new()
			hub.name = id
			add_child(hub)
			active[id] = hub
			tiles[id] = job.result.tiles
			totals[id] = job.result.total
			pending.append_array(job.result.queue)
		return
	if current.is_empty():
		if pending.is_empty():
			return
		current = pending.pop_back()
		assembly = kit.begin(current[0],current[1],tiles[current[0]][current[1]],current[2])
	if not assembly.has("ready"):
		assembly.ready = kit.advance(assembly,current[0],tiles[current[0]][current[1]],current[2],start)
		if not assembly.ready:
			assembly.erase("ready")
			return
		if Time.get_ticks_usec()-start>350:
			return
	if assembly.parcels.is_empty():
		assembly.body.free()
	else:
		active[current[0]].add_child(assembly.body)
	assembly = {}
	current = []


func busy() -> bool:
	return not current.is_empty() or not jobs.is_empty() or not pending.is_empty()


func _process(_delta: float) -> void:
	if not busy():
		return
	var start := Time.get_ticks_usec()
	publish(start)
	var elapsed := Time.get_ticks_usec()-start
	peak_us = maxi(peak_us,elapsed)
	over += int(elapsed>2000)
	ticks += 1


func _exit_tree() -> void:
	discard()
	for job in jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
