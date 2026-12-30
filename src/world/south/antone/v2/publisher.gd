extends RefCounted

# A private district is extra work behind the ordinary sector queue. It
# cannot delay a quest, mailbox, road spawn or the next sector's anchors.
# Travel still waits for every visible and physical instance to agree.
const Depot = preload("res://world/south/antone/v2/depot.gd")
const Downtown = preload("res://world/south/antone/v2/downtown.gd")
const Neighbours = preload("res://world/south/antone/v2/neighbours.gd")
const ZONE := "river_walk"
var wanted := false
var finished := false
var progress := 0
var actions: Array[Callable] = []
var cursor := 0
var task := -1
var result := {}
var builder: Downtown
var retained: Marker3D
var imports := preload("res://world/south/antone/v2/imports.gd").new()


static func decode(out: Dictionary,profile) -> void:
	var depot := Depot.new()
	if depot.open():
		var plan := Downtown.new()
		plan.layout(profile,depot)
		out.plan = plan


func request(needed: bool,profile = null) -> void:
	if needed==wanted:
		return
	wanted = needed
	if not needed:
		forget()
		release()
	elif not retained and task<0:
		task = WorkerThreadPool.add_task(decode.bind(result,profile),false,"San Antonio geometry")


func forget() -> void:
	imports.clear()
	actions.clear()
	cursor = 0
	builder = null
	finished = false
	if task<0:
		result.clear()


func pending() -> bool:
	return wanted and not finished


func busy() -> bool:
	return task>=0 or pending() or imports.busy()


func available() -> bool:
	return builder!=null and pending()


func join() -> void:
	if task>=0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


func close() -> void:
	join()
	imports.close()
	forget()
	release()


# Save restore clears and immediately requests the world at the saved
# position. Reuse only complete static scenery for this same-frame return.
# Remove the old cast, including quotes, routes and animation state. A new
# visit outside the district never retains this geometry.
func reset(root: Node3D) -> void:
	release()
	if finished and root:
		retained = root.get_node_or_null("SanAntonio")
		if retained:
			root.remove_child(retained)
			for child in retained.get_children():
				if child.has_meta("san_antonio_resident"):
					child.free()
			release_if_unused.call_deferred()
	wanted = false
	forget()


func release_if_unused() -> void:
	if not wanted:
		release()


func release() -> void:
	if retained:
		retained.free()
		retained = null


func start(root: Node3D,profile) -> bool:
	if retained:
		builder = Downtown.new()
		root.add_child(retained)
		builder.area = retained
		builder.relief = profile
		retained = null
		Neighbours.schedule(builder,actions)
	elif result.has("plan"):
		builder = result.plan
		builder.schedule(root,actions)
		result.clear()
	else:
		return false
	return true


func publish(stream) -> String:
	if task>=0:
		if not WorkerThreadPool.is_task_completed(task):
			return "poll"
		join()
		if not wanted:
			result.clear()
			return "district release"
		if result.has("plan"):
			imports.collect(result.plan.batches)
	if imports.busy():
		var status := imports.poll(wanted)
		if status=="district error":
			stream.failed = true
			request(false)
			push_error("Unable to prefetch San Antonio companion")
		elif status!="poll":
			progress += 1
		return status
	if not pending():
		return "poll"
	var root: Node3D = stream.loaded.get(ZONE)
	if not root and stream.jobs.has(ZONE):
		return "poll"
	if not root or (not builder and not start(root,stream.profile)):
		stream.failed = true
		request(false)
		push_error("Unable to publish the San Antonio district")
		return "district error"
	progress += 1
	if builder.strips:
		builder.finish_page()
	elif cursor<actions.size():
		var step := actions[cursor]
		cursor += 1
		step.call()
		if builder.failed:
			stream.failed = true
			request(false)
			return "district error"
	if cursor>=actions.size() and not builder.strips:
		finished = true
		imports.clear()
		builder = null
		actions.clear()
		cursor = 0
	return "district"
