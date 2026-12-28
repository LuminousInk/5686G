class_name PlotHarvest
extends RefCounted

# A raid has been held: stores fill, the hurt are seen to, and plots improve themselves.
static func harvest(plots) -> void:
	var game = plots.game
	plots.guards.dismiss()
	var gain := {}
	var mend := 0
	for i in plots.sites.size():
		var level: Dictionary = plots.tier(i)
		if level.is_empty():
			continue
		for id in level.yields:
			gain[id] = gain.get(id,0)+int(level.yields[id])
		game.hp = mini(game.progress.max_hp(),game.hp+int(level.heal))
		mend = maxi(mend,int(level.mend))
	for id in gain:
		gain[id] = mini(gain[id],game.bag.limit(id)-game.bag.count(id))
	game.bag.exchange(gain)
	if mend:
		for body in game.yard.placed.values():
			var full: int = game.yard.specs[body.get_meta("piece")].max_hp
			body.set_meta("hp",mini(full,int(body.get_meta("hp"))+full*mend/100))
	var risen := PackedStringArray()
	# The powerhouse first: the rest may be waiting on it.
	var order := range(plots.sites.size())
	order.sort_custom(func(a,b): return int(plots.plan.plots[a].size=="power")>int(plots.plan.plots[b].size=="power"))
	for i in order:
		if plots.sites[i].building and plots.sites[i].auto and plots.upgrade(i):
			risen.append(plots.catalog[plots.sites[i].building].name)
	var words := PackedStringArray()
	for id in gain:
		if gain[id]>0:
			words.append("+%d %s" % [gain[id],PadPages.label(id).trim_suffix(" Scrap")])
	if risen:
		words.append(", ".join(risen)+" improved")
	if words:
		game.notify("   ".join(words))
