class_name InventoryState
extends RefCounted

var catalog := {}
var stock := {}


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
		if changes[id] < -count(id) or changes[id] > int(catalog[id].max_stack) - count(id):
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
