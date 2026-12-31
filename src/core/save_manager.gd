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
	if not integer(doc.schema_version,VERSION,VERSION) or not doc.zone_id is String or doc.zone_id!="roundhouse" or not integer(doc.day,1,9999) or not integer(doc.wave_completed,0,50):
		return {}
	var p = doc.player
	if not exact(p,["hp","equipped_weapon_id","inventory"]) or not p.equipped_weapon_id is String or not integer(p.hp,0,383):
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
	if not state.has("stock"):
		state.stock = {}
	if not state.has("plots"):
		state.plots = []
	if not state.has("story"):
		state.story = null
	var required := ["sector_deltas","story","plots","wires","stock","vehicle","armory","progress","junk","pose","rounds","ap","looted","history","flags","merchant","dummy_hp"]
	if state.has("convoy"):
		required.append("convoy")
		if not ConvoyState.valid(state.convoy,doc.day):
			return {}
	else:
		# The second major plot raises the ordinary ceiling from 315 to 350
		# (level 26 + Hardy + 155 from plots). Preflight still recomputes
		# the exact entitlement from the player's own perks and buildings.
		var full_yard: bool = state.plots is Array and state.plots.size()==14
		if doc.day!=1 or p.hp>(350 if full_yard else 315):
			return {}
	if not exact(state,required):
		return {}
	if state.vehicle is Dictionary and state.vehicle.has("owner_variant"):
		# Owner marker may only bind an actual repaired signed convoy.
		# Asset/profile availability remains the current Bay preflight.
		var marker=state.vehicle.owner_variant
		if not state.has("convoy") or not ("truck" in state.convoy.fixed) or not exact(marker,["id","asset_sha256","profile_sha256"]):
			return {}
		var id_rx:=RegEx.new()
		var sha_rx:=RegEx.new()
		if id_rx.compile("^[a-z0-9][a-z0-9_-]{0,63}$")!=OK or sha_rx.compile("^[0-9a-f]{64}$")!=OK:
			return {}
		if not marker.id is String or id_rx.search(marker.id)==null or not marker.asset_sha256 is String or sha_rx.search(marker.asset_sha256)==null or not marker.profile_sha256 is String or sha_rx.search(marker.profile_sha256)==null:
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
	return doc if buildings(doc) and stores(state.stock) else {}


static func number(value, minimum, maximum) -> bool:
	return (value is float or value is int) and is_finite(value) and value>=minimum and value<=maximum


# Canonical metre coordinates. Translate legacy minimum-grid cells to the
# actual pre-merge center, including the old 2x2 well and 11x3 boxcar gate.
static func buildings(doc: Dictionary) -> bool:
	if doc.buildings.size()>1000:
		return false
	var places := {}
	var old_keys := {}
	var old_footprints := []
	for i in doc.buildings.size():
		var row = doc.buildings[i]
		if not row is Dictionary or not row.get("building_id") is String:
			return false
		var gate: bool = row.building_id=="boxcar_gate"
		var old := ["instance_id","building_id","grid_x","grid_y","rotation_quarters","hp"]
		var modern := ["instance_id","building_id","x","y","z","turn","hp"]
		if gate:
			old.append("opened")
			modern.append("opened")
			if not row.get("opened") is bool:
				return false
		if exact(row,old):
			if row.building_id not in ["barricade","corrugated_wall","auto_turret","well","generator","light","boxcar_gate"]:
				return false
			if not integer(row.grid_x,0,63) or not integer(row.grid_y,0,63) or not integer(row.rotation_quarters,0,0):
				return false
			if gate and (row.grid_x>53 or row.grid_y>61):
				return false
			var key := "piece_%d_%d" % [row.grid_x,row.grid_y]
			if row.instance_id!=key or old_keys.has(key):
				return false
			old_keys[key] = true
			var offset := Vector2(5.,1.) if gate else (Vector2(.5,.5) if row.building_id=="well" else Vector2.ZERO)
			var center := Vector2(row.grid_x-32+offset.x,row.grid_y-32+offset.y)
			for footprint in old_footprints:
				var reach: Vector2 = offset+footprint[1]
				if absf(center.x-footprint[0].x)<=reach.x and absf(center.y-footprint[0].y)<=reach.y:
					return false
			old_footprints.append([center,offset])
			var opened: bool = row.get("opened",false)
			row = {"instance_id":"piece_%d" % i,"building_id":row.building_id,"x":row.grid_x-32+offset.x,"y":0,"z":row.grid_y-32+offset.y,"turn":0.0,"hp":row.hp}
			if gate:
				row.opened = opened
			doc.buildings[i] = row
		elif not exact(row,modern) or not row.instance_id is String or row.instance_id!="piece_%d" % i:
			return false
		if not integer(row.hp,1,1000) or not number(row.x,-40,40) or not number(row.y,-1,20) or not number(row.z,-40,40) or not number(row.turn,0,359.999):
			return false
		if gate and (row.turn!=0 or row.y!=0 or not integer(row.x,-27,26) or not integer(row.z,-31,30)):
			return false
		var place := Vector3(row.x,row.y,row.z)
		if places.has(place):
			return false
		places[place] = i
	return wires(doc.runtime,places,doc.buildings.size())


static func wires(state: Dictionary, places: Dictionary, count: int) -> bool:
	if not state.wires is Array or state.wires.size()>1000:
		return false
	var targets := {}
	for i in state.wires.size():
		var row = state.wires[i]
		if not row is Array or row.size() not in [2,4]:
			return false
		for value in row:
			if not integer(value,0 if row.size()==2 else -32,count-1 if row.size()==2 else 31):
				return false
		if row.size()==4:
			row = [places.get(Vector3(row[0],0,row[1]),-1),places.get(Vector3(row[2],0,row[3]),-1)]
		if -1 in row or row[0]==row[1] or targets.has(int(row[1])):
			return false
		targets[int(row[1])] = true
		state.wires[i] = [int(row[0]),int(row[1])]
	return true


static func stores(stock) -> bool:
	if not stock is Dictionary or stock.size()>64:
		return false
	for id in stock:
		if not stock[id] is Array or stock[id].is_empty() or stock[id].size()>500:
			return false
		for hp in stock[id]:
			if not integer(hp,1,1000):
				return false
	return true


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

