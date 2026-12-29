class_name PlotPage
extends RefCounted

# What the build screen shows for the open plot. Reads only.
const SAYS := {"reload":"Quicker reloads","turret_range":"Turret range +%d m","turret":"Turret damage +%d","damage":"Weapon damage +%d",
	"capacity":"Carry %d more of each","discount":"Shop prices down %d, shelves refilled after raids","resist":"%d less damage per hit","max_hp":"Max HP +%d",
	"vehicle_damage":"Truck guns +%d","hull":"Truck hull +%d","healing":"Food heals +%d","ap":"Shots cost %d less AP"}


static func effects(level: Dictionary) -> String:
	var lines := PackedStringArray()
	if level.has("output"):
		lines.append("Makes %d power" % level.output)
	elif level.power:
		lines.append("Draws %d power" % level.power)
	for id in level.bonus:
		lines.append(SAYS[id] % level.bonus[id] if "%" in SAYS[id] else SAYS[id])
	if level.guards:
		var guard: Dictionary = level.guards
		lines.append("%d %s%s on the line%s" % [guard.count,guard.title.to_lower(),"s" if guard.count>1 else "",", %d caps a raid" % guard.wage if guard.wage else ""])
	var stores := PackedStringArray()
	for id in level.yields:
		stores.append("+%d %s" % [level.yields[id],PadPages.label(id).trim_suffix(" Scrap").to_lower()])
	if stores:
		lines.append("After each raid: "+", ".join(stores))
	if level.heal:
		lines.append("After each raid: +%d HP" % level.heal)
	if level.mend:
		lines.append("After each raid: walls repaired %d%%" % level.mend)
	return "\n".join(lines)


static func build(game, cursor: int) -> Dictionary:
	var plots = game.plots
	var i: int = plots.desk.at
	var site: Dictionary = plots.sites[i]
	var title: String = plots.desk.title(i).to_upper()
	var leave := ["Esc","Back"]
	if plots.power.locked(i):
		return {"title":title,"rows":[PadPages.row("Locked","",true)],"keys":[leave],"detail":{"title":title,"stats":[["Opens at","%d power" % plots.plan.plots[i].needs],["Yard makes",str(plots.power.supply)]],
			"text":"Improve the powerhouse, or build generators by hand."}}
	if not site.clear:
		return {"title":title,"rows":[PadPages.row("Clear the site")],"keys":[["Enter","Clear"],leave],"detail":{"title":title,
			"stats":plots.plan.clear_yield.keys().map(func(id): return [PadPages.label(id),"+%d" % plots.plan.clear_yield[id]]),
			"text":plots.plan.plots[i].name+". Wreckage from before the war. The crew hauls it off and keeps what is useful."}}
	if site.building:
		return standing(game,i,title,leave)
	var rows := []
	var list: Array = plots.options(i)
	for spec in list:
		var why: String = plots.fault(i,spec.id)
		rows.append(PadPages.row(spec.name,"",why!=""))
	var pick: Dictionary = list[mini(cursor,list.size()-1)]
	var fault: String = plots.fault(i,pick.id)
	return {"title":title,"rows":rows,"keys":[["Enter","Upgrade" if pick.size=="wall" else "Build"],leave],"detail":detail(plots,pick,PadPages.price(game,pick.tiers[0].cost),
		(fault+".\n" if fault else "")+effects(pick.tiers[0])+"\n"+pick.text)}


# What stands here: row one is its next tier, the rest are the people who work it.
static func standing(game, i: int, title: String, leave: Array) -> Dictionary:
	var plots = game.plots
	var crew: PlotCrew = plots.crew
	var site: Dictionary = plots.sites[i]
	var spec: Dictionary = plots.catalog[site.building]
	var tier := int(site.tier)
	var cursor: int = mini(plots.desk.cursor,crew.need(i))
	var hurt: bool = site.condition<1
	var rows := [PadPages.row("Mend it","%d%%" % floori(site.condition*100)) if hurt else PadPages.row("Finished" if tier==3 else "Next: "+spec.tiers[tier].name,"" if tier==3 else "%d%%" % site.growth,tier==3)]
	for n in crew.need(i):
		var id: String = site.crew[n] if n<site.crew.size() else ""
		rows.append(PadPages.row(crew.person_name(id) if id else "Empty place",crew.book.jobs[spec.id].does if id else "",id.is_empty()))
	var keys := [["X","Really pull down" if plots.desk.sure else "Pull down"],leave]
	var why := crew.blocked(i)
	var stats := [["Tier","%d of 3" % tier]]
	if crew.need(i):
		stats.append(["Crew","%d of %d" % [site.crew.size(),crew.need(i)]])
	var text := (why+".\n" if why else "")+effects(plots.level(i))
	if cursor>0:
		keys.push_front(["Enter","Change"])
		text = "Put someone else in this place. Whoever had it takes their old job."
	elif hurt:
		keys.push_front(["Enter","Mend now"])
		stats.append_array(PadPages.price(game,plots.harm.bill(i)))
		text = why+".\nThe crew mend it for nothing. Stand by and it goes faster, or pay and it is done."
	elif tier<3:
		keys.push_front(["C","Auto: "+("on" if site.auto else "off")])
		keys.push_front(["Enter","Improve" if crew.rush_price(i)==0 else "Rush: %d caps" % crew.rush_price(i)])
		stats.append_array(PadPages.price(game,spec.tiers[tier].cost))
		if cursor==0:
			text += "\n\nNext: "+effects(spec.tiers[tier]).replace("\n",". ")
	return {"title":title,"rows":rows,"keys":keys,"detail":detail(plots,{"name":level_name(spec,tier),"faction":spec.faction},stats,text)}


static func level_name(spec: Dictionary, tier: int) -> String:
	return spec.name if spec.size=="wall" else "%s, %s" % [spec.name,spec.tiers[tier-1].name.to_lower()]


# Exactly what is short, or nothing.
static func missing(game, cost: Dictionary) -> String:
	var short := PackedStringArray()
	for id in cost:
		if game.bag.count(id)<int(cost[id]):
			short.append("%d %s" % [int(cost[id])-game.bag.count(id),PadPages.label(id).trim_suffix(" Scrap").to_lower()])
	return "Needs "+", ".join(short)+" more" if short else ""


static func detail(plots, spec: Dictionary, stats: Array, text: String) -> Dictionary:
	for stat in stats:
		stat[0] = stat[0].trim_suffix(" Scrap")
	var faction: Dictionary = plots.plan.factions[spec.faction]
	return {"title":spec.name,"owner":faction.name,"flag":PlotBuild.flag(spec.faction,faction),"stats":stats,"text":text}
