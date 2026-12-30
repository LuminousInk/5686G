extends "walk.gd"

# Travel through the discovered map beacon. Follow a recorded salvage route
# on the player's controller. Leave via the map before restoring a new save.
var switch
var sector := "trinity_wash"
var location := "trinity"
var claims := {}
var use_pack := false
var slot: String


func run() -> void:
	use_pack = "--north" in OS.get_cmdline_user_args()
	if "--wing" in OS.get_cmdline_user_args():
		sector = "tin_wing"
		location = "wingstop"
	elif "--abbott" in OS.get_cmdline_user_args():
		sector = "abbott"
		location = "abbott"
	elif "--rinse" in OS.get_cmdline_user_args():
		sector = "rinse"
		location = "rinse"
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
				if site.get_meta("location_id")==location and not site.is_queued_for_deletion():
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
	# The original route stops input but the body and interpolated eye are
	# still braking. Let ordinary physics settle before aiming at small loot.
	var stable := 0
	var last_eye: Vector3 = actor.camera.global_position
	var last_feet: Vector3 = actor.global_position
	for _tick in 60:
		await physics_frame
		await process_frame
		var eye: Vector3 = actor.camera.global_position
		var feet: Vector3 = actor.global_position
		if actor.is_on_floor() and Vector2(actor.velocity.x,actor.velocity.z).length()<=.02 and eye.distance_to(last_eye)<.001 and feet.distance_to(last_feet)<.001:
			stable += 1
		else:
			stable = 0
		last_eye = eye
		last_feet = feet
		if stable>=4:
			break
	if stable<4:
		printerr("Actor/eye did not settle before salvage ",key," at ",local_point()," speed ",actor.velocity)
		return false
	print("NORTH_SALVAGE_AIM_REST ",key," eye ",last_eye," feet ",last_feet," velocity ",actor.velocity)
	var diff: Vector3 = part.global_position+Vector3.UP*height-actor.camera.global_position
	actor.rotation.y = atan2(-diff.x,-diff.z)
	actor.camera.rotation.x = atan2(diff.y,Vector2(diff.x,diff.z).length())
	for tick in 4:
		await physics_frame
	if game.aim(3.5)!=part or game.focus()!="Salvage "+resource:
		var eye: Vector3 = actor.camera.global_position
		var intended: Vector3 = part.global_position+Vector3.UP*height
		var actual: Dictionary = game.ray(eye,eye-actor.camera.global_basis.z*3.5,[actor.get_rid()])
		var direct: Dictionary = game.ray(eye,intended,[actor.get_rid()])
		print("NORTH_SALVAGE_AIM_HOLD eye=",eye," intended=",intended," actual_hit=",actual.get("position")," direct_hit=",direct.get("position")," direct_body=",direct.get("collider"))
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


func take(key: String, resource: String, height: float) -> bool:
	var count: int = game.bag.count(resource)
	if not await use(key,resource,height) or game.bag.count(resource)!=count+1:
		printerr("Failed to collect ",key)
		return false
	if game.saves.deltas.changes().get(sector,{}).get(sector+"_"+key,{}).get("kind")!="looted":
		printerr("No receipt for ",key)
		return false
	claims[key] = [resource,count+1]
	return true


func collect(paths: Dictionary) -> bool:
	match sector:
		"tin_wing":
			var pump: Array = paths.bowser.points
			if not await follow(pump.slice(1,3),"wheel") or not await take("rim","rubber",.28):
				return false
			if not await follow(pump.slice(3,10),"stand"):
				return false
			return await take("siphon_kit","metal_scrap",.17)
		"trinity_wash":
			var out := [[373,12567],[366,12568],[347,12566],[332,12565],[317,12579],[303,12585],[290,12595]]
			if not await follow(out,"pylon") or not await follow(paths.hold.points.slice(0,7),"hold"):
				return false
			return await take("transponder","circuitry",.04)
		"abbott":
			if not await follow([[600.7,10361.6]]+paths.unclaimed.points.slice(1,8),"consignment"):
				return false
			return await take("returns","wood_scrap",.31)
		"rinse":
			if not await follow(paths.sample.points.slice(1,8),"testing"):
				return false
			return await take("last_sample","water",.13)
	return false


func leave(paths: Dictionary) -> bool:
	match sector:
		"tin_wing":
			return await follow(paths.tools.points.slice(6),"forecourt")
		"trinity_wash":
			var back := [[322,12615],[344,12616],[361,12614],[373,12602],[386,12585],[385,12565],[373,12562]]
			return await follow(paths.hold.points.slice(7)+back,"opposite")
		"abbott":
			return await follow(paths.unclaimed.points.slice(8,16),"west_guard")
		"rinse":
			return await follow(paths.sample.points.slice(8,16),"drain")
	return false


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
	if not await collect(paths) or claims.is_empty():
		return false
	var saved: Vector3 = actor.position
	var before: Dictionary = game.saves.deltas.changes().duplicate(true)
	if not game.saves.save_game():
		printerr("Cannot save at ",sector)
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
	var drift: float = saved.distance_to(actor.position)
	if drift>.2 or game.saves.deltas.changes()!=before:
		printerr("Unstable load ",saved," -> ",actor.position)
		return false
	for key in claims:
		var claim: Array = claims[key]
		if world.sectors.loaded[sector].has_node(NodePath(key)) or game.bag.count(claim[0])!=claim[1]:
			printerr("Failed to restore ",key," ",claim)
			return false
	if not await leave(paths):
		return false
	print("PASS ",sector," map, vehicle arrival, E, save, unload, claims ",claims.keys(),
			" return drift ",drift," m walked ",walked," m health ",game.hp)
	return game.hp>0
