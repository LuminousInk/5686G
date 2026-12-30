class_name PlotHarm
extends RefCounted

# What raiders do to buildings, and how the crew put it right. Nothing is ever lost for good: a wreck stops working
# until somebody has mended a quarter of it.
const TOUGH := [1,160,260,400]
const WRECKED := .25
# Seconds for one full crew to mend a building from nothing.
const MEND := 240.0
const NEAR := 9.0
var plots
var helped := -100


func _init(owner_plots) -> void:
	plots = owner_plots


func wrecked(i: int) -> bool:
	return plots.sites[i].building!="" and plots.sites[i].condition<WRECKED


# Sites that give nothing now, for want of power or of walls.
func idle() -> Array:
	return range(plots.sites.size()).filter(func(i): return i in plots.power.dark or wrecked(i))


func strike(i: int, damage: int) -> void:
	if i<0 or i>=plots.sites.size() or damage<=0 or not plots.sites[i].building:
		return
	var site: Dictionary = plots.sites[i]
	var stood := not wrecked(i)
	site.condition = maxf(0,site.condition-float(damage)/TOUGH[int(site.tier)])
	plots.struck.emit(i)
	if stood and wrecked(i):
		plots.dust(i)
		plots.game.notify("%s is wrecked" % plots.catalog[site.building].name)
		plots.power.settle()
		plots.apply()
		plots.guards.leave(idle())


func mend(i: int, amount: float) -> void:
	var site: Dictionary = plots.sites[i]
	var down := wrecked(i)
	var step := floori(site.condition*10)
	site.condition = 1.0 if site.condition+amount>.999 else site.condition+amount
	if down and not wrecked(i):
		plots.refit()
	if floori(site.condition*10)!=step:
		plots.mended.emit(i)
	if site.condition>=1:
		plots.game.notify("%s is mended" % plots.catalog[site.building].name)


# Once a second between raids. More hands, a repair shop, or the player standing by all speed it up. The wall has no crew, so
# anyone with a job lends it a hand.
func tick(crew) -> void:
	var shop: bool = range(plots.sites.size()).any(func(i): return plots.sites[i].building=="repair_shop" and plots.tier(i) and plots.sites[i].crew)
	for i in plots.sites.size():
		if not plots.sites[i].building or plots.sites[i].condition>=1:
			continue
		var pace: float = minf(1,crew.share(i)) if crew.need(i) else .5 if crew.working() else 0.0
		pace *= 2.0 if shop else 1.0
		if plots.game.player.position.distance_to(plots.place(i).origin)<NEAR:
			pace += 2
			if crew.clock-helped>40:
				plots.game.notify("You lend a hand with the repairs")
			helped = crew.clock
		if pace>0:
			mend(i,pace/MEND)


# Materials to have it whole at once: up to two fifths of what the tier cost in metal and wood.
func bill(i: int) -> Dictionary:
	var cost: Dictionary = plots.level(i).cost
	var due := {}
	for id in ["metal_scrap","wood_scrap"]:
		if cost.has(id):
			due[id] = maxi(1,ceili(cost[id]*.4*(1-plots.sites[i].condition)))
	return due


func pay(i: int) -> bool:
	if plots.sites[i].condition>=1 or plots.game.yard.defense.active:
		return false
	var due := bill(i)
	if not plots.game.bag.exchange(InventoryState.payment(due)):
		plots.game.notify(PlotPage.missing(plots.game,due))
		return false
	mend(i,1)
	return true


# What pulling a building down gives back.
func scrap(i: int) -> Dictionary:
	var back := {}
	for level in int(plots.sites[i].tier):
		var cost: Dictionary = plots.catalog[plots.sites[i].building].tiers[level].cost
		for id in cost:
			back[id] = back.get(id,0)+int(cost[id]*plots.plan.refund)
	return back
