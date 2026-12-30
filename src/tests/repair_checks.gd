extends RefCounted
# Faults that once cost a player something: each stays mended.


static func run(game, check: Callable) -> void:
	var plots = game.plots
	var start := JSON.stringify(game.saves.snapshot(),"",true,true)
	var i: int = range(plots.sites.size()).filter(func(n): return plots.plan.plots[n].size=="large")[0]
	if plots.sites[i].building:
		plots.demolish(i)
	for id in game.bag.RESOURCES:
		game.bag.stock[id] = 120
	plots.sites[i].merge({"clear":true,"building":"salvage_yard","tier":2},true)
	plots.refit()
	plots.crew.fill()
	var had: int = plots.sites[i].crew.size()
	plots.demolish(i)
	for id in game.bag.RESOURCES:
		game.bag.stock[id] = 120
	var ok: bool = had==2 and plots.build(i,"salvage_yard") and plots.sites[i].crew.size()==1
	var doc: Dictionary = game.saves.snapshot().duplicate(true)
	ok = ok and game.saves.restore(JSON.stringify(doc,"",true,true))
	check.call(ok,"a plot rebuilt after a bigger building still saves and loads (%d hands)" % had)

	doc.player.hp = 280
	check.call(not SaveManager.decode(JSON.stringify(doc,"",true,true)).is_empty(),"a save with more than 250 health is readable")

	var bag = game.bag
	bag.stock.ammo = bag.limit("ammo")-5
	bag.stock.food = 0
	var got: Dictionary = bag.take({"ammo":48,"food":2})
	check.call(got=={"ammo":5,"food":2} and bag.count("ammo")==bag.limit("ammo") and bag.count("food")==2,"a full ammo pouch does not cost you the rest of the supplies")

	var fair := true
	for id in ["food","water","ammo"]:
		fair = fair and game.ticket.unit_price(id,false)<=game.ticket.unit_price(id,true)
	check.call(fair and GunShelf.owed(game,GunShelf.next(game))==0,"nothing sells for more than it costs, and the gun button only lands on guns you own")
	check.call(game.saves.restore(start),"and the yard goes back as it was")
