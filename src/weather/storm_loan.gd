class_name StormLoan
extends RefCounted

# Things borrowed from the rest of the game: lights, fog, colours. Somebody else may set them at any time, so the
# value to give back is whatever they last wrote, never what the storm wrote.
var rows := {}


func base(owner: Object, property: String):
	var key := [owner.get_instance_id(),property]
	var now = owner.get(property)
	if not rows.has(key):
		rows[key] = [owner,now,now]
	elif not same(now,rows[key][2]):
		rows[key][1] = now
	return rows[key][1]


func put(owner: Object, property: String, value) -> void:
	var key := [owner.get_instance_id(),property]
	base(owner,property)
	owner.set(property,value)
	# Read back: single precision may round it.
	rows[key][2] = owner.get(property)


static func same(a, b) -> bool:
	return a.is_equal_approx(b) if a is Color else is_equal_approx(a,b) if a is float else a==b


func give_back() -> void:
	for row in rows.keys():
		var held: Array = rows[row]
		if is_instance_valid(held[0]) and same(held[0].get(row[1]),held[2]):
			held[0].set(row[1],held[1])
	rows.clear()
