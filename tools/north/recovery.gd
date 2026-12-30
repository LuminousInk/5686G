extends "walk.gd"

# Travel through the discovered map beacon. Walk the entire cargo route
# on the player's controller. Leave via the map before restoring a new save.
var switch
var sector := "trinity_wash"
var pickup := "transponder"
var reward := "circuitry"
var wing := false
var use_pack := false
var slot: String


func run() -> void:
	use_pack = "--north" in OS.get_cmdline_user_args()
	wing = "--wing" in OS.get_cmdline_user_args()
	if wing:
		sector = "tin_wing"
		pickup = "siphon_kit"
		reward = "metal_scrap"
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for frame in 20:
		await physics_frame
	game = scene.get_node("Game")
	world = game.corridor
	actor = game.player
	var input := preload("res://gameplay/player_input.gd")
	for child in actor.get_children():
		if child.get_script()==input:
			switch = child
	if not switch:
		switch = input.new()
		actor.add_child(switch)
	switch.process_mode = Node.PROCESS_MODE_DISABLED
	var trace := OS.get_environment("NORTH_TRACE")
	if not trace.is_empty():
		report = FileAccess.open(trace,FileAccess.WRITE)
		report.store_line("site,tick,x,north,height")
	slot = "user://north-recovery-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	game.saves.slot = slot
	var ok := await recover()
	if report:
		report.close()
	if FileAccess.file_exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	quit(0 if ok else 1)


func discover() -> bool:
	if sector in game.progress.beacons:
		printerr("Beacon already visited on a new game")
		return false
	actor.position = world.sectors.location(sector,[82,.46,50])
	actor.velocity = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	world.refresh(actor.position)
	if not await settle() or not sector in game.progress.beacons:
		printerr("Failed to discover ",sector)
		return false
	return true


func select(key: String) -> bool:
	var atlas = world.atlas
	if not atlas.visible:
		atlas.toggle()
	var event := InputEventMouseButton.new()
	event.position = atlas.marker(key)
	event.pressed = true
	event.button_index = MOUSE_BUTTON_RIGHT
	atlas.handle(event)
	if atlas.visible:
		atlas.toggle()
		printerr("Cannot travel via map ",key," ",world.travel_block_reason(key))
		return false
	return true


func settle() -> bool:
	for frame in 2400:
		await physics_frame
		if frame<22 or not world.sectors.loaded.has(sector) or world.sectors.busy():
			continue
		if use_pack:
			var complete := false
			for site in get_nodes_in_group("north_sites"):
				if site.get_meta("location_id")==("wingstop" if wing else "trinity") and not site.is_queued_for_deletion():
					complete = site.live and site.waiting.is_empty() and not site.failed
			if not complete:
				continue
		if actor.is_on_floor() and not world.sectors.failed:
			return true
	printerr("Sector load or footing failed at ",local_point())
	return false


func follow(list: Array, tag: String) -> bool:
	for p in list:
		if not await travel(tag,target(p)):
			printerr("Obstruction ",tag," at ",local_point()," toward ",p," contacts ",contacts())
			return false
	return true


func use(key: String, resource: String, height: float) -> bool:
	var part: Node3D = world.sectors.loaded[sector].get_node_or_null(NodePath(key))
	if not part or part.get_meta("instance_id")!=sector+"_"+key:
		printerr("Missing native object ",key)
		return false
	if "--models" in OS.get_cmdline_user_args() and part.get_meta("placeholder_pending",true):
		printerr("Model unavailable for ",key)
		return false
	var diff: Vector3 = part.global_position+Vector3.UP*height-actor.camera.global_position
	actor.rotation.y = atan2(-diff.x,-diff.z)
	actor.camera.rotation.x = atan2(diff.y,Vector2(diff.x,diff.z).length())
	for tick in 4:
		await physics_frame
	if game.aim(3.5)!=part or game.focus()!="Salvage "+resource:
		printerr("Salvage aim ",key," from ",local_point()," found ",game.aim(3.5)," ",game.focus())
		return false
	switch.process_mode = Node.PROCESS_MODE_INHERIT
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		root.push_input(event)
		await process_frame
	switch.process_mode = Node.PROCESS_MODE_DISABLED
	actor.rotation = Vector3.ZERO
	actor.camera.rotation.x = 0.
	for tick in 3:
		await physics_frame
	return not is_instance_valid(part)


func recover() -> bool:
	if not await discover() or not select(sector) or not await settle():
		return false
	for frame in 40:
		await physics_frame
	var parking: Vector3 = world.sectors.location(sector,world.sectors.catalog[sector].vehicle_spawn)
	var offset: float = parking.distance_to(game.car.position)
	if offset>1.5 or game.car.hp!=game.car.max_hull() or game.hp!=100:
		printerr("Unstable parking ",parking," -> ",game.car.position," hull ",game.car.hp)
		return false
	print("Map arrival ",local_point()," truck settled ",offset," m")
	var base: String = get_script().resource_path.get_base_dir()
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("walks.json")))
	var hold: Array = paths.hold.points
	var rubber: int = game.bag.count("rubber")
	if wing:
		var pump: Array = paths.bowser.points
		if not await follow(pump.slice(1,3),"wheel") or not await use("rim","rubber",.28):
			printerr("Cannot recover the spare")
			return false
		if not await follow(pump.slice(3,10),"stand"):
			return false
	else:
		if not await follow([[373,12567],[366,12568],[347,12566],[332,12565],[317,12579],[303,12585],[290,12595]],"pylon"):
			return false
		if not await follow(hold.slice(0,7),"hold"):
			return false
	var count: int = game.bag.count(reward)
	if not await use(pickup,reward,.17 if wing else .04) or game.bag.count(reward)!=count+1:
		printerr("Failed to collect ",reward)
		return false
	var saved: Vector3 = actor.position
	var before: Dictionary = game.saves.deltas.changes().duplicate(true)
	if before.get(sector,{}).get(sector+"_"+pickup,{}).get("kind")!="looted" or not game.saves.save_game():
		printerr("No native save of ",pickup)
		return false
	if not select("boneyard"):
		return false
	for frame in 30:
		await physics_frame
	if world.sectors.loaded.has(sector):
		printerr("Sector did not unload")
		return false
	if not game.saves.load_game() or not await settle():
		printerr("Failed to restore ",sector)
		return false
	if world.sectors.loaded[sector].has_node(NodePath(pickup)) or game.saves.deltas.changes()!=before:
		printerr("Salvage or changes reset")
		return false
	var drift: float = saved.distance_to(actor.position)
	if drift>.2 or game.bag.count(reward)!=count+1:
		printerr("Unstable load ",saved," -> ",actor.position)
		return false
	if wing:
		if world.sectors.loaded[sector].has_node("rim") or game.bag.count("rubber")!=rubber+1:
			printerr("Spare tire did not persist")
			return false
		if not await follow(paths.tools.points.slice(6),"forecourt"):
			return false
		print("PASS second item +1 rubber")
	else:
		if not await follow(hold.slice(7),"opposite"):
			return false
		if not await follow([[322,12615],[344,12616],[361,12614],[373,12602],[386,12585],[385,12565],[373,12562]],"return"):
			return false
	print("PASS ",sector," map, vehicle arrival, E, +1 ",reward,", save, unload, return drift ",drift,
			" m walked ",walked," m health ",game.hp)
	return game.hp>0
