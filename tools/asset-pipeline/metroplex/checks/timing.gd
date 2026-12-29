extends SceneTree
# Diagnostic only. Time each standalone assembly while it is mounted on
# the real publisher and physics world. Prefetch is measured separately.
var mode := OS.get_environment("DFW_TIMING")
var game
var w


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.disable_3d = true
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	game = zone.get_node("Game")
	w = game.corridor
	w.set_physics_process(false)
	game.player.set_physics_process(false)
	var sectors = w.sectors
	for i in 5000:
		await process_frame
		if not sectors.busy() and not w.cities.busy():
			break
	sectors.set_process(false)
	var failed := false
	for key in OS.get_cmdline_user_args():
		if not await mount(key):
			failed = true
	zone.queue_free()
	await process_frame
	quit(int(failed))


func mount(key: String) -> bool:
	var path := "res://archive/metroplex/"+key+".tscn"
	var start := Time.get_ticks_usec()
	var packed: PackedScene = load(path)
	if not packed:
		return false
	var s = w.sectors
	print("LOAD ",key," us=",Time.get_ticks_usec()-start)
	# Isolated, disposable root with the ordinary sector origin and lifetime.
	var marker := Marker3D.new()
	marker.position = s.location(key,[0,0,0])
	s.add_child(marker)
	if not s.steps.is_empty():
		return false
	start = Time.get_ticks_usec()
	var thing = packed.instantiate()
	# Use independent launches for the three modes to prevent a warm Jolt
	# shape from a previous pass from distorting first-use costs.
	var inputs := Time.get_ticks_usec()
	if mode=="raw":
		thing.shapes = {}
	elif mode=="whole":
		var source := {}
		for role in thing.shapes:
			var triangles := PackedVector3Array()
			for chunk in thing.shapes[role].get_meta("chunks"):
				triangles.append_array(chunk.get_faces())
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(triangles)
			shape.backface_collision = true
			source[role] = Resource.new()
			source[role].set_meta("chunks",[shape])
		thing.shapes = source
	elif mode not in ["","split"]:
		return false
	start += Time.get_ticks_usec()-inputs
	marker.add_child(thing)
	print("MOUNT ",key," us=",Time.get_ticks_usec()-start)
	var slowest := 0
	var elapsed := 0
	var actions := 0
	var costs := {}
	var timings: Array[int] = []
	for i in 3200:
		if s.steps.is_empty():
			break
		await process_frame
		var action: Callable = s.steps.pop_front()
		var label := String(action.get_method())
		if label=="finish" and "collision_queue" in thing:
			if not thing.collision_queue.is_empty():
				label = "body "+thing.collision_queue.back()[2]
			elif not thing.mesh_queue.is_empty():
				label = "render "+thing.mesh_queue.back()
			elif not thing.style_queue.is_empty():
				label = "material "+thing.style_queue.back()
		start = Time.get_ticks_usec()
		action.call()
		var cost := Time.get_ticks_usec()-start
		var summary: Array = costs.get(label,[0,0,0])
		summary[0] += 1
		summary[1] += cost
		summary[2] = maxi(summary[2],cost)
		costs[label] = summary
		timings.append(cost)
		actions += 1
		slowest = maxi(cost,slowest)
		elapsed += cost
	print("DETAIL ",JSON.stringify(costs))
	timings.sort()
	print("PUBLISH ",key," mode=",mode," peak_us=",slowest," total_us=",elapsed," steps=",actions,
		" p95_us=",timings[floori(.95*(actions-1))]," p99_us=",timings[floori(.99*(actions-1))])
	var ok: bool = thing.done and s.steps.is_empty()
	marker.queue_free()
	await process_frame
	return ok
