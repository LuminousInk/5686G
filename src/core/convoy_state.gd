class_name ConvoyState
extends RefCounted

# One signed crew manifest. A legacy save has no manifest, no supply clock,
# no extra bonuses and no unclaimed opening rewards.
const SIZE := 7
const SLOT := "user://first-watch.v1.json"
const JOBS := [
	{"title":"Gunhand","gun":"Ember","armor":"Road leathers","was":"gunhand",
	 "bonus":{"damage":3,"resist":1},"effect":"+3 weapon damage. Take 1 less damage per hit."},
	{"title":"Outrider","gun":"Rattler","armor":"Rider's jacket","was":"driver",
	 "bonus":{"vehicle_damage":8,"hull":20},"effect":"+8 vehicle weapon damage and +20 truck hull."},
	{"title":"Railwright","gun":"Sundog","armor":"Rivet plates","was":"driver",
	 "bonus":{"turret":4,"resist":2},"effect":"+4 turret damage. Take 2 less damage per hit."},
	{"title":"Field medic","gun":"Arcwell","armor":"Trauma vest","was":"medic",
	 "bonus":{"healing":12,"max_hp":10},"effect":"+12 healing from food and +10 maximum health."},
	{"title":"Sharpshooter","gun":"Zenith","armor":"Scout harness","was":"gunhand",
	 "bonus":{"reload":4,"max_hp":15},"effect":"Reload 4 ticks faster and gain 15 maximum health."}
]
const ORIGINS := [
	{"title":"Religious","id":"religious","bonus":{"healing":5},"effect":"+5 healing from food."},
	{"title":"Soldiers","id":"soldiers","bonus":{"damage":1},"effect":"+1 weapon damage."},
	{"title":"Settlers","id":"settlers","bonus":{"metal":3},"effect":"+3 metal each time you scrap a batch of junk."}
]
const AIMS := [
	{"title":"Conquest","bonus":{"turret":3},"effect":"+3 damage from every automated turret."},
	{"title":"Strength in numbers","bonus":{"max_hp":10},"effect":"+10 maximum health while leading the convoy."},
	{"title":"Abundance","bonus":{"provisions":2},"effect":"+2 food and water on each run with the repaired truck."},
	{"title":"Independence","bonus":{"reactor":1},"effect":"One more unit of power from No. 6."}
]
const CREW := {
	"ticket":{"name":"Mara Vale","role":"Quartermaster","bonus":{"discount":1},
		"effect":"Pay 1 cap less per lot at the yard store.","place":"stockyards"},
	"vance":{"name":"Doc Vance","role":"Surgeon","bonus":{"healing":6},
		"effect":"Recover 6 more health when you eat.","place":"mission"},
	"pilar":{"name":"Pilar Reyes","role":"Driver","bonus":{"hull":25},
		"effect":"Increase the truck's maximum hull by 25.","place":"nukees"},
	"deacon":{"name":"Deacon Shaw","role":"Gate watch","bonus":{"resist":1},
		"effect":"Take 1 less damage from every hit.","place":"capitol"},
	"lyle":{"name":"Lyle","role":"Scrapper","bonus":{"metal":4},
		"effect":"Find 4 extra metal per batch of junk scrapped.","place":"wattz"},
	"nettie":{"name":"Nettie","role":"Cook","bonus":{"max_hp":8},
		"effect":"Gain 8 maximum health.","place":"eden"}
}
const LIMITS := {"body":2,"hair":5,"skin":6,"tint":6,"beard":2,"dye":6,
	"job":5,"origin":3,"aim":4,"mark":5,"flag":6,"pattern":4}
const DEFAULT := {"name":"Morgan","company":"Last Light","body":1,"hair":0,
	"skin":1,"tint":0,"beard":0,"dye":3,"job":0,"origin":2,"aim":1,
	"mark":0,"flag":0,"pattern":0,"deputy":"ticket"}
const FINDS := {
	"pallet":{"wood_scrap":12,"metal_scrap":3},
	"tires":{"rubber":4,"metal_scrap":2},
	"barrel":{"fuel":7,"metal_scrap":2},
	"breaker":{"circuitry":3,"metal_scrap":3},
	"crate":{"wood_scrap":8,"metal_scrap":8,"ammo":12},
	"drain":{"fuel":4,"rubber":1,"circuitry":2},
	"locker":{"water":7,"food":7}
}
const COSTS := {
	"truck":{"fuel":6,"rubber":3,"metal_scrap":12},
	"pickup":{"fuel":5,"rubber":3,"metal_scrap":10},
	"outrider":{"fuel":4,"rubber":2,"metal_scrap":8},
	"shelter":{"wood_scrap":9,"metal_scrap":3},
	"defense":{"wood_scrap":8,"metal_scrap":6},
	"randy":{"circuitry":3},
	"reactor":{"circuitry":4,"rubber":2,"metal_scrap":8},
	"still":{"wood_scrap":6,"metal_scrap":5,"circuitry":2}
}
const LOADS := {
	"ticket":{"rubber":4,"metal_scrap":8,"fuel":3},
	"vance":{"water":10,"food":4,"caps":5},
	"pilar":{"fuel":9,"rubber":3,"metal_scrap":2},
	"deacon":{"ammo":18,"wood_scrap":8,"metal_scrap":5},
	"lyle":{"circuitry":5,"metal_scrap":6,"rubber":1},
	"nettie":{"water":7,"food":12,"wood_scrap":2}
}
var profile := {}
var day := 1
var fuel := 0
var heard := []
var found := []
var fixed := []
var route := ""
var visited := false
var memorial := false
var tracked := ""


func active() -> bool:
	return not profile.is_empty()


func first_night() -> bool:
	return active() and day == 1


# A second faction destination is an independent exploration bearing, not
# another signed hauling contract. Keep the old route and its actual visit.
static func other_lead_id(marker: String) -> String:
	var id := marker.trim_prefix("lead:") if marker.begins_with("lead:") else ""
	return id if id in CREW else ""


static func other_lead_marker(id: String) -> String:
	return "lead:"+id if id in CREW else ""


func can_follow_other_lead(id: String) -> bool:
	return active() and day>1 and visited and route in CREW and id in CREW and id!=route


static func legal_name(label, max_size: int) -> bool:
	if not label is String or label.is_empty() or label.length()>max_size or label.strip_edges()!=label:
		return false
	for ch in label:
		if ch.unicode_at(0)<32 or ch in ["[","]","<",">","/","\\"] or ch.unicode_at(0)==127:
			return false
	return true


static func valid_profile(p) -> bool:
	if not SaveManager.exact(p,DEFAULT.keys()) or not p.deputy is String or not p.deputy in CREW:
		return false
	if not legal_name(p.name,18) or not legal_name(p.company,22):
		return false
	for id in LIMITS:
		if not SaveManager.integer(p[id],0,LIMITS[id]-1):
			return false
	return true


static func unique_subset(values, table: Dictionary) -> bool:
	if not values is Array or values.size()>table.size():
		return false
	for id in values:
		if not id is String or not table.has(id) or values.count(id)!=1:
			return false
	return true


static func valid(record, number) -> bool:
	if not SaveManager.exact(record,["profile","fuel","heard","found","fixed","route","visited","memorial","tracked"]):
		return false
	if not valid_profile(record.profile) or not SaveManager.integer(record.fuel,0,999):
		return false
	if not unique_subset(record.heard,CREW) or not unique_subset(record.found,FINDS) or not unique_subset(record.fixed,COSTS):
		return false
	if not record.route is String or not record.visited is bool or not record.memorial is bool:
		return false
	if not record.tracked is String:
		return false
	var other := other_lead_id(record.tracked)
	var other_ok: bool = not other.is_empty() and number>1 and record.visited and record.route in CREW and other!=record.route
	if not (record.tracked=="" or record.tracked in CREW or record.tracked in COSTS or record.tracked in FINDS or record.tracked in ["fire","chair"] or other_ok):
		return false
	if not record.route.is_empty() and record.route not in record.heard:
		return false
	if (number>1 or record.visited) and record.route.is_empty():
		return false
	if "reactor" in record.fixed and "randy" not in record.fixed:
		return false
	return SaveManager.integer(number,1,9999)


func snapshot() -> Dictionary:
	return {"profile":profile.duplicate(),"fuel":fuel,"heard":heard.duplicate(),"found":found.duplicate(),
		"fixed":fixed.duplicate(),"route":route,"visited":visited,"memorial":memorial,"tracked":tracked}


func restore(data: Dictionary, number: int) -> void:
	day = number
	profile = data.profile.duplicate()
	for k in LIMITS:
		profile[k] = int(profile[k])
	fuel = int(data.fuel)
	heard = data.heard.duplicate()
	found = data.found.duplicate()
	fixed = data.fixed.duplicate()
	route = data.route
	visited = data.visited
	memorial = data.memorial
	tracked = data.tracked


static func bonuses(p: Dictionary) -> Dictionary:
	var out := {}
	for source in [JOBS[p.job],ORIGINS[p.origin],AIMS[p.aim],CREW[p.deputy]]:
		for id in source.bonus:
			out[id] = out.get(id,0)+source.bonus[id]
	return out


static func dressed(p: Dictionary) -> Dictionary:
	var look := p.duplicate()
	look.plates = p.job == 2
	look.coat = p.job in [1,3,4]
	look.scarf = p.job in [0,1,4]
	look.band = [1,0,4,1,2][p.job]
	return look


func reactor() -> int:
	if not active():
		return 0
	return (8 if "reactor" in fixed else 2) + int(AIMS[profile.aim].bonus.get("reactor",0))


func available_power() -> int:
	return reactor() - (1 if "shelter" in fixed else 0) - (1 if "still" in fixed else 0)
