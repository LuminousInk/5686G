class_name YardShow
extends RefCounted

# The Boneyard with everything finished: every plot, the powerhouse and the whole wall at tier three, all of it staffed
# and running. No two of these are rivals, and together they use exactly what a finished powerhouse makes.
const SLOT := "user://built_up.v1.json"
const OUTDOORS := ["trading_post","water_purifier","ranger_station","bunkhouse"]
const INDOORS := ["power_armour_works","robot_works"]
const STORES := {"metal_scrap":60,"wood_scrap":60,"food":20,"water":20,"circuitry":30,"rubber":30,"ammo":120,"caps":300}


static func raise(game) -> String:
	if game.yard.defense.active:
		return "Not during a raid"
	# Never the player's own yard.
	game.saves.slot = SLOT
	var plots = game.plots
	var outdoors := OUTDOORS.duplicate()
	var indoors := INDOORS.duplicate()
	for i in plots.sites.size():
		var size: String = plots.plan.plots[i].size
		var id: String = {"wall":"battlement","power":"powerhouse"}.get(size,"")
		if id.is_empty():
			id = indoors.pop_front() if size=="major" else outdoors.pop_front()
		plots.sites[i] = plots.blank(plots.plan.plots[i])
		plots.sites[i].merge({"clear":true,"building":id,"tier":3},true)
	# The settlers who would have walked in one by one are all here already.
	var spare: Array = plots.crew.book.settlers.map(func(row): return row.id)
	for i in plots.sites.size():
		while plots.sites[i].crew.size()<mini(2,plots.crew.need(i)) and spare:
			plots.sites[i].crew.append(spare.pop_front())
	plots.crew.life.snap = true
	for i in plots.sites.size():
		plots.show_site(i)
	plots.refit()
	plots.crew.fill()
	plots.crew.mood.measure()
	for id in STORES:
		var short: int = mini(STORES[id],game.bag.limit(id))-game.bag.count(id)
		if short>0:
			game.bag.exchange({id:short})
	game.hp = game.progress.max_hp()
	game.saves.save_game()
	return "The Boneyard, finished. This one has its own save"
