class_name ProgressionState
extends RefCounted

var catalog := {}
var xp := 0
var perks := []
var discovered := false
# Totals from the buildings standing in the yard, on top of the perks.
var extra := {}


func setup(records: Array) -> void:
	for perk in records:
		catalog[perk.id] = perk


func level() -> int:
	return mini(26,1+xp/100)


func points() -> int:
	return level()/2-perks.size()


func gain(amount: int) -> void:
	xp += clampi(amount,0,1000000-xp)


func pick(id: String) -> bool:
	if not catalog.has(id) or points()<=0 or id in perks or level()<catalog[id].level:
		return false
	perks.append(id)
	return true


func bonus(effect: String) -> int:
	for id in perks:
		if catalog[id].effect == effect:
			return int(catalog[id].amount)+int(extra.get(effect,0))
	return int(extra.get(effect,0))


func max_hp() -> int:
	return 100+3*(level()-1)+bonus("max_hp")


func snapshot() -> Dictionary:
	return {"xp":xp,"level":level(),"perks":perks.duplicate(),"discovered":discovered}


func restore(record) -> bool:
	if not SaveManager.exact(record,["xp","level","perks","discovered"]) or not SaveManager.integer(record.xp,0,1000000):
		return false
	xp = int(record.xp)
	if not record.discovered is bool or record.level!=level() or not record.perks is Array:
		return false
	discovered = record.discovered
	for id in record.perks:
		if not id is String or not pick(id):
			return false
	return true
