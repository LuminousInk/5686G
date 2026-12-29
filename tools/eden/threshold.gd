extends "walk.gd"

# Walk the lip, open with the normal input handler, save inside, unload,
# restore, and come out through the same door. Use a unique scratch slot.
var switch
var slot: String


func run() -> void:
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
	actor.position = world.sectors.location("eden",[10,.44,-28])
	actor.velocity = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	world.refresh(actor.position)
	slot = "user://eden-probe-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	game.saves.slot = slot
	var ok := await test_entry()
	if FileAccess.file_exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	quit(0 if ok else 1)


func settle_sector() -> bool:
	for frame in 2400:
		await physics_frame
		if frame<20 or not world.sectors.loaded.has("eden") or world.sectors.busy():
			continue
		if "--works" in OS.get_cmdline_user_args():
			var dam = get_first_node_in_group("eden_works")
			if not dam or not dam.finished:
				continue
		if "--mounted" in OS.get_cmdline_user_args():
			grove = get_first_node_in_group("eden_canopy")
			if not grove or not grove.ready_to_visit:
				continue
		if actor.is_on_floor() and not world.sectors.failed:
			return true
	printerr("Eden timeout ",actor.position)
	return false


func press_use() -> void:
	switch.process_mode = Node.PROCESS_MODE_INHERIT
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_E
		event.physical_keycode = KEY_E
		event.pressed = pressed
		root.push_input(event)
		await process_frame
	switch.process_mode = Node.PROCESS_MODE_DISABLED


func test_entry() -> bool:
	if not await settle_sector():
		return false
	var base: String = get_script().resource_path.get_base_dir()
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base.path_join("paths.json")))
	if not await follow_path("relay",paths.relay):
		return false
	var gate = world.sectors.loaded.eden.get_node("vault25_door_12")
	var look: Vector3 = gate.global_position+Vector3.UP*1.56-actor.camera.global_position
	actor.rotation.y = atan2(-look.x,-look.z)
	actor.camera.rotation.x = atan2(look.y,Vector2(look.x,look.z).length())
	for frame in 5:
		await physics_frame
	if game.aim(3.5)!=gate or game.focus()!="Open vault":
		printerr("Cannot focus gate at ",actor.position," got ",game.focus())
		return false
	await press_use()
	for frame in 4:
		await physics_frame
	if world.sectors.loaded.eden.has_node("vault25_door_12"):
		printerr("E key left the gate shut")
		return false
	actor.rotation = Vector3.ZERO
	actor.camera.rotation.x = 0.
	if not await follow_path("interior",[[15,-54],[14,-60],[13,-64]]):
		return false
	if not floor_survey():
		return false
	var scrap: int = game.bag.count("metal_scrap")
	var boards: int = game.bag.count("circuitry")
	if not await collect("governor_toolbox","metal_scrap",.2):
		return false
	if not await follow_path("headwall",[[14.8,-65.9],[15,-70.8],[15,-72.6],[15,-64.8],[17.1,-61.34]]):
		return false
	if not await collect("governor_board","circuitry",.035):
		return false
	if not await follow_path("cabinet",[[14.7,-60.1],[11.,-61.2],[10.7,-63.4],[13,-64]]):
		return false
	var saved: Vector3 = actor.position
	var original: Dictionary = game.saves.deltas.changes().duplicate(true)
	if original.get("eden",{}).get("eden_vault25_door_12",{}).get("kind")!="opened":
		printerr("No persistent vault delta ",original)
		return false
	if not game.saves.save_game():
		printerr("Could not write temporary save")
		return false
	actor.position = Vector3.ZERO
	world.refresh(actor.position)
	for frame in 12:
		await physics_frame
	if world.sectors.loaded.has("eden") or get_first_node_in_group("eden_works"):
		printerr("Eden did not unload")
		return false
	if not game.saves.load_game() or not await settle_sector():
		printerr("Cannot restore Eden save")
		return false
	if world.sectors.loaded.eden.has_node("vault25_door_12") or game.saves.deltas.changes()!=original:
		printerr("Load did not preserve the opened gate")
		return false
	for key in ["governor_toolbox","governor_board"]:
		if world.sectors.loaded.eden.has_node(NodePath(key)):
			printerr("Salvage respawned after reload ",key)
			return false
	if game.bag.count("metal_scrap")!=scrap+1 or game.bag.count("circuitry")!=boards+1:
		printerr("Unexpected stock after restore")
		return false
	if not floor_survey():
		return false
	var drift: float = saved.distance_to(actor.position)
	if drift>.26 or game.hp!=100:
		printerr("Unstable interior restore ",saved," -> ",actor.position)
		return false
	if not await follow_path("exit",[[15,-61],[15,-55],[15,-51],[15,-47],[15,-43],[10,-28]]):
		return false
	print("PASS Vault 25 E key, both salvage pickups, save, unload, reload and return; drift ",drift,
			" m, walked ",walked," m, health ",game.hp)
	return game.hp==100


# Test the whole room. Reaching one spot and saving there would also
# succeed on a mound of terrain poking up through the interior slab.
func floor_survey() -> bool:
	var anchor: Node3D = world.sectors.loaded.eden.get_node("Room_eden_vault25_door_12")
	var floor_centre: Marker3D = anchor.get_node("PermanentShell/FloorCenter")
	var h := floor_centre.global_position.y
	var failures := 0
	var peak := 0.
	for x in range(-8,9):
		for z in range(-10,11):
			var p := floor_centre.global_position+Vector3(x,5.6,z)
			var hit: Dictionary = game.ray(p,p-Vector3.UP*6.1,[actor.get_rid()])
			var ground: float = world.relief.grade(p.x-world.position.x,p.z-world.position.z)
			peak = maxf(peak,ground-h)
			if hit.is_empty() or ground>h-.1 or hit.position.y<h-.03:
				failures+=1
	print("Vault interior Jolt and terrain samples 357, blocked ",failures,
			" worst terrain overrun ",peak," actor ",actor.position.y," floor ",h)
	return failures==0 and absf(actor.position.y-h)<.08


func collect(key: String, resource: String, height: float) -> bool:
	var part := world.sectors.loaded.eden.get_node_or_null(NodePath(key)) as StaticBody3D
	if not part or absf(part.global_position.y-8.82416)>.01:
		printerr("Misplaced ",key)
		return false
	if "--models" in OS.get_cmdline_user_args() and part.get_meta("placeholder_pending",true):
		printerr("Salvage was not resolved ",key)
		return false
	var diff: Vector3 = part.global_position+Vector3.UP*height-actor.camera.global_position
	actor.rotation.y = atan2(-diff.x,-diff.z)
	actor.camera.rotation.x = atan2(diff.y,Vector2(diff.x,diff.z).length())
	for tick in 4:
		await physics_frame
	if game.aim(3.5)!=part or game.focus()!="Salvage "+resource:
		printerr("Salvage focus ",key," expected ",resource," got ",game.focus())
		return false
	var count: int = game.bag.count(resource)
	await press_use()
	for tick in 3:
		await physics_frame
	actor.rotation = Vector3.ZERO
	actor.camera.rotation.x = 0.
	if is_instance_valid(part) or game.bag.count(resource)!=count+1:
		printerr("Failed E pickup ",key)
		return false
	return true
