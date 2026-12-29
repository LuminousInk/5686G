class_name YardPage
extends RefCounted

# The whole yard on one page: a line for how people feel, then a line for each site.
static func rows(game) -> Array:
	return [-1]+range(game.plots.sites.size()).filter(func(i): return game.plots.plan.plots[i].size!="wall" or game.plots.sites[i].building)


static func build(game, cursor: int) -> Dictionary:
	var plots = game.plots
	var crew: PlotCrew = plots.crew
	crew.mood.measure()
	var list := rows(game)
	var out := []
	for i in list:
		if i<0:
			out.append(PadPages.row("The yard","%s mood" % crew.mood.word()))
			continue
		var site: Dictionary = plots.sites[i]
		var name: String = plots.desk.title(i)
		if not site.building:
			out.append(PadPages.row(name,"Opens at %d power" % plots.plan.plots[i].needs if plots.power.locked(i) else "Empty" if site.clear else "Not cleared",true))
			continue
		out.append(PadPages.row(plots.catalog[site.building].name if plots.plan.plots[i].size!="wall" else name,
			"Tier %d%s" % [site.tier,"   %d/%d crew" % [site.crew.size(),crew.need(i)] if crew.need(i) else ""],false,crew.blocked(i)!=""))
	var pick: int = list[mini(cursor,list.size()-1)]
	var page := {"title":"YARD","rows":out,"keys":[]}
	if pick<0:
		var short := crew.mood.want()
		page.detail = {"title":"The yard","stats":[["Mood","%d of 100" % crew.mood.level],["Power","%d of %d used" % [plots.power.used(),plots.power.supply]]]+crew.mood.needs.keys().map(func(id): return [id,"%d / %d" % crew.mood.needs[id],1 if crew.mood.needs[id][0]>=crew.mood.needs[id][1] else 2]),
			"text":"People are short of %s. Unhappy people work slower." % short.to_lower() if short else "Nobody has a complaint. They are looking for one."}
		return page
	if Thumbs.in_yard(game):
		page.keys = [["Enter","Open"]]
	var site: Dictionary = plots.sites[pick]
	if not site.building:
		page.detail = {"title":plots.desk.title(pick),"stats":[],"text":plots.plan.plots[pick].name+"."}
		return page
	var why := crew.blocked(pick)
	page.detail = PlotPage.detail(plots,{"name":plots.catalog[site.building].name,"faction":plots.catalog[site.building].faction},
		[["Tier","%d of 3" % site.tier],["Condition","%d%%" % floori(site.condition*100)],["Next tier","%d%%" % site.growth if site.tier<3 else "Finished"]]+([["Crew",", ".join(site.crew.map(crew.person_name)) if site.crew else "Nobody"]] if crew.need(pick) else [])+[["Blocked by",why if why else "Nothing"]],
		PlotPage.effects(plots.level(pick)))
	return page


# Open the site under the cursor. The pad goes away first.
static func enter(game, cursor: int) -> bool:
	var pick: int = rows(game)[cursor]
	if pick<0 or not Thumbs.in_yard(game):
		return false
	game.pad.tab = -1
	game.modal = ""
	return game.plots.desk.open(pick)
