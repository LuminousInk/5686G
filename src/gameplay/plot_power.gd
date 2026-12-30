class_name PlotPower
extends RefCounted

# The yard's power: what the powerhouse and hand-built generators make, what buildings draw,
# and which of them go dark when there is not enough.
var plots
var supply := 0
var dark := []


func _init(owner_plots) -> void:
	plots = owner_plots


# Generators also feed whatever is wired to them; only what they have over goes to the plots.
func made() -> int:
	var total: int = plots.game.convoy.available_power() if plots.game.watch!=null and plots.game.convoy.active() else 0
	for i in plots.sites.size():
		if plots.sites[i].building and not plots.harm.wrecked(i):
			total += int(plots.level(i).get("output",0))
	var yard = plots.game.yard
	var types: Dictionary = yard.grid.types_now()
	var over := []
	for point in types:
		if yard.specs[types[point]].power_produced:
			over.append(maxi(0,int(yard.specs[types[point]].power_produced)-yard.grid.draw_of(point,types,yard.grid.links)))
	over.sort()
	over.reverse()
	for n in mini(over.size(),int(plots.plan.power.generators)):
		total += over[n]
	return total


func used() -> int:
	var total := 0
	for i in plots.sites.size():
		if plots.sites[i].building and i not in dark:
			total += int(plots.level(i).power)
	return total


func spare() -> int:
	return supply-used()


# Work out who stays lit, first plot first. True when anything changed.
func settle() -> bool:
	var before := [supply,dark.duplicate()]
	supply = made()
	dark.clear()
	var left := supply
	for i in plots.sites.size():
		if not plots.sites[i].building:
			continue
		var draw := int(plots.level(i).power)
		if draw>left:
			dark.append(i)
		else:
			left -= draw
	return before!=[supply,dark]


func locked(i: int) -> bool:
	return not plots.sites[i].building and supply<int(plots.plan.plots[i].needs)


# Why there is not the power for this tier here, or nothing.
func fault(i: int, spec: Dictionary, tier: int) -> String:
	if locked(i):
		return "This plot opens at %d power" % plots.plan.plots[i].needs
	if spec.size=="power":
		return ""
	if supply<int(plots.plan.power.tiers[tier-1]):
		return "Tier %d opens at %d power" % [tier,plots.plan.power.tiers[tier-1]]
	var more := int(spec.tiers[tier-1].power)-(int(plots.level(i).power) if plots.sites[i].building and i not in dark else 0)
	if more>maxi(0,spare()):
		return "Needs %d more power, %d free" % [more,maxi(0,spare())]
	return ""
