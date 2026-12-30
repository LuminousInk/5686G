class_name ProgressionState
extends RefCounted

var catalog := {}
var xp := 0
var perks := []
var discovered := false
var beacons := ["boneyard"]
var salvaged := []
var corridor_seed := 1836
# Derived totals from built settlement plots; restored by Persistence, not stored twice.
var extra := {}
var convoy := {}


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
	var base := int(extra.get(effect,0))+int(convoy.get(effect,0))
	for id in perks:
		if catalog[id].effect == effect:
			return int(catalog[id].amount)+base
	return base


func max_hp() -> int:
	return 100+3*(level()-1)+bonus("max_hp")


func snapshot() -> Dictionary:
	return {"xp":xp,"level":level(),"perks":perks.duplicate(),"discovered":discovered,
		"beacons":beacons.duplicate(),"salvaged":salvaged.duplicate(),"corridor_seed":corridor_seed}


func restore(record) -> bool:
	if not record is Dictionary:
		return false
	record = record.duplicate()
	record.merge({"beacons":["boneyard"],"salvaged":[],"corridor_seed":1836})
	if not SaveManager.exact(record,["xp","level","perks","discovered","beacons","salvaged","corridor_seed"]):
		return false
	if not SaveManager.integer(record.xp,0,1000000) or not SaveManager.integer(record.corridor_seed,0,2147483647):
		return false
	for list in [record.beacons,record.salvaged]:
		if not list is Array or list.size()>512:
			return false
		for key in list:
			if not key is String or list.count(key)>1:
				return false
	var candidate := ProgressionState.new()
	candidate.catalog = catalog
	candidate.xp = int(record.xp)
	if not record.discovered is bool or record.level!=candidate.level() or not record.perks is Array:
		return false
	for id in record.perks:
		if not id is String or not candidate.pick(id):
			return false
	xp = candidate.xp
	perks = candidate.perks
	discovered = record.discovered
	beacons = record.beacons.duplicate()
	salvaged = record.salvaged.duplicate()
	corridor_seed = int(record.corridor_seed)
	return true
