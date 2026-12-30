extends RefCounted

# The names in the log and on the world prompts agree. Costs always come from
# the same ledger quoted by the repair and watch transactions.
const JOBS := {
	"truck":["Convoy truck","Repair the truck","Drive the hauler. Its crew brings a fresh load along your chosen route each day, including 2 extra food and water."],
	"pickup":["Salvage pickup","Repair the pickup","The crew can bring back 4 extra wood and 4 extra metal on each supply run."],
	"outrider":["Scout car","Repair the scout car","Scouts bring back 3 extra litres of fuel and 3 caps on each supply run."],
	"shelter":["Sleeping quarters","Build shelter","Warm bunks restore 20 health at each dawn. Draws 1 unit of power from No. 6."],
	"defense":["South barricade","Build a barricade","A timber barricade makes cover at the approach to the fire. The crew can repel the first Ironhide scouts."],
	"randy":["Randy","Wake Randy","The yard foreman’s relay is burnt out. Replace it to unlock the fusion service panel."],
	"reactor":["No. 6  /  Reactor","Replace reactor parts","Fit a regulator and insulators. The locomotive will supply 6 more units of power for the yard."],
	"still":["Water still","Build the still","Refill 7 water before rations each dawn. Enough for everyone. Draws 1 unit of power from No. 6."]
}
const FINDS := {"pallet":"Broken pallets","tires":"Spare tires","barrel":"Fuel drum",
	"breaker":"Breaker box","crate":"Tool chest","drain":"Siphon pump","locker":"Supply locker"}
const CLUES := {
	"pallet":"Against the tent by the bunk site.",
	"tires":"Stacked on the far side of the truck.",
	"barrel":"At the rear of the convoy truck.",
	"breaker":"Between Lyle and the pickup.",
	"crate":"Near Deacon’s lantern, toward the gate.",
	"drain":"Beside the scout car in the east bay.",
	"locker":"Between Nettie and the captain’s bench."
}


static func label(id: String) -> String:
	if id in JOBS:
		return JOBS[id][0]
	if id in ConvoyState.CREW:
		return ConvoyState.CREW[id].name
	return FINDS.get(id,{"chair":"Captain’s bench","fire":"Campfire"}.get(id,""))


static func action(id: String, active: bool) -> String:
	if id in JOBS:
		return JOBS[id][1]
	if id in FINDS:
		return FINDS[id] + "    /    " + CampLedger.describe(ConvoyState.FINDS[id])
	if id in ConvoyState.CREW:
		return "Talk to Mara" if not active else "Talk to "+label(id)
	if id=="fire":
		return "Plan the next watch"
	if id=="chair":
		return "Look at the captain’s cup"
	return ""


static func nearest(id: String, ledger: CampLedger, eye: Vector3, camp) -> String:
	if id=="reactor" and "randy" not in ledger.record.fixed:
		return "randy"
	var missing := ledger.missing(ConvoyState.COSTS[id])
	var best := ""
	var distance := INF
	for post in FINDS:
		if post in ledger.record.found:
			continue
		for key in ConvoyState.FINDS[post]:
			if not key in missing:
				continue
			var d := eye.distance_squared_to(camp.aim_at(post))
			if d<distance:
				distance = d
				best = post
	return best
