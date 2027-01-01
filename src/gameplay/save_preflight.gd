extends RefCounted

# Validate and migrate the entire candidate using disposable state before the
# persistence owner replaces live gameplay. No scene/tree or disk writes.
static func prepare(game, text: String, legacy: bool, temple: bool) -> Dictionary:
	var doc := SaveManager.decode(text)
	if doc.is_empty() or not game.armory.valid(doc.runtime,doc.player.equipped_weapon_id):
		return {}
	var state: Dictionary = doc.runtime
	var progress := ProgressionState.new()
	progress.setup(game.progress.catalog.values())
	if not PlotRows.valid(game.plots,state.plots):
		return {}
	progress.extra = game.plots.sums(state.plots)
	var convoy := ConvoyState.new()
	if state.has("convoy"):
		# The camp ration chest and the yard SupplyLocker are one container.
		# Older signed saves may have only one receipt. Honor either without
		# awarding supplies or touching the source file on Continue.
		if "locker" in state.looted and "locker" not in state.convoy.found:
			state.convoy.found.append("locker")
			if state.convoy.tracked=="locker":
				state.convoy.tracked = ""
		elif "locker" in state.convoy.found and "locker" not in state.looted:
			state.looted.append("locker")
		convoy.restore(state.convoy,int(doc.day))
		progress.convoy = ConvoyState.bonuses(convoy.profile)
	if not progress.restore(state.progress) or doc.player.hp>progress.max_hp():
		return {}
	for id in progress.beacons:
		if not game.corridor.sectors.catalog.has(id):
			return {}
	if not preload("res://world/sector_delta_validation.gd").valid_world_changes(game,state.sector_deltas,progress.salvaged):
		return {}
	if not game.car.bay.valid(state.vehicle,progress):
		return {}
	var bag = SaveManager.inventory(doc.player.inventory,game.bag.catalog,progress.bonus("capacity"))
	var merchant = SaveManager.inventory(state.merchant,game.bag.catalog)
	if not bag or not merchant:
		return {}
	# Replay transitions into disposable state. Never pay the saved player twice.
	var quest := QuestEngine.new()
	quest.setup(game.story.specs["act1_pilot_light"])
	var scratch := InventoryState.new()
	scratch.catalog = bag.catalog
	for step in state.history:
		if not step is String or not quest.advance(step,scratch):
			return {}
	if quest.flags!=state.flags or not game.story.valid(state.story):
		return {}
	if convoy.active():
		if not state.story or "first_watch" not in state.story.marks:
			return {}
		var p: Dictionary = convoy.profile
		if "origin_"+ConvoyState.ORIGINS[p.origin].id not in state.story.marks or "was_"+ConvoyState.JOBS[p.job].was not in state.story.marks:
			return {}
		if "class_white_assaultron" in state.story.marks or "class_armored_vault_dweller" in state.story.marks:
			return {}
		if convoy.first_night() and (p.job>=game.armory.weapons.size() or doc.player.equipped_weapon_id!=game.armory.weapons[p.job].id):
			return {}
	elif state.story and "first_watch" in state.story.marks:
		return {}
	if state.story!=null:
		var pilot_order: Array = state.story.order.filter(func(id): return game.story.owners.get(id)=="act1_pilot_light")
		if pilot_order!=state.history:
			return {}
	var yard = game.yard
	var defense = yard.defense
	if doc.wave_completed>defense.waves.size():
		return {}
	for row in doc.buildings:
		if not yard.specs.has(row.building_id) or BuildKits.has(row.building_id) or row.hp>yard.specs[row.building_id].max_hp:
			return {}
	for id in state.stock:
		if not yard.specs.has(id) or BuildKits.has(id) or state.stock[id].max()>yard.specs[id].max_hp:
			return {}
	if not yard.grid.valid(state.wires,doc.buildings):
		return {}
	var spots: Array = yard.uses.fit(doc.buildings)
	if spots.size()!=doc.buildings.size():
		return {}
	var fitted := []
	for i in doc.buildings.size():
		var row: Dictionary = doc.buildings[i]
		var original := Vector3(row.x,row.y,row.z)
		if row.building_id=="boxcar_gate" and spots[i]!=original:
			return {}
		if spots[i]!=Vector3.INF:
			var placed: Dictionary = row.duplicate(true)
			placed.x = spots[i].x
			placed.y = spots[i].y
			placed.z = spots[i].z
			fitted.append(placed)
	# Old depot saves already used yard-local coordinates. Preserve distant locations.
	var origin: Vector3 = game.corridor.position
	for pose_data in [state.pose,state.vehicle.pose if state.vehicle else null]:
		if pose_data==null or (legacy and maxf(absf(pose_data[0]),absf(pose_data[2]))<116):
			continue
		var x: float = pose_data[0]
		var z: float = pose_data[2]
		if temple:
			var radius := maxf(absf(x+origin.x),absf(z+origin.z))
			var old_y: float = game.corridor.relief.sample(x,z)*smoothstep(116,192,radius)
			for bridge in game.corridor.relief.crossings:
				var d := maxf(absf(x-bridge.x),absf(z-bridge.z))
				old_y = lerpf(game.corridor.relief.sample(bridge.x,bridge.z),old_y,smoothstep(75,160,d))
			pose_data[1] -= old_y
		if temple or legacy:
			pose_data[1] = maxf(0,pose_data[1])+game.corridor.relief.deck(x,z)
		else:
			pose_data[1] += game.corridor.relief.grade(x,z)
		pose_data[0] += origin.x
		pose_data[2] += origin.z
	if not yard.saved_car_clear(state.vehicle,doc.buildings) or not yard.saved_car_clear(state.vehicle,fitted):
		return {}
	return {"doc":doc,"state":state,"convoy":convoy,"progress":progress,"bag":bag,"merchant":merchant,"spots":spots}

