extends RefCounted

# Plots: clearing, raising, rivals, tiers, what they pay, garrisons, and keeping it all in a save.


static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var plots = game.plots
	var yard = game.yard
	var kept: Dictionary = game.saves.snapshot().duplicate(true)
	game.saves.restore(JSON.stringify(kept,"",true,true))
	game.yard.clear()
	await tree.physics_frame
	for id in InventoryState.RESOURCES:
		game.bag.stock[id] = 500
	var large: int = plots.plan.plots.filter(func(plot): return plot.size=="large").size()
	check.call(large==6 and plots.sites.size()==9 and plots.catalog.size()==19,"six large plots, three small ones and nineteen buildings")
	var each := {}
	for spec in plots.plan.buildings:
		each[spec.faction] = each.get(spec.faction,0)+1
	check.call(["chrome","brotherhood","ordo","ledger","rangers","eden","rose"].all(func(id): return each[id]==2),"two buildings for every faction asked for")
	check.call(not plots.build(0,"chapel") and plots.clear_site(0) and not plots.clear_site(0) and game.bag.count("wood_scrap")==515,"a plot is cleared once, pays salvage and is needed before building")

	# The page: open from the board, pick by keys, raise, and return to the map.
	game.overview.toggle()
	game.overview.board.input_key(KEY_1)
	var opened: bool = plots.desk.screen=="plot" and not game.overview.visible and game.modal!=""
	plots.desk.cursor = plots.options(0).map(func(spec): return spec.id).find("mess_hall")
	plots.desk.input_key(KEY_ENTER)
	opened = opened and plots.sites[0].building=="mess_hall" and game.bag.capacity==game.progress.bonus("capacity") and game.bag.capacity>=50
	plots.desk.input_key(KEY_ESCAPE)
	opened = opened and game.overview.visible and game.modal==""
	game.overview.toggle()
	check.call(opened,"choosing a building on the board raises it and comes back to the map")

	for i in range(1,9):
		plots.clear_site(i)
	check.call(plots.fault(1,"war_rig_garage")!="" and plots.fault(1,"mess_hall")!="" and plots.fault(1,"gun_nest")!="" and plots.fault(1,"chapel")=="","rivals, doubles and wrong sizes are refused")
	var hull: int = game.car.max_hull()
	var life: int = game.progress.max_hp()
	var ok: bool = plots.build(1,"chapel") and plots.build(2,"repair_shop") and plots.build(3,"knights_barracks") and plots.build(6,"gun_nest")
	check.call(ok and game.progress.max_hp()==life+10 and game.car.max_hull()==hull and plots.guards.rows.size()==2,"bonuses and garrisons begin with the first tier")

	# Raids pay and improve; a plot told to wait does not improve itself.
	plots.sites[1].auto = false
	var food: int = game.bag.count("food")
	plots.harvest()
	check.call(game.bag.count("food")==food+4 and plots.sites[0].tier==2 and plots.sites[1].tier==1 and plots.sites[3].tier==2 and plots.guards.rows.size()==4,"a held raid pays stores and improves the plots left on auto")
	check.call(plots.upgrade(1) and plots.upgrade(1) and not plots.upgrade(1) and game.progress.max_hp()==life+35,"three tiers and no more")

	# Everything survives a save, and bad rows are turned away before anything changes.
	var snap: Dictionary = game.saves.snapshot().duplicate(true)
	game.hp = game.progress.max_hp()
	snap.player.hp = game.hp
	var text := JSON.stringify(snap,"",true,true)
	var before: Array = plots.snapshot()
	ok = game.saves.restore(text) and plots.snapshot()==before and game.hp==life+35
	var bad: Dictionary = snap.duplicate(true)
	bad.runtime.plots[4] = [1,"mercenary_quarters",1,1]
	ok = ok and not game.saves.restore(JSON.stringify(bad,"",true,true)) and plots.snapshot()==before
	bad = snap.duplicate(true)
	bad.runtime.erase("plots")
	bad.player.hp = 50
	check.call(ok and SaveManager.decode(JSON.stringify(bad,"",true,true)).runtime.plots==[],"plots are saved, rival rows are refused and older saves still open")

	# The garrison does its own shooting.
	var foe = game.spawn_enemy("ghoul",plots.guards.rows[0].body.position+Vector3(6,0,0))
	await tree.physics_frame
	var full: int = foe.get_meta("hp")
	for i in 90:
		plots.guards.fight([foe])
	check.call(int(foe.get_meta("hp"))<full,"garrisons fire on raiders in reach")
	if game.targets.has(foe):
		game.targets.erase(foe)
	foe.queue_free()

	var metal: int = game.bag.count("metal_scrap")
	ok = plots.demolish(1) and plots.sites[1].building=="" and game.bag.count("metal_scrap")>metal and game.progress.max_hp()==life and game.hp<=life
	check.call(ok,"pulling down returns half and takes its bonus away")
	var clean := true
	for lane in yard.defense.lanes:
		var from: Vector3 = yard.defense.ground(lane.entry)
		var to: Vector3 = yard.defense.ground(lane.end)
		for i in plots.sites.size():
			for step in 21:
				var local: Vector3 = plots.place(i).affine_inverse()*from.lerp(to,step/20.0)
				var half := PlotBuild.size_of(plots.plan.plots[i])*.5
				clean = clean and (absf(local.x)>half.x+.7 or absf(local.z)>half.z+.7)
	check.call(clean,"no plot blocks an approach")
	game.saves.restore(JSON.stringify(kept,"",true,true))
	await tree.physics_frame
