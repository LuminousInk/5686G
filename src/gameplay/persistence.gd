extends RefCounted

var game
var deltas := SaveManager.new()
const OLD_SLOT := "user://roundhouse.v1.json"
const TEMPLE_SLOT := "user://temple.v1.json"
const RELIEF_SLOT := "user://relief.v1.json"
var slot := RELIEF_SLOT


func _init(session) -> void:
	game = session


func snapshot() -> Dictionary:
	var p: FPSController = game.player
	var rows := []
	var yard = game.yard
	for point in yard.placed:
		var body: StaticBody3D = yard.placed[point]
		var origin_cell: Vector3 = point-yard.grid_offset(body.get_meta("piece"))
		var x := int(origin_cell.x)+32
		var y := int(origin_cell.z)+32
		rows.append({"instance_id":"piece_%d_%d" % [x,y],"building_id":body.get_meta("piece"),
			"grid_x":x,"grid_y":y,"rotation_quarters":0,"hp":body.get_meta("hp")})
		if body.get_meta("piece")=="boxcar_gate":
			rows.back().opened = body.get_meta("opened")
	var quest = game.ticket.quest
	var dummy_hp := 0
	if is_instance_valid(game.dummy) and game.targets.has(game.dummy):
		dummy_hp = int(game.dummy.get_meta("hp"))
	# Atlas X/Z and height above ground keep the existing v1 bounds valid on ridges.
	var origin: Vector3 = game.corridor.position
	var vehicle: Dictionary = game.car.bay.snapshot()
	deltas.index_globals(rows,game.looted.keys(),nearest(game.car.position),vehicle.pose)
	vehicle.pose[0] -= origin.x
	vehicle.pose[2] -= origin.z
	vehicle.pose[1] -= game.corridor.relief.grade(vehicle.pose[0],vehicle.pose[2])
	var at: Vector3 = p.position-origin
	at.y -= game.corridor.relief.grade(at.x,at.z)
	return {"schema_version":SaveManager.VERSION,"zone_id":"roundhouse","day":1,
		"wave_completed":yard.defense.completed,"buildings":rows,
		"player":{"hp":game.hp,"equipped_weapon_id":game.weapon.id,"inventory":SaveManager.rows(game.bag)},
		"runtime":{"sector_deltas":deltas.changes(),"pose":[at.x,at.y,at.z,p.rotation.y,p.camera.rotation.x],
			"ap":game.ap,"vehicle":vehicle,"wires":yard.grid.snapshot(),"armory":game.armory.snapshot(),"progress":game.progress.snapshot(),"rounds":game.rounds,"dummy_hp":dummy_hp,"looted":game.looted.keys(),"junk":game.pad.junk.duplicate(),
			"history":quest.history.duplicate(),"flags":quest.flags.duplicate(),"merchant":SaveManager.rows(game.ticket.merchant)}}


func save_game() -> bool:
	if game.car.driving or game.yard.defense.active or game.hp==0:
		return false
	var text := JSON.stringify(snapshot(),"",true,true)
	var doc := SaveManager.decode(text)
	if doc.is_empty() or not game.car.bay.valid(doc.runtime.vehicle,game.progress) or not game.yard.saved_car_clear(doc.runtime.vehicle,doc.buildings,true):
		return false
	if not preload("res://world/sector_delta_validation.gd").valid_world_changes(game,doc.runtime.sector_deltas,doc.runtime.progress.salvaged):
		return false
	var temp := slot+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		return false
	file.store_string(text)
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(slot))==OK


func load_game() -> bool:
	if slot==RELIEF_SLOT and not FileAccess.file_exists(slot):
		if FileAccess.file_exists(TEMPLE_SLOT):
			return restore(FileAccess.get_file_as_string(TEMPLE_SLOT),false,true)
		if FileAccess.file_exists(OLD_SLOT):
			return restore(FileAccess.get_file_as_string(OLD_SLOT),true)
	if not FileAccess.file_exists(slot):
		return false
	return restore(FileAccess.get_file_as_string(slot))


func restore(text: String, legacy := false, temple := false) -> bool:
	var doc := SaveManager.decode(text)
	if doc.is_empty() or not game.armory.valid(doc.runtime,doc.player.equipped_weapon_id):
		return false
	var state: Dictionary = doc.runtime
	var progress := ProgressionState.new()
	progress.setup(game.progress.catalog.values())
	if not progress.restore(state.progress) or doc.player.hp>progress.max_hp():
		return false
	for id in progress.beacons:
		if not game.corridor.sectors.catalog.has(id):
			return false
	if not preload("res://world/sector_delta_validation.gd").valid_world_changes(game,state.sector_deltas,progress.salvaged):
		return false
	if not game.car.bay.valid(state.vehicle,progress):
		return false
	var bag = SaveManager.inventory(doc.player.inventory,game.bag.catalog,progress.bonus("capacity"))
	var merchant = SaveManager.inventory(state.merchant,game.bag.catalog)
	if not bag or not merchant:
		return false
	# Replay transitions into disposable state. Never pay the saved player twice.
	var quest := QuestEngine.new()
	quest.setup(game.ticket.spec)
	var scratch := InventoryState.new()
	scratch.catalog = bag.catalog
	for step in state.history:
		if not step is String or not quest.advance(step,scratch):
			return false
	if quest.flags!=state.flags:
		return false
	var yard = game.yard
	var defense = yard.defense
	if doc.wave_completed>defense.waves.size():
		return false
	var sites := {}
	for row in doc.buildings:
		if not yard.specs.has(row.building_id) or row.hp>yard.specs[row.building_id].max_hp:
			return false
		var point: Vector3 = Vector3(row.grid_x-32,0,row.grid_y-32)+yard.grid_offset(row.building_id)
		for other in sites:
			if yard.overlaps(point,row.building_id,other,sites[other].building_id):
				return false
		if yard.site(row.building_id,point,true)!="":
			return false
		sites[point] = row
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
	if not yard.saved_car_clear(state.vehicle,doc.buildings) or not yard.grid.valid(state.wires,sites):
		return false
	# Everything is validated before replacing live state.
	game.ticket.close()
	game.pad.tab = -1
	game.ticket.quest = quest
	game.ticket.pilot.visible = quest.flags.has("pilot_light_resolved")
	game.ticket.merchant = merchant
	game.bag = bag
	game.progress = progress
	deltas.sectors = state.sector_deltas.duplicate(true)
	deltas.parked_sector = ""
	game.corridor.sectors.clear()
	game.corridor.encounters.reset()
	game.car.bay.restore(state.vehicle)
	deltas.index_globals(doc.buildings,state.looted,nearest(game.car.position),game.car.bay.snapshot().pose)
	game.bag.capacity = progress.bonus("capacity")
	game.looted.clear()
	for id in state.looted:
		game.looted[id] = true
	game.pad.restore(state.junk)
	game.hp = int(doc.player.hp)
	game.ap = int(state.ap)
	game.armory.restore(state.armory,doc.player.equipped_weapon_id)
	game.delay = 0
	game.hit = 0
	var pose: Array = state.pose
	var p: FPSController = game.player
	p.position = Vector3(pose[0],pose[1],pose[2])
	game.corridor.refresh(p.position)
	p.rotation.y = pose[3]
	p.camera.rotation.x = pose[4]
	p.velocity = Vector3.ZERO
	p.jump_requested = false
	p.move(Vector2.ZERO)
	yard.select(-1)
	defense.active = false
	defense.completed = int(doc.wave_completed)
	defense.attackers.clear()
	for target in game.targets:
		target.collision_layer = 0
		target.queue_free()
	game.targets.clear()
	if state.dummy_hp>0:
		game.dummy = game.spawn_enemy("raider",Vector3(4,0,12))
		game.dummy.set_meta("hp",int(state.dummy_hp))
	for point in yard.placed.keys():
		yard.remove_piece(point)
	for point in sites:
		yard.construct(sites[point].building_id,point,int(sites[point].hp),sites[point].get("opened",false))
	for row in state.wires:
		yard.grid.connect_wire(Vector3(row[0],0,row[1]),Vector3(row[2],0,row[3]))
	return true


func nearest(at: Vector3) -> String:
	var closest := INF
	var sector := "boneyard"
	for entry in game.corridor.plan.sectors:
		var d := Vector2(at.x,at.z).distance_squared_to(Vector2(entry.xz[0],entry.xz[1]))
		if d<closest:
			closest = d
			sector = entry.id
	return sector


func apply_delta(sector: String, part: Node3D) -> void:
	var id: String = part.get_meta("instance_id")
	var role: String = part.get_meta("asset_tag")
	var resource: String = role.get_slice(".",1)
	if resource in InventoryState.RESOURCES:
		part.set_meta("resource_id",resource)
		if id in game.progress.salvaged:
			deltas.record(sector,id,{"kind":"looted"})
			game.progress.salvaged.erase(id)
	var row: Dictionary = deltas.sectors.get(sector,{}).get(id,{})
	var kind: String = row.get("kind","")
	if kind=="drop":
		part.set_meta("dropped",true)
	if (kind=="looted" and resource in InventoryState.RESOURCES) or (kind=="opened" and role in ["landmark.vault25_door","landmark.corporate_vault"]) or (kind=="killed" and sector=="paluxy" and id=="paluxy_apex"):
		part.hide()
		part.collision_layer = 0
		part.queue_free()


func salvage(part: Node) -> bool:
	if not part or part.is_queued_for_deletion() or not part.has_meta("resource_id"):
		return false
	var resource: String = part.get_meta("resource_id")
	if not game.bag.exchange({resource:1}):
		game.notify("Pack full · "+resource.replace("_"," ").capitalize())
		return false
	var sector: String = part.get_meta("sector_id")
	var key: String = part.get_meta("instance_id")
	if part.has_meta("dropped"):
		deltas.forget(sector,key)
	else:
		deltas.record(sector,key,{"kind":"looted"})
	part.queue_free()
	game.notify("Salvaged · +1 "+resource.replace("_"," ").capitalize())
	return true


func open_door(part: Node) -> bool:
	if not part or part.get_meta("asset_tag","") not in ["landmark.vault25_door","landmark.corporate_vault"]:
		return false
	deltas.record(part.get_meta("sector_id"),part.get_meta("instance_id"),{"kind":"opened"})
	part.queue_free()
	return true


func drop(resource: String) -> bool:
	var sector := nearest(game.player.position)
	var root = game.corridor.sectors.loaded.get(sector)
	if not root or resource not in InventoryState.RESOURCES:
		return false
	var at: Variant = preload("res://world/drop_placement.gd").snap(game,game.player.position-game.player.global_basis.z*1.2)
	if at==null: return false
	var p: Vector3 = root.to_local(at)
	if p.length()>990 or not preload("res://world/drop_placement.gd").can_place(game,at) or not game.bag.exchange({resource:-1}):
		return false
	var id := "drop_0"
	var i := 0
	while deltas.sectors.get(sector,{}).has(id):
		i += 1
		id = "drop_%d" % i
	var row := {"kind":"drop","resource":resource,"pos":[p.x,p.y,p.z]}
	deltas.record(sector,id,row)
	spawn_drop(root,sector,id,row)
	return true


func restore_drops(sector: String, entries: Array) -> void:
	for id in deltas.sectors.get(sector,{}):
		var row: Dictionary = deltas.sectors[sector][id]
		if row.kind=="drop":
			var item := drop_spec(id,row)
			item.local_position = row.pos
			entries.append(item)


func drop_spec(id: String, row: Dictionary) -> Dictionary:
	var resolver = game.corridor.resolver
	var item: Dictionary = resolver.spec("prop."+row.resource,preload("res://world/drop_placement.gd").SIZE,Color("ad7743"),row.resource)
	item.instance_id = id
	return item


func spawn_drop(root: Node3D, sector: String, id: String, row: Dictionary) -> void:
	var part: Node3D = game.corridor.resolver.create(drop_spec(id,row))
	part.set_meta("dropped",true)
	part.set_meta("sector_id",sector)
	part.position = Vector3(row.pos[0],row.pos[1],row.pos[2])
	root.add_child(part)
	apply_delta(sector,part)
