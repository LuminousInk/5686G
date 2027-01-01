extends RefCounted

# Stage only the camera and the static world. Gameplay, destination discovery,
# inventory, truck and guide state stay at the old anchor until arrival.
const STALL_MS := 15000
const PUMP_US := preload("res://world/publish_budget.gd").TRAVEL_US
const Dispatch = preload("res://world/south/antone/dispatch.gd")
var published := {}
var last_changed := 0
var previous := []
var stall_ms := STALL_MS
var refresh_deadline := 0


func busy(world, recovering := false) -> bool:
	var sectors = world.sectors
	var cities = world.cities
	if not recovering:
		return cities.busy() or sectors.busy()
	# A stalled worker from the failed destination cannot keep the player
	# captive. Its owning streamer reaps it when it eventually returns.
	if sectors.pending or sectors.building or sectors.southern.pending() or cities.kit.body or cities.jobs:
		return true
	for id in sectors.jobs:
		if sectors.wanted.has(id):
			return true
	return false


func parcels(cities) -> Vector2i:
	# Count actual published sites, never read arrays still owned by a worker.
	var result := Vector2i.ZERO
	for id in cities.active:
		var hub: Node3D = cities.active[id]
		var cursor: Vector2i = published.get(id,Vector2i.ZERO)
		while cursor.x<hub.get_child_count():
			cursor.y+=hub.get_child(cursor.x).get_meta("parcels").size()
			cursor.x+=1
		published[id] = cursor
		result += Vector2i(cursor.y,cities.totals[id])
	return result


func update(world, menu) -> bool:
	var sectors = world.sectors
	var cities = world.cities
	var entries := 0
	for queue in sectors.building.values():
		entries += queue.size()
	var sites := parcels(cities)
	var counts := [sectors.jobs.size(),sectors.building.size(),entries,sectors.pending!=null,
		sectors.room!=null,cities.jobs.size(),sites,cities.kit.cursor,cities.cancelled.size(),sectors.southern.progress]
	if previous!=counts:
		previous = counts
		last_changed = Time.get_ticks_msec()
		var ready := 0
		for id in sectors.wanted:
			if id=="river_walk" and sectors.southern.pending():
				continue
			if sectors.loaded.has(id) and not sectors.building.has(id):
				ready += 1
		menu.sector_count = Vector2i(ready,sectors.wanted.size())
		menu.block_count = sites
		menu.planning = not cities.jobs.is_empty() and sites.y==0
		menu.entries = entries+int(sectors.pending!=null)
		menu.queue_redraw()
	return Time.get_ticks_msec()-last_changed >= (STALL_MS if menu.returning else stall_ms)


func has_work(world) -> bool:
	if world.sectors.pending or world.sectors.building or world.sectors.southern.available():
		return true
	# After advance(), a detached body means the deadline passed or a model
	# is still loading. No queued city packet can pass it in this pump.
	if world.cities.kit.body:
		return false
	for source in world.cities.jobs.values():
		if source.page or source.task<0 or WorkerThreadPool.is_task_completed(source.task):
			return true
	return false


func drain(world, menu) -> String:
	var tree: SceneTree = world.get_tree()
	var nav: RID = world.get_world_3d().navigation_map
	previous = []
	published.clear()
	var stable := 0
	var iteration := -1
	menu.stage = "Publishing sectors and city blocks"
	while not menu.cancelled:
		if update(world,menu):
			return "Travel stalled"
		if busy(world,menu.returning):
			stable = 0
			world.budget.start_pump()
			while busy(world,menu.returning) and world.budget.begin()>world.cities.RESERVE_US:
				world.sectors._process(.016)
				world.cities._process(.016)
				# Yield to workers instead of spinning on a pair of empty queues.
				if not has_work(world):
					break
			world.budget.end_pump()
			await tree.process_frame
			continue
		# A frame counter alone is insufficient. Require two quiet physics
		# ticks with the same published navigation map and no newly queued work.
		menu.stage = "Checking collision and navigation"
		menu.queue_redraw()
		await tree.physics_frame
		var revision := NavigationServer3D.map_get_iteration_id(nav)
		stable = stable+1 if revision>0 and revision==iteration else 0
		iteration = revision
		if stable>=2 and not busy(world,menu.returning) and not menu.cancelled:
			return ""
	return "Travel cancelled"


func checkpoint(tree: SceneTree, menu) -> bool:
	if not menu.cancelled and Time.get_ticks_usec()>=refresh_deadline:
		await tree.process_frame
		refresh_deadline = Time.get_ticks_usec()+PUMP_US
	return menu.cancelled


func stage(world, menu, at: Vector3) -> void:
	refresh_deadline = Time.get_ticks_usec()+PUMP_US
	await world.refresh(at,checkpoint.bind(world.get_tree(),menu))


func arrival_ready(world, destination := "") -> bool:
	var sectors = world.sectors
	if sectors.failed or (not destination.is_empty() and not sectors.loaded.has(destination)):
		return false
	# A failed publisher withdraws its request. A quiet queue and the base
	# sector alone cannot confirm the selected district, even on rollback.
	if destination!="river_walk" and not sectors.wanted.has("river_walk"):
		return true
	if not Dispatch.uses_v2(world.relief.antone_generation):
		return true
	var publisher = sectors.southern
	if not publisher.wanted or not publisher.finished or publisher.get_script().resource_path!=Dispatch.VERSIONED+"publisher.gd":
		return false
	var river: Node3D = sectors.loaded.get("river_walk")
	if not river or river.is_queued_for_deletion():
		return false
	var district := river.get_node_or_null("SanAntonio")
	return district!=null and district.is_inside_tree() and not district.is_queued_for_deletion() \
		and not district.has_meta("stream_builder")


func run(host, index: int) -> String:
	var menu = host.menu
	var game = host.game
	var world = game.corridor
	var player = game.player
	var anchor: Vector3 = player.position
	var id: String = host.IDS[index]
	var landing := Vector3(-3,.08,11)
	var focus := landing
	if index!=0:
		if not world.sectors.catalog.has(id):
			return "Route unavailable"
		landing = world.sectors.location(id,host.LANDINGS[index])+Vector3.UP*.5
		focus = world.sectors.location(id,world.sectors.catalog[id].vehicle_spawn)
	world.budget.travel = true
	# Keep player controls and scene scripts paused. Let the servers sync
	# newly attached colliders and nav regions, with the old truck parked.
	var parked: bool = game.car.freeze
	game.car.freeze = true
	# The stream's failure flag is sticky. Detect new errors independently
	# on each leg and restore the accumulated diagnostic before resuming.
	var prior_failure: bool = world.sectors.failed
	world.sectors.failed = false
	player.position = landing
	await stage(world,menu,focus)
	menu.stage = "Publishing sectors and city blocks"
	PhysicsServer3D.set_active(true)
	NavigationServer3D.set_active(true)
	var reason: String = await drain(world,menu)
	if reason.is_empty() and not arrival_ready(world,id):
		reason = "Route unavailable"
	if reason:
		prior_failure = prior_failure or world.sectors.failed
		world.sectors.failed = false
		menu.cancelled = false
		menu.returning = true
		menu.selected = host.current
		menu.stage = "Restoring last safe location"
		menu.queue_redraw()
		await world.get_tree().process_frame
		player.position = anchor
		await stage(world,menu,anchor)
		var recovery: String = await drain(world,menu)
		if recovery or not arrival_ready(world):
			# Never resume over missing ground. Leave a selectable travel desk.
			menu.running = false
			reason = "Could not restore route. Select a destination."
	world.sectors.failed = prior_failure or world.sectors.failed
	PhysicsServer3D.set_active(false)
	game.car.freeze = parked
	world.budget.travel = false
	return reason
