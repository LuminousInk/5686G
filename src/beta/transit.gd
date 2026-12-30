extends RefCounted

# Stage only the camera and the static world. Gameplay, destination discovery,
# inventory, truck and guide state stay at the old anchor until arrival.
const STALL_MS := 15000
const PUMP_US := 8500
var published := {}
var last_changed := 0
var previous := []
var idle_samples := 0
var stall_ms := STALL_MS


func busy(world, recovering := false) -> bool:
	var sectors = world.sectors
	var cities = world.cities
	if not recovering:
		return cities.busy() or sectors.busy()
	# A stalled worker from the failed destination cannot keep the player
	# captive. Its owning streamer reaps it when it eventually returns.
	if sectors.pending or sectors.building or cities.kit.body or cities.jobs:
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


# A single frame blocked by first-use shader compilation can last longer
# than the watchdog. Require separate idle polls so the streamer and the
# navigation server get a chance to publish after that frame returns.
func timed_out(counts: Array, now: int, limit: int) -> bool:
	if previous!=counts:
		previous = counts
		last_changed = now
		idle_samples = 0
	else:
		idle_samples += 1
	return limit<=0 or (idle_samples>=4 and now-last_changed>=limit)


func update(world, menu, iteration: int, stable: int) -> bool:
	var sectors = world.sectors
	var cities = world.cities
	var entries := 0
	for queue in sectors.building.values():
		entries += queue.size()
	var sites := parcels(cities)
	var counts := [sectors.jobs.size(),sectors.building.size(),entries,sectors.pending!=null,
		sectors.room!=null,cities.jobs.size(),sites,cities.kit.cursor,cities.cancelled.size(),iteration,stable]
	if previous!=counts:
		var ready := 0
		for id in sectors.wanted:
			if sectors.loaded.has(id) and not sectors.building.has(id):
				ready += 1
		menu.sector_count = Vector2i(ready,sectors.wanted.size())
		menu.block_count = sites
		menu.planning = not cities.jobs.is_empty() and sites.y==0
		menu.entries = entries+int(sectors.pending!=null)
		menu.queue_redraw()
	return timed_out(counts,Time.get_ticks_msec(),STALL_MS if menu.returning else stall_ms)


func has_work(world) -> bool:
	if world.sectors.pending or world.sectors.building or world.cities.kit.body:
		return true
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
		if update(world,menu,iteration,stable):
			return "Travel stalled"
		if busy(world,menu.returning):
			stable = 0
			var cutoff := Time.get_ticks_usec()+PUMP_US
			while busy(world,menu.returning) and Time.get_ticks_usec()<cutoff:
				world.sectors._process(.016)
				world.cities._process(.016)
				# Yield to workers instead of spinning on a pair of empty queues.
				if not has_work(world):
					break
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
	player.position = landing
	world.refresh(focus)
	menu.stage = "Publishing sectors and city blocks"
	PhysicsServer3D.set_active(true)
	NavigationServer3D.set_active(true)
	var reason: String = await drain(world,menu)
	if index and not world.sectors.loaded.has(id) and reason.is_empty():
		reason = "Route unavailable"
	if reason:
		menu.cancelled = false
		menu.returning = true
		menu.selected = host.current
		menu.stage = "Restoring last safe location"
		menu.queue_redraw()
		await world.get_tree().process_frame
		player.position = anchor
		world.refresh(anchor)
		var recovery: String = await drain(world,menu)
		if recovery:
			# Never resume over missing ground. Leave a selectable travel desk.
			menu.running = false
			reason = "Could not restore route. Select a destination."
	PhysicsServer3D.set_active(false)
	game.car.freeze = parked
	world.budget.travel = false
	return reason
