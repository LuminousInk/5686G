class_name InventoryState
extends RefCounted

var catalog := {}
var stock := {}
var capacity := 0


func setup(items: Array, initial: Dictionary) -> bool:
	for item in items:
		catalog[item.id] = item
	return exchange(initial)


func count(id: String) -> int:
	return stock.get(id, 0)


# Validate the entire transaction before changing either side.
func accepts(changes: Dictionary) -> bool:
	for id in changes:
		if not catalog.has(id) or typeof(changes[id]) != TYPE_INT:
			return false
		if changes[id] < -count(id) or changes[id] > limit(id) - count(id):
			return false
	return true


func exchange(changes: Dictionary) -> bool:
	if not accepts(changes):
		return false
	for id in changes:
		var total: int = count(id) + changes[id]
		if total == 0:
			stock.erase(id)
		else:
			stock[id] = total
	return true


# Supplies that come whether or not there is room: takes what fits and says what that was.
func take(load_up: Dictionary) -> Dictionary:
	var got := {}
	for id in load_up:
		var room := mini(load_up[id],limit(id)-count(id))
		if room>0:
			got[id] = room
	return got if exchange(got) else {}


const RESOURCES := ["metal_scrap","wood_scrap","food","water","circuitry","rubber"]


static func payment(recipe: Dictionary) -> Dictionary:
	var changes := {}
	for id in recipe:
		if id not in RESOURCES or int(recipe[id]) <= 0:
			return {}
		changes[id] = -int(recipe[id])
	return changes


func limit(id: String) -> int:
	return int(catalog[id].max_stack) + (capacity if id in RESOURCES else 0)


func scrap(contents: Array, extra := 0) -> bool:
	var changes := {}
	for recipe in contents:
		for id in recipe:
			if id not in RESOURCES:
				return false
			changes[id] = changes.get(id,0)+int(recipe[id])
	if changes.is_empty():
		return false
	changes.metal_scrap = changes.get("metal_scrap",0)+extra
	return exchange(changes)
