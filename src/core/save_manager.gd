class_name SaveManager
extends RefCounted

const VERSION := 1


static func rows(bag: InventoryState) -> Array:
	var list := []
	var ids := bag.stock.keys()
	ids.sort()
	for id in ids:
		list.append({"item_id":id,"quantity":bag.count(id)})
	return list


static func inventory(items, catalog: Dictionary, capacity := 0):
	if not items is Array:
		return null
	var bag := InventoryState.new()
	bag.catalog = catalog
	bag.capacity = capacity
	for item in items:
		if not exact(item,["item_id","quantity"]) or not item.item_id is String:
			return null
		item.item_id = {"stim":"food","salvage":"metal_scrap"}.get(item.item_id,item.item_id)
		if not catalog.has(item.item_id):
			return null
		var id: String = item.item_id
		if bag.count(id) or not integer(item.quantity,1,bag.limit(id)):
			return null
		bag.exchange({id:int(item.quantity)})
	return bag


static func exact(obj, keys: Array) -> bool:
	return obj is Dictionary and obj.size()==keys.size() and obj.has_all(keys)


static func integer(value, minimum, maximum) -> bool:
	return (value is float or value is int) and value>=minimum and value<=maximum and value==floor(value)


static func decode(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text)!=OK:
		return {}
	var doc = parser.data
	if not exact(doc,["schema_version","zone_id","day","wave_completed","player","buildings","runtime"]):
		return {}
	if not integer(doc.schema_version,VERSION,VERSION) or not doc.zone_id is String or doc.zone_id!="roundhouse" or not integer(doc.day,1,60) or not integer(doc.wave_completed,0,50):
		return {}
	var p = doc.player
	if not exact(p,["hp","equipped_weapon_id","inventory"]) or not p.equipped_weapon_id is String or not integer(p.hp,0,250):
		return {}
	var state = doc.runtime
	if state is Dictionary and not state.has("junk"):
		state.junk = []
	if state is Dictionary and not state.has("progress"):
		state.progress = ProgressionState.new().snapshot()
	if state is Dictionary and not state.has("armory"):
		state.armory = null
	if state is Dictionary and not state.has("vehicle"):
		state.vehicle = null
	if state is Dictionary and not state.has("wires"):
		state.wires = []
	if not state is Dictionary or not valid_deltas(state.get("sector_deltas",{})):
		return {}
	if not state.has("sector_deltas"):
		state.sector_deltas = {}
	if not exact(state,["sector_deltas","wires","vehicle","armory","progress","junk","pose","rounds","ap","looted","history","flags","merchant","dummy_hp"]):
		return {}
	if not state.pose is Array or state.pose.size()!=5:
		return {}
	for n in state.pose:
		if not (n is float or n is int) or not is_finite(n):
			return {}
	if abs(state.pose[0])>2500 or state.pose[2]<-14200 or state.pose[2]>400 or state.pose[1]<-20 or state.pose[1]>30 or abs(state.pose[4])>1.54:
		return {}
	if not integer(state.ap,0,100) or not integer(state.rounds,0,18) or not integer(state.dummy_hp,0,45):
		return {}
	if not state.looted is Array or not state.junk is Array:
		return {}
	for id in state.looted:
		if id not in ["locker","toolbox","supply_crate"] or state.looted.count(id)>1:
			return {}
	for id in state.junk:
		if id=="locker" or id not in state.looted or state.junk.count(id)>1:
			return {}
	if not state.history is Array or not state.flags is Dictionary or not doc.buildings is Array:
		return {}
	var seen := {}
	for row in doc.buildings:
		var keys := ["instance_id","building_id","grid_x","grid_y","rotation_quarters","hp"]
		var gate: bool = row is Dictionary and row.get("building_id")=="boxcar_gate"
		if gate:
			keys.append("opened")
			if not row.get("opened") is bool:
				return {}
		if not exact(row,keys):
			return {}
		if not integer(row.grid_x,0,63) or not integer(row.grid_y,0,63) or not integer(row.rotation_quarters,0,0):
			return {}
		if gate and (row.grid_x>53 or row.grid_y>61):
			return {}
		var key := "piece_%d_%d" % [row.grid_x,row.grid_y]
		if not row.instance_id is String or row.instance_id!=key or seen.has(key) or not integer(row.hp,1,1000):
			return {}
		seen[key] = true
	return doc


# Sparse mutations only. Yard rows and the single buggy keep their v1 wire
# format and are indexed in memory, never serialized a second time.
var sectors := {}
var parked_sector := ""


func record(sector: String, id: String, change: Dictionary) -> void:
	if not sectors.has(sector):
		sectors[sector] = {}
	sectors[sector][id] = change.duplicate(true)


func forget(sector: String, id: String) -> void:
	if sectors.has(sector):
		sectors[sector].erase(id)
		if sectors[sector].is_empty():
			sectors.erase(sector)


func index_globals(rows_data: Array, looted: Array, sector: String, pose: Array) -> void:
	for key in sectors.get("boneyard",{}).keys():
		if sectors.boneyard[key].kind in ["structure","container"]:
			forget("boneyard",key)
	for row in rows_data:
		record("boneyard",row.instance_id,{"kind":"structure","piece":row})
	for id in looted:
		record("boneyard",id,{"kind":"container"})
	forget(parked_sector,"@buggy")
	parked_sector = sector
	if pose:
		record(sector,"@buggy",{"kind":"parked","pose":pose})


func changes() -> Dictionary:
	var result := {}
	for sector in sectors:
		for id in sectors[sector]:
			var mutation: Dictionary = sectors[sector][id]
			if mutation.kind in ["structure","container","parked"]:
				continue
			if not result.has(sector):
				result[sector] = {}
			result[sector][id] = mutation.duplicate(true)
	return result


static func valid_deltas(data) -> bool:
	if not data is Dictionary:
		return false
	for sector in data:
		if not sector.is_valid_identifier() or not data[sector] is Dictionary:
			return false
		for id in data[sector]:
			var row = data[sector][id]
			if id.is_empty() or not row is Dictionary:
				return false
			if row.get("kind")=="drop":
				if not exact(row,["kind","resource","pos"]) or row.resource not in InventoryState.RESOURCES:
					return false
				if not row.pos is Array or row.pos.size()!=3:
					return false
				for component in row.pos:
					if typeof(component) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(component) or absf(component)>1000:
						return false
			elif not exact(row,["kind"]) or row.kind not in ["looted","killed","opened"]:
				return false
	return true
