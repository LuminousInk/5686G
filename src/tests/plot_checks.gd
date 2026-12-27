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
	check.call(large==7 and plots.sites.size()==19 and plots.catalog.size()==22,"seven large plots, three small, a powerhouse, two in the shed and six stretches of wall")
	var each := {}
	for spec in plots.plan.buildings:
		each[spec.faction] = each.get(spec.faction,0)+1
	check.call(["chrome","brotherhood","ordo","ledger","rangers","eden","rose"].all(func(id): return each[id]==2),"two buildings for every faction asked for")
	# Power decides what may open. Nothing made means one plot, one gun line, the wall and the powerhouse.
	check.call(range(19).filter(func(i): return not plots.power.locked(i))==[1,6,9,11,12,13,14,15,16] and not plots.clear_site(0),"without power only the first plots and the wall are open")
	plots.clear_site(9)
	plots.clear_site(1)
	plots.power.settle()
	var steps := [plots.fault(1,"repair_shop")!="",plots.build(9,"powerhouse"),plots.power.supply==14,not plots.power.locked(2),plots.power.locked(4),plots.build(1,"repair_shop"),plots.power.spare()==12]
	steps.append(plots.improve_fault(1).contains("20 power"))
	steps.append_array([plots.upgrade(9),plots.power.supply==34,plots.upgrade(1),plots.improve_fault(1).contains("45 power"),plots.upgrade(9),plots.power.supply==84,not plots.power.locked(10),not plots.power.locked(17)])

	check.call(steps.all(func(ok): return ok),"a bigger powerhouse opens more plots and higher tiers")
	plots.demolish(9)
	steps = [plots.power.dark==[1],plots.tier(1).is_empty(),plots.build(9,"powerhouse"),plots.power.dark==[],plots.upgrade(9),plots.upgrade(9)]
	check.call(steps.all(func(ok): return ok),"buildings go dark without power and come back with it")
	plots.demolish(1)
	for id in InventoryState.RESOURCES:
		game.bag.stock[id] = 500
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

	for i in range(2,9):
		plots.clear_site(i)
	check.call(plots.fault(1,"war_rig_garage")!="" and plots.fault(1,"mess_hall")!="" and plots.fault(1,"gun_nest")!="" and plots.fault(1,"chapel")=="","rivals, doubles and wrong sizes are refused")
	var hull: int = game.car.max_hull()
	var life: int = game.progress.max_hp()
	var ok: bool = plots.build(1,"chapel") and plots.build(2,"repair_shop") and plots.build(3,"knights_barracks") and plots.build(6,"gun_nest")
	check.call(ok and game.progress.max_hp()==life+10 and game.car.max_hull()==hull and plots.guards.rows.size()==2,"bonuses and garrisons begin with the first tier")

	# Raids pay and improve; a plot told to wait does not improve itself.
	plots.sites[1].auto = false
	var food: int = game.bag.count("food")
	PlotHarvest.harvest(plots)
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
			for area in plots.areas(i):
				for step in 21:
					var local: Vector3 = area[0].affine_inverse()*from.lerp(to,step/20.0)
					clean = clean and (absf(local.x)>area[1].x*.5+.7 or absf(local.z)>area[1].z*.5+.7)
	check.call(clean,"no plot blocks an approach")

	# The wall: walk up the stairs, along the top, and out by the truck gate.
	for i in range(11,17):

		clean = clean and plots.build(i,"battlement")
	await tree.physics_frame
	await tree.physics_frame
	var body: CharacterBody3D = game.player
	var home := body.position
	var line: Dictionary = plots.plan.plots[13]
	var steps_up: Transform3D = PlotWall.frames(line)[PlotWall.STAIR]
	var stroll := [steps_up*Vector3(3.2,0,1.8),steps_up*Vector3(3.2,0,.2),PlotWall.frames(line)[2].origin,PlotWall.frames(line)[4].origin]
	body.position = steps_up*Vector3(-4.6,.01,1.8)
	for spot in stroll:
		for n in 300:
			var way: Vector3 = spot-body.position
			way.y = 0
			if way.length()<.25:
				break
			body.velocity = way.normalized()*4+Vector3.DOWN*3
			body.move_and_slide()
			await tree.physics_frame
	var reached: Vector3 = stroll[-1]+Vector3.UP*PlotWall.top(line)
	check.call(clean and body.position.distance_to(reached)<.5,"the train can be climbed and walked once it is boarded")
	body.position = home
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ring := PackedVector2Array()
	for i in [12,13,14,15,16,11]:
		var units: Array = plots.plan.plots[i].units.map(func(unit): return Vector2(unit[0],unit[1]))
		if i in [13,14,16]:
			units.reverse()
		ring.append_array(units)
	ring = Geometry2D.convex_hull(ring)
	var inside := true
	for i in plots.sites.size():
		if plots.plan.plots[i].size=="wall":
			continue
		for area in plots.areas(i):
			for x in [-.5,.5]:
				for z in [-.5,.5]:
					var corner: Vector3 = area[0]*(area[1]*Vector3(x,0,z))
					inside = inside and Geometry2D.is_point_in_polygon(Vector2(corner.x,corner.z),ring)
	check.call(inside,"every plot stands inside the ring")
	var open_ways := true
	for lane in yard.defense.lanes:
		var from: Vector3 = yard.defense.ground(lane.entry)+Vector3.UP
		for side in [-2.2,0,2.2]:
			var shift: Vector3 = from.normalized().cross(Vector3.UP)*side
			open_ways = open_ways and space.intersect_ray(PhysicsRayQueryParameters3D.create(from+shift,from*.8+shift+Vector3.UP*.2)).is_empty()
	check.call(open_ways,"all three entrances stay open with the wall finished")
	check.call(plots.guards.rows.any(func(row): return row.body.position.y>2),"garrisons man the wall")
	game.saves.restore(JSON.stringify(kept,"",true,true))
	await tree.physics_frame
