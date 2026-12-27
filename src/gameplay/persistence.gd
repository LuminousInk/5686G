extends RefCounted

var game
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
		var x := int(point.x)+32
		var y := int(point.z)+32
		rows.append({"instance_id":"piece_%d_%d" % [x,y],"building_id":body.get_meta("piece"),
			"grid_x":x,"grid_y":y,"rotation_quarters":0,"hp":body.get_meta("hp")})
	var quest = game.ticket.quest
	var dummy_hp := 0
	if is_instance_valid(game.dummy) and game.targets.has(game.dummy):
		dummy_hp = int(game.dummy.get_meta("hp"))
	# Atlas X/Z and height above ground keep the existing v1 bounds valid on ridges.
	var origin: Vector3 = game.corridor.position
	var vehicle: Dictionary = game.car.bay.snapshot()
	vehicle.pose[0] -= origin.x
	vehicle.pose[2] -= origin.z
	vehicle.pose[1] -= game.corridor.relief.grade(vehicle.pose[0],vehicle.pose[2])
	var at: Vector3 = p.position-origin
	at.y -= game.corridor.relief.grade(at.x,at.z)
	return {"schema_version":SaveManager.VERSION,"zone_id":"roundhouse","day":1,
		"wave_completed":yard.defense.completed,"buildings":rows,
		"player":{"hp":game.hp,"equipped_weapon_id":game.weapon.id,"inventory":SaveManager.rows(game.bag)},
		"runtime":{"pose":[at.x,at.y,at.z,p.rotation.y,p.camera.rotation.x],
			"ap":game.ap,"vehicle":vehicle,"wires":yard.grid.snapshot(),"armory":game.armory.snapshot(),"progress":game.progress.snapshot(),"rounds":game.rounds,"dummy_hp":dummy_hp,"looted":game.looted.keys(),"junk":game.pad.junk.duplicate(),
			"history":quest.history.duplicate(),"flags":quest.flags.duplicate(),"merchant":SaveManager.rows(game.ticket.merchant)}}


func save_game() -> bool:
	if game.car.driving or game.yard.defense.active or game.hp==0:
		return false
	var text := JSON.stringify(snapshot(),"",true,true)
	if SaveManager.decode(text).is_empty():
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
	var sites := {}
	for row in doc.buildings:
		if not yard.specs.has(row.building_id) or row.hp>yard.specs[row.building_id].max_hp:
			return false
		var point := Vector3(row.grid_x-32,0,row.grid_y-32)
		if yard.site(row.building_id,point,true)!="":
			return false
		sites[point] = row
	if not yard.grid.valid(state.wires,sites):
		return false
	# Everything is validated before replacing live state.
	game.ticket.close()
	game.pad.tab = -1
	game.ticket.quest = quest
	game.ticket.pilot.visible = quest.flags.has("pilot_light_resolved")
	game.ticket.merchant = merchant
	game.bag = bag
	game.progress = progress
	game.corridor.sectors.clear()
	game.corridor.encounters.reset()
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
	game.car.bay.restore(state.vehicle)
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
	# A catalog with fewer waves still loads the save. Progress stops at its last wave.
	defense.completed = mini(int(doc.wave_completed),defense.waves.size())
	defense.attackers.clear()
	for target in game.targets:
		target.collision_layer = 0
		target.queue_free()
	game.targets.clear()
	if state.dummy_hp>0:
		game.dummy = game.spawn_enemy("super_mutant_skirmisher",Vector3(4,0,12))
		game.dummy.set_meta("hp",int(state.dummy_hp))
	for point in yard.placed.keys():
		yard.remove_piece(point)
	for point in sites:
		yard.construct(sites[point].building_id,point,int(sites[point].hp))
	for row in state.wires:
		yard.grid.connect_wire(Vector3(row[0],0,row[1]),Vector3(row[2],0,row[3]))
	return true
