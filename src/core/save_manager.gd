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
	if not integer(doc.schema_version,VERSION,VERSION) or not doc.zone_id is String or doc.zone_id!="roundhouse" or not integer(doc.day,1,1) or not integer(doc.wave_completed,0,50):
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
	if state is Dictionary and not state.has("stock"):
		state.stock = {}
	if state is Dictionary and not state.has("plots"):
		state.plots = []
	# Everything the story remembers. Checked by Story, which knows the quests.
	if state is Dictionary and not state.has("story"):
		state.story = null
	if not exact(state,["story","plots","wires","stock","vehicle","armory","progress","junk","pose","rounds","ap","looted","history","flags","merchant","dummy_hp"]):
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


# Pieces in metres. Rows on the older one-metre grid, and wires between grid points, become the same shape.
static func buildings(doc: Dictionary) -> bool:
	if doc.buildings.size()>1000:
		return false
	var seen := {}
	var places := {}
	for i in doc.buildings.size():
		var row = doc.buildings[i]
		if exact(row,["instance_id","building_id","grid_x","grid_y","rotation_quarters","hp"]):
			if not integer(row.grid_x,0,63) or not integer(row.grid_y,0,63) or not integer(row.rotation_quarters,0,0):
				return false
			if not row.instance_id is String or row.instance_id!="piece_%d_%d" % [row.grid_x,row.grid_y]:
				return false
			row = {"instance_id":row.instance_id,"building_id":row.building_id,"x":row.grid_x-32,"y":0,"z":row.grid_y-32,"turn":0.0,"hp":row.hp}
			doc.buildings[i] = row
		elif not exact(row,["instance_id","building_id","x","y","z","turn","hp"]) or not row.instance_id is String or row.instance_id!="piece_%d" % i:
			return false
		if not row.building_id is String or not integer(row.hp,1,1000):
			return false
		if not number(row.x,-40,40) or not number(row.y,-1,20) or not number(row.z,-40,40) or not number(row.turn,0,359.999):
			return false
		var place := Vector3(row.x,row.y,row.z)
		if seen.has(row.instance_id) or places.has(place):
			return false
		seen[row.instance_id] = true
		places[place] = i
	return wires(doc.runtime,places,doc.buildings.size())


static func wires(state: Dictionary, places: Dictionary, count: int) -> bool:
	if not state.wires is Array or state.wires.size()>1000:
		return false
	for i in state.wires.size():
		var row = state.wires[i]
		if not row is Array or row.size() not in [2,4]:
			return false
		for value in row:
			if not integer(value,0 if row.size()==2 else -32,count-1 if row.size()==2 else 31):
				return false
		if row.size()==4:
			row = [places.get(Vector3(row[0],0,row[1]),-1),places.get(Vector3(row[2],0,row[3]),-1)]
		if -1 in row or row[0]==row[1]:
			return false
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
