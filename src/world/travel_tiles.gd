extends "res://world/caliche.gd"

# Cache only immutable lattice samples for this terrain's relief profile.
# Caliche still chooses the resident tiles and owns apron shaping, Terrain3D
# resources, map updates and collision. Twelve 256² float grids cost 3 MiB.
const MAX_CACHED := 12
const Relief = preload("res://world/relief.gd")
var cache: Dictionary[Vector2i, Samples] = {}
var tasks: Dictionary[Vector2i, Samples] = {}
var hits := 0
var misses := 0


class Samples:
	var task: int
	var stop := Semaphore.new()
	var complete := false
	var depot: Vector3
	var x0: float
	var z0: float
	# Caliche writes a 32-bit Color channel. Keep the same precision here.
	var heights := PackedFloat32Array()

	# Match the original lattice exactly. Never use the shared route_nodes
	# dictionary or touch a node, image or physics server from this worker.
	func bake(profile: Relief, tile: Vector2i) -> void:
		# Newer relief profiles own the apron adjustment. Use their uncached
		# sampler, leaving the shared road lattice to the main thread.
		var sample := Callable(profile,"terrain_node") if profile.has_method("terrain_node") else profile.ground
		depot = profile.depot
		x0 = tile.x*TILE+depot.x
		z0 = tile.y*TILE+depot.z
		heights.resize(PIXELS*PIXELS)
		for y in PIXELS:
			if stop.try_wait():
				return
			var z := z0+y*STEP
			for x in PIXELS:
				heights[y*PIXELS+x] = sample.call(x0+x*STEP,z)
		complete = true

	func ground(x: float, z: float) -> float:
		return heights[roundi((z-z0)/STEP)*PIXELS+roundi((x-x0)/STEP)]

	func terrain_node(x: int, z: int) -> float:
		return ground(x,z)


func prefetch(at: Vector3) -> void:
	# Predict Caliche's 800 m window only for paused travel. A live drive or
	# a miss outside this prediction always falls back to original generation.
	var needed := {}
	for x in [-800,0,800]:
		for z in [-800,0,800]:
			var tile := Vector2i(floori((at.x+x)/TILE),floori((at.z+z)/TILE))
			needed[tile] = true
	for tile: Vector2i in needed:
		if tiles.has(tile):
			continue
		if cache.has(tile):
			var recent := cache[tile]
			cache.erase(tile)
			cache[tile] = recent
			hits += 1
			continue
		misses += 1
		var samples := Samples.new()
		samples.task = WorkerThreadPool.add_task(samples.bake.bind(relief,tile))
		if samples.task>=0:
			tasks[tile] = samples


func cancel_jobs() -> void:
	for samples: Samples in tasks.values():
		samples.stop.post()


func wait_for_tiles(checkpoint: Callable) -> void:
	var cancelled := false
	while not tasks.is_empty():
		if not cancelled and await checkpoint.call():
			cancelled = true
			cancel_jobs()
		for tile: Vector2i in tasks.keys():
			var samples := tasks[tile]
			if WorkerThreadPool.is_task_completed(samples.task):
				WorkerThreadPool.wait_for_task_completion(samples.task)
				tasks.erase(tile)
				if samples.complete and not cancelled:
					cache[tile] = samples
					if cache.size()>MAX_CACHED:
						cache.erase(cache.keys()[0])
		if not tasks.is_empty():
			await get_tree().process_frame


func generate(tile: Vector2i) -> void:
	if not cache.has(tile):
		super.generate(tile)
		return
	# The terrain's local sampler is swapped only for this synchronous call.
	# The corridor, roads and worker jobs always retain the real profile.
	var profile = relief
	relief = cache[tile]
	super.generate(tile)
	relief = profile


func _exit_tree() -> void:
	cancel_jobs()
	for samples: Samples in tasks.values():
		WorkerThreadPool.wait_for_task_completion(samples.task)
	tasks.clear()
