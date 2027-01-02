class_name CampLedger
extends RefCounted

# Food and water are shared inventory units. A change either fits in its
# entirety or costs nothing, including fuel, which lives in the convoy tank.
const SALVAGE := ConvoyState.FINDS
const JOBS := ConvoyState.COSTS
const LOADS := ConvoyState.LOADS
const PEOPLE := ConvoyState.SIZE
const TRADES := {
	"fuel":{"caps":-6,"fuel":4},
	"water":{"caps":-5,"water":7},
	"food":{"caps":-5,"food":7},
	"rubber":{"caps":-4,"rubber":2},
	"circuitry":{"caps":-5,"circuitry":2},
	"metal_scrap":{"caps":-4,"metal_scrap":6},
	"wood_scrap":{"caps":-3,"wood_scrap":6}
}
# One paid extra lot for the actual visited route, not another dawn delivery.
# Every route keeps its ordinary shop, signed convoy order and deputy bonus.
const ROUTE_LOT := "faction_supply"
const ROUTE_LOTS := {
	"ticket":{"caps":-7,"rubber":2,"metal_scrap":6},
	"vance":{"caps":-9,"water":7,"food":7},
	"pilar":{"caps":-9,"fuel":4,"rubber":2},
	"deacon":{"caps":-9,"ammo":12,"wood_scrap":6},
	"lyle":{"caps":-8,"circuitry":2,"metal_scrap":6},
	"nettie":{"caps":-7,"food":7,"wood_scrap":6}
}
const ROUTE_LABELS := {"ticket":"Stockyards lot","vance":"Mission provisions","pilar":"Comanche spares","deacon":"Ranger ammunition","lyle":"Wattz components","nettie":"Eden provisions"}
# Faction help offsets materials on one existing work order, never places
# an object or completes the order itself. The actual fixed flag still owns
# one-time construction, and the selected route's existing visit owns access.
const ROUTE_AID := {
	"ticket":{"job":"pickup","save":{"metal_scrap":3}},
	"vance":{"job":"still","save":{"circuitry":1,"metal_scrap":1}},
	"pilar":{"job":"outrider","save":{"fuel":2,"rubber":1}},
	"deacon":{"job":"defense","save":{"wood_scrap":2,"metal_scrap":2}},
	"lyle":{"job":"reactor","save":{"circuitry":2}},
	"nettie":{"job":"shelter","save":{"wood_scrap":3}}
}
const NAMES := {"caps":"caps","fuel":"L fuel","ammo":"rounds","wood_scrap":"wood",
	"metal_scrap":"metal","circuitry":"circuitry","rubber":"rubber","food":"food","water":"water"}
var record: ConvoyState
var bag: InventoryState


func _init(state: ConvoyState, stock: InventoryState) -> void:
	record = state
	bag = stock


func count(id: String) -> int:
	return record.fuel if id == "fuel" else bag.count(id)


func days(id: String) -> int:
	return count(id) / PEOPLE


static func describe(changes: Dictionary, signed := false) -> String:
	var pieces := PackedStringArray()
	for id in changes:
		if changes[id]:
			var plus := "+" if signed and changes[id]>0 else ""
			pieces.append("%s%d %s" % [plus,changes[id],NAMES[id]])
	return "   /   ".join(pieces)


func missing(price: Dictionary) -> Dictionary:
	var need := {}
	for id in price:
		if price[id]>count(id):
			need[id] = price[id]-count(id)
	return need


func exchange(changes: Dictionary) -> bool:
	var delta := changes.duplicate()
	var liters = delta.get("fuel",0)
	if not liters is int or record.fuel+liters<0 or record.fuel+liters>999:
		return false
	delta.erase("fuel")
	if not bag.exchange(delta):
		return false
	record.fuel += liters
	return true


func take(id: String) -> bool:
	if not record.active() or id not in SALVAGE or id in record.found or not exchange(SALVAGE[id]):
		return false
	record.found.append(id)
	if record.tracked == id:
		record.tracked = ""
	return true


func faction_lot_ready() -> bool:
	return record.active() and record.day>1 and record.visited and record.route in ROUTE_LOTS


func faction_lot_label() -> String:
	return ROUTE_LABELS.get(record.route,"") if faction_lot_ready() else ""


func quote(id: String) -> Dictionary:
	var trade: Dictionary
	if id==ROUTE_LOT:
		if not faction_lot_ready():
			return {}
		trade = ROUTE_LOTS[record.route].duplicate()
	elif id in TRADES:
		trade = TRADES[id].duplicate()
	else:
		return {}
	if record.profile.get("deputy")=="ticket":
		trade.caps += 1
	return trade


func buy(id: String) -> bool:
	var price := quote(id)
	return record.active() and not price.is_empty() and exchange(price)


func supported_job() -> String:
	if not faction_lot_ready() or record.route not in ROUTE_AID:
		return ""
	return ROUTE_AID[record.route].job


func aid_savings(id: String) -> Dictionary:
	return ROUTE_AID[record.route].save.duplicate() if id==supported_job() and not id.is_empty() else {}


func cost_for(id: String) -> Dictionary:
	if id not in JOBS:
		return {}
	var cost: Dictionary = JOBS[id].duplicate()
	var aid := aid_savings(id)
	for ingredient in aid:
		cost[ingredient] = maxi(1,int(cost[ingredient])-int(aid[ingredient]))
	return cost


func requirement(id: String) -> String:
	if not record.active() or id not in JOBS:
		return "Unavailable"
	if id in record.fixed:
		return "Already complete"
	if id == "reactor" and "randy" not in record.fixed:
		return "Wake Randy first"
	var need := missing(cost_for(id))
	return "Need " + describe(need) if need else ""


func complete(id: String) -> bool:
	if requirement(id):
		return false
	var payment := {}
	var exact_cost := cost_for(id)
	for key in exact_cost:
		payment[key] = -exact_cost[key]
	if not exchange(payment):
		return false
	record.fixed.append(id)
	if record.tracked == id:
		record.tracked = ""
	return true


func listen(id: String) -> bool:
	if not record.active() or id not in ConvoyState.CREW or id in record.heard:
		return false
	record.heard.append(id)
	if record.tracked == id:
		record.tracked = ""
	return true


func choose(id: String) -> bool:
	if not record.first_night() or id not in record.heard:
		return false
	record.route = id
	record.tracked = "fire"
	return true


func haul() -> Dictionary:
	return haul_for(record.route)


# Gross route preview. Never choose a route or alter stock while browsing.
func haul_for(route_id: String) -> Dictionary:
	if route_id not in LOADS or (record.day>1 and route_id!=record.route):
		return {}
	var working := "truck" in record.fixed
	if not working and record.day>1:
		return {}
	var loadout: Dictionary = LOADS[route_id].duplicate()
	if working:
		var extra: int = ConvoyState.AIMS[record.profile.aim].bonus.get("provisions",0)
		for id in ["food","water"]:
			loadout[id] = loadout.get(id,0) + 2 + extra
	if "pickup" in record.fixed:
		loadout.metal_scrap = loadout.get("metal_scrap",0) + 4
		loadout.wood_scrap = loadout.get("wood_scrap",0) + 4
	if "outrider" in record.fixed:
		loadout.fuel = loadout.get("fuel",0) + 3
		loadout.caps = loadout.get("caps",0) + 3
	return loadout


func forecast() -> Dictionary:
	return forecast_for(record.route)


# Same exact delivery, ration and stack limits, without choosing a route.
func forecast_for(route_id: String) -> Dictionary:
	var delta := haul_for(route_id)
	delta.water = delta.get("water",0) - PEOPLE + (PEOPLE if "still" in record.fixed else 0)
	delta.food = delta.get("food",0) - PEOPLE
	for id in delta:
		# An overflowing delivery leaves its surplus at the source.
		var limit := 999 if id == "fuel" else bag.limit(id)
		delta[id] = mini(delta[id],limit-count(id))
	return delta


func shortage() -> Dictionary:
	var problems := {}
	var delta := forecast()
	for id in ["water","food"]:
		var left: int = count(id)+delta[id]
		if left < 0:
			problems[id] = -left
	return problems


# Only offer an already-heard first-night alternative that genuinely
# covers both dawn rations under the same current forecast as advance().
# A suggested lead does not select it or change the actual supplies.
func survival_lead() -> String:
	if not record.first_night() or not record.route or shortage().is_empty():
		return ""
	var best := ""
	var margin := -1
	for id: String in record.heard:
		if id==record.route or id not in LOADS:
			continue
		var delta := forecast_for(id)
		var left := mini(count("water")+int(delta.water),count("food")+int(delta.food))
		if left>=0 and left>margin:
			margin = left
			best = id
	return best


func advance() -> bool:
	if not record.active() or not record.route or record.day>=9999 or not exchange(forecast()):
		return false
	record.day += 1
	return true
