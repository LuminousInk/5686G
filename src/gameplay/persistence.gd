extends RefCounted

var game
var deltas := SaveManager.new()
const WatchPrefs := preload("res://first_watch/ui/preferences.gd")
const OLD_SLOT := "user://roundhouse.v1.json"
const TEMPLE_SLOT := "user://temple.v1.json"
const RELIEF_SLOT := "user://relief.v1.json"
var slot := RELIEF_SLOT
var owed := false
var retry_at := 0
var write_failed := false
# True once this session has written or read the slot. Until then it may hold somebody's older game.
var mine := false


func _init(session) -> void:
	game = session


func snapshot() -> Dictionary:
	var p: FPSController = game.player
	var rows := []
	var yard = game.yard
	for point in yard.placed:
		var body: StaticBody3D = yard.placed[point]
		rows.append({"instance_id":"piece_%d" % rows.size(),"building_id":body.get_meta("piece"),"x":point.x,"y":point.y,"z":point.z,"turn":body.get_meta("turn"),"hp":body.get_meta("hp")})
		if body.get_meta("piece")=="boxcar_gate":
			rows.back().opened = body.get_meta("opened")
	var quest: QuestEngine = game.ticket.quest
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
	var result := {"schema_version":SaveManager.VERSION,"zone_id":"roundhouse","day":game.convoy.day if game.convoy.active() else 1,
		"wave_completed":yard.defense.completed,"buildings":rows,
		"player":{"hp":game.hp,"equipped_weapon_id":game.weapon.id,"inventory":SaveManager.rows(game.bag)},
		"runtime":{"sector_deltas":deltas.changes(),"pose":[at.x,at.y,at.z,p.rotation.y,p.camera.rotation.x],
			"ap":game.ap,"vehicle":vehicle,"wires":yard.grid.snapshot(),"plots":game.plots.snapshot(),"stock":yard.edit.stock.duplicate(true),"armory":game.armory.snapshot(),"progress":game.progress.snapshot(),"rounds":game.rounds,"dummy_hp":dummy_hp,"looted":game.looted.keys(),"junk":game.pad.junk.duplicate(),
			"history":quest.history.duplicate(),"flags":kept(quest),"story":game.story.snapshot(),"merchant":SaveManager.rows(game.ticket.merchant)}}
	if game.convoy.active():
		result.runtime.convoy = game.convoy.snapshot()
	return result


# The flags this one quest has set. All quests share one set while the game runs.
static func kept(quest: QuestEngine) -> Dictionary:
	var flags := {}
	for id in quest.history:
		for flag in quest.transitions[id].set_flags:
			flags[flag] = true
	return flags


# F5 and automatic checkpoints must pass the same checks as Continue.
# Keep the original encoded bytes, since preparation converts atlas poses.
func _prepare(text: String, legacy := false, temple := false) -> Dictionary:
	var prepared := preload("res://gameplay/save_preflight.gd").prepare(game,text,legacy,temple)
	if prepared.is_empty() or (slot==ConvoyState.SLOT)!=prepared.convoy.active():
		return {}
	return prepared


func save_game() -> bool:
	write_failed = false
	# The signed convoy has its own slot; do not overwrite an ordinary campaign or pre-sign draft.
	if (slot==ConvoyState.SLOT)!=game.convoy.active() or (game.watch and not game.convoy.active()):
		return false
	if game.car.driving or game.yard.defense.active or game.hp==0:
		return false
	var text := JSON.stringify(snapshot(),"",true,true)
	if _prepare(text).is_empty():
		return false
	var temp := slot+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		write_failed = true
		return false
	var bytes := text.to_utf8_buffer()
	var ok := file.store_buffer(bytes)
	file.flush()
	ok = ok and file.get_error()==OK
	file.close()
	ok = ok and FileAccess.get_file_as_bytes(temp)==bytes
	ok = ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(slot))==OK
	write_failed = not ok
	owed = owed and not ok
	mine = mine or ok
	return ok


# The phone is putting the game away and may never bring it back. Keep what was done since the last checkpoint,
# but never over an older game, and never in the middle of a fight.
func put_away() -> bool:
	return mine and game.hud.threats(game).is_empty() and save_game()


# A wave won at the wheel cannot be saved there; wait until the driver
# is out. A verified on-foot snapshot whose write failed gets one delayed
# retry too. Guard or preflight refusals do not become storage retries.
func checkpoint() -> void:
	retry_at = 0
	var saved := save_game()
	owed = not saved and (game.car.driving or write_failed)
	if owed and write_failed:
		retry_at = Engine.get_physics_frames()+2*Engine.physics_ticks_per_second
		game.notify("Save delayed   ·   Retrying")


func settle() -> void:
	if not owed or game.car.driving or game.yard.defense.active or game.hp<=0 or Engine.get_physics_frames()<retry_at:
		return
	if save_game():
		game.notify("Progress saved")
	elif retry_at==0:
		retry_at = Engine.get_physics_frames()+2*Engine.physics_ticks_per_second
		game.notify("Save delayed   ·   Retrying")
	else:
		owed = false
		game.notify("Could not save   ·   Try saving again")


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
	var prepared := _prepare(text,legacy,temple)
	if prepared.is_empty():
		return false
	var doc: Dictionary = prepared.doc
	var state: Dictionary = prepared.state
	var progress: ProgressionState = prepared.progress
	var bag: InventoryState = prepared.bag
	var merchant: InventoryState = prepared.merchant
	var spots: Array = prepared.spots
	var yard = game.yard
	var defense = yard.defense
	# Everything is validated before replacing live state.
	game.ticket.close()
	game.pad.tab = -1
	game.ticket.merchant = merchant
	game.bag = bag
	game.progress = progress
	game.convoy = prepared.convoy
	game.story.restore(state.story,state.history)
	deltas.sectors = state.sector_deltas.duplicate(true)
	deltas.parked_sector = ""
	game.corridor.sectors.clear()
	game.corridor.encounters.reset()
	game.car.bay.restore(state.vehicle)
	game.bag.capacity = progress.bonus("capacity")
	game.plots.restore(state.plots)
	game.looted.clear()
	for id in state.looted:
		game.looted[id] = true
	game.pad.restore(state.junk)
	game.hp = int(doc.player.hp)
	game.ap = int(state.ap)
	game.armory.restore(state.armory,doc.player.equipped_weapon_id)
	game.delay = 0
	game.seat = 0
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
	owed = false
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
	yard.uses.rebuild(doc.buildings,spots,state.wires,state.stock)
	# Hand-built generators are back now, so a garage that runs on them holds the truck's plating again.
	game.plots.refit()
	if state.vehicle!=null:
		game.car.hp = mini(int(state.vehicle.hp),game.car.max_hull())
	var actual_rows := []
	for point in yard.placed:
		var body: StaticBody3D = yard.placed[point]
		actual_rows.append({"instance_id":"piece_%d" % actual_rows.size(),"building_id":body.get_meta("piece"),"x":point.x,"y":point.y,"z":point.z,"turn":body.get_meta("turn"),"hp":body.get_meta("hp")})
		if body.get_meta("piece")=="boxcar_gate":
			actual_rows.back().opened = body.get_meta("opened")
	deltas.index_globals(actual_rows,state.looted,nearest(game.car.position),game.car.bay.snapshot().pose)
	game.director.resume()
	if game.watch:
		game.watch.restored()
	mine = true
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


# Exact existing roadside placement records, not invented quest stages.
# Only the original non-dropped prop can receive its named salvage receipt.
func roadside_salvage_name(part: Node, sector: String, key: String, resource: String) -> String:
	var asset: String = part.get_meta("asset_tag","")
	if sector=="trinity_wash" and key=="trinity_wash_transponder" and asset=="salvage.circuitry" and resource=="circuitry":
		return "Trinity Wash transponder"
	if sector=="tin_wing" and key=="tin_wing_siphon_kit" and asset=="salvage.metal_scrap" and resource=="metal_scrap":
		return "Tin Wing pump tools"
	if sector=="tin_wing" and key=="tin_wing_rim" and asset=="salvage.rubber" and resource=="rubber":
		return "Tin Wing spare tire"
	return ""


func salvage(part: Node) -> bool:
	if not part or part.is_queued_for_deletion() or not part.has_meta("resource_id"):
		return false
	var resource: String = part.get_meta("resource_id")
	if not game.bag.exchange({resource:1}):
		game.notify("Pack full · "+resource.replace("_"," ").capitalize())
		return false
	var sector: String = part.get_meta("sector_id")
	var key: String = part.get_meta("instance_id")
	var roadside := ""
	if part.has_meta("dropped"):
		deltas.forget(sector,key)
	else:
		deltas.record(sector,key,{"kind":"looted"})
		roadside=roadside_salvage_name(part,sector,key,resource)
		# One optional original pickup when real original Eden or named
		# roadside salvage is accepted, never a refusal, drop or load/replay.
		if (sector=="eden" or not roadside.is_empty()) and part is Node3D and is_instance_valid(game.score) and game.score.able("pickup"):
			var watch_active: bool = is_instance_valid(game.watch) and game.convoy.active()
			if not watch_active or WatchPrefs.options.cues:
				var touch_gain := -6.0 if watch_active and WatchPrefs.options.cues==1 else 0.0
				game.score.bank.at("pickup",part.global_position,touch_gain)
	part.queue_free()
	var receipt := roadside+" salvaged" if not roadside.is_empty() else "Salvaged"
	game.notify(receipt+" · +1 "+resource.replace("_"," ").capitalize())
	return true


func open_door(part: Node) -> bool:
	if not part or part.is_queued_for_deletion() or part.get_meta("asset_tag","") not in ["landmark.vault25_door","landmark.corporate_vault"]:
		return false
	var sector: String = part.get_meta("sector_id")
	var key: String = part.get_meta("instance_id")
	var is_vault25: bool = sector=="eden" and key=="eden_vault25_door_12" and part.get_meta("asset_tag")=="landmark.vault25_door"
	if is_vault25 and deltas.sectors.get(sector,{}).get(key,{}).get("kind")=="opened":
		return false
	deltas.record(sector,key,{"kind":"opened"})
	if is_vault25:
		# The accepted door really disappears and its opened delta persists.
		# Use the exact existing metal contact, not invented pressure/voice.
		if part is Node3D and is_instance_valid(game.score) and game.score.able("impact.metal"):
			var point: Vector3 = part.global_position
			for hit: CollisionShape3D in part.find_children("*","CollisionShape3D",false,false):
				if not hit.disabled and hit.shape:
					point = hit.global_position
					break
			game.score.bank.at("impact.metal",point,-2.0,.92)
		game.notify("Vault 25 opened · Access recorded")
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


