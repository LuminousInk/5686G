class_name PlotPage
extends RefCounted

# What the build screen shows for the open plot. Reads only.
const SAYS := {"reload":"Quicker reloads","turret_range":"Turret range +%d m","turret":"Turret damage +%d","damage":"Weapon damage +%d",
	"capacity":"Carry %d more of each","discount":"Prices better by %d","resist":"%d less damage per hit","max_hp":"Max HP +%d",
	"vehicle_damage":"Truck guns +%d","hull":"Truck hull +%d","healing":"Food heals +%d","ap":"Shots cost %d less AP"}


static func effects(level: Dictionary) -> String:
	var lines := PackedStringArray()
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
	var title := "PLOT %d" % (i+1)
	var leave := ["Esc","Back"]
	if not site.clear:
		return {"title":title,"rows":[PadPages.row("Clear the site")],"keys":[["Enter","Clear"],leave],"detail":{"title":title,
			"stats":plots.plan.clear_yield.keys().map(func(id): return [PadPages.label(id),"+%d" % plots.plan.clear_yield[id]]),
			"text":plots.plan.plots[i].name+". Wreckage from before the war. The crew hauls it off and keeps what is useful."}}
	var rows := []
	if site.building:
		var spec: Dictionary = plots.catalog[site.building]
		for n in 3:
			rows.append(PadPages.row("%d  %s" % [n+1,spec.tiers[n].name],"",n>site.tier,n<site.tier))
		var level: Dictionary = spec.tiers[cursor]
		var keys := [["C","Auto: "+("on" if site.auto else "off")],["X","Really pull down" if plots.desk.sure else "Pull down"],leave]
		if site.tier<3:
			keys.push_front(["Enter","Upgrade"])
		return {"title":title,"rows":rows,"keys":keys,"detail":detail(plots,spec,PadPages.price(game,level.cost) if cursor>=site.tier else [],
			effects(level)+("" if site.tier==3 else "\n\nImproves itself after a raid when the materials are in stock." if site.auto else "\n\nWaits for you to order each upgrade."))}
	var list: Array = plots.options(i)
	for spec in list:
		var why: String = plots.fault(i,spec.id)
		rows.append(PadPages.row(spec.name,"",why!=""))
	var pick: Dictionary = list[mini(cursor,list.size()-1)]
	var fault: String = plots.fault(i,pick.id)
	return {"title":title,"rows":rows,"keys":[["Enter","Build"],leave],"detail":detail(plots,pick,PadPages.price(game,pick.tiers[0].cost),
		(fault+".\n" if fault else "")+effects(pick.tiers[0])+"\n"+pick.text)}


static func detail(plots, spec: Dictionary, stats: Array, text: String) -> Dictionary:
	for stat in stats:
		stat[0] = stat[0].trim_suffix(" Scrap")
	var faction: Dictionary = plots.plan.factions[spec.faction]
	return {"title":spec.name,"owner":faction.name,"flag":PlotBuild.flag(spec.faction,faction),"stats":stats,"text":text}
