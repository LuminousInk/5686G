class_name PlotMood
extends RefCounted

# How the yard feels: a quarter each for food, water, beds and safety.
# Held weakly: the crew owns this.
var link: WeakRef
var crew: PlotCrew:
	get: return link.get_ref()
var level := 100
var needs := {}


func _init(owner_crew) -> void:
	link = weakref(owner_crew)


# Food, water, beds and safety, each what there is against what the crew wants.
func measure() -> void:
	var heads: int = crew.working().size()
	var stock := {"food":crew.game.bag.count("food"),"water":crew.game.bag.count("water")}
	var beds := int(crew.book.beds)
	var guns: int = crew.plots.guards.rows.size()
	var standing := 0
	for i in crew.plots.sites.size():
		var site: Dictionary = crew.plots.sites[i]
		if not site.building:
			continue
		if crew.plots.plan.plots[i].size=="wall":
			guns += 1
			continue
		standing += 1
		if site.building=="bunkhouse":
			beds += 4*int(site.tier)
		var stage: Dictionary = crew.plots.tier(i)
		if stage and site.crew:
			for id in stock:
				stock[id] += 3*int(stage.yields.get(id,0))
	for body in crew.game.yard.placed.values():
		beds += int(body.get_meta("piece")=="bed")
		guns += int(body.get_meta("piece")=="auto_turret")
	for body in crew.game.people.here.values():
		guns += int(body.spec.has("raid") and body.spec.raid.clip=="aim" and absf(body.position.z)<60)
	needs = {"Food":[stock.food,heads],"Water":[stock.water,heads],"Beds":[beds,heads],"Safety":[guns,1+standing]}
	var total := 0.0
	for id in needs:
		total += 25.0*minf(1,float(needs[id][0])/maxi(1,needs[id][1]))
	level = roundi(total)


func word() -> String:
	return "Good" if level>=PlotCrew.GOOD else "Fair" if level>=PlotCrew.LOW else "Low"


# What the yard is shortest of, or nothing.
func want() -> String:
	var worst := ""
	var least := 1.0
	for id in needs:
		var share: float = float(needs[id][0])/maxi(1,needs[id][1])
		if share<least:
			least = share
			worst = id
	return worst
