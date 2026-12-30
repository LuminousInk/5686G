extends RefCounted

# Plots: clearing, raising, rivals, tiers, what they pay, garrisons, and keeping it all in a save.

static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var plots = game.plots
	var yard = game.yard
	var kept: Dictionary = game.saves.snapshot().duplicate(true)
	await preload("res://tests/yard_show_checks.gd").run(game,check)
	game.saves.restore(JSON.stringify(kept,"",true,true))
	game.yard.clear()
	await tree.physics_frame
	for id in InventoryState.RESOURCES:
		game.bag.stock[id] = 500
	var large: int = plots.plan.plots.filter(func(plot): return plot.size=="large").size()
	check.call(large==4 and plots.sites.size()==14 and plots.catalog.size()==28,"four outdoor plots, two in the shed, a powerhouse and seven stretches of wall")
	var each := {}
	for spec in plots.plan.buildings:
		each[spec.faction] = each.get(spec.faction,0)+1
	check.call(plots.plan.factions.keys().all(func(id): return each[id]>=2),"at least two buildings for every faction")
	var majors: Array = plots.plan.buildings.filter(func(spec): return spec.size=="major")
	var owners := {}
	for spec in majors:
		owners[spec.faction] = 1
	check.call(majors.size()==8 and owners.size()==8 and plots.plan.buildings.filter(func(spec): return spec.size=="large").size()==18,"eight major buildings, one a faction, and eighteen minor")
	# Power decides what may open. Nothing made means one plot, one gun line, the wall and the powerhouse.
	check.call(range(14).filter(func(i): return not plots.power.locked(i))==[0,4,5,6,7,8,9,10,11] and not plots.clear_site(3),"without power only the first plots and the wall are open")
	plots.clear_site(4)
	plots.clear_site(0)
	plots.power.settle()
	var steps := [plots.fault(0,"repair_shop")!="",plots.build(4,"powerhouse"),plots.power.supply==14,not plots.power.locked(1),plots.power.locked(2),plots.build(0,"repair_shop"),plots.power.spare()==12]
	steps.append(plots.improve_fault(0).contains("20 power"))
	steps.append_array([plots.upgrade(4),plots.power.supply==34,plots.upgrade(0),plots.improve_fault(0).contains("45 power"),plots.upgrade(4),plots.power.supply==84,not plots.power.locked(3),not plots.power.locked(12)])
	check.call(steps.all(func(ok): return ok),"a bigger powerhouse opens more plots and higher tiers")
	plots.demolish(4)
	steps = [plots.power.dark==[0],plots.tier(0).is_empty(),plots.build(4,"powerhouse"),plots.power.dark==[],plots.upgrade(4),plots.upgrade(4)]
	check.call(steps.all(func(ok): return ok),"buildings go dark without power and come back with it")
	plots.demolish(0)
	for id in InventoryState.RESOURCES:
		game.bag.stock[id] = 500
	check.call(not plots.build(3,"chapel") and plots.clear_site(3) and not plots.clear_site(3) and game.bag.count("wood_scrap")==515,"a plot is cleared once, pays salvage and is needed before building")

	# The page: open from the board, pick by keys, raise, and return to the map.
	game.overview.toggle()
	game.overview.board.input_key(KEY_4)
	var opened: bool = plots.desk.screen=="plot" and not game.overview.visible and game.modal!=""
	plots.desk.cursor = plots.options(3).map(func(spec): return spec.id).find("mess_hall")
	plots.desk.input_key(KEY_ENTER)
	opened = opened and plots.sites[3].building=="mess_hall" and game.bag.capacity==game.progress.bonus("capacity") and game.bag.capacity>=50
	plots.desk.input_key(KEY_ESCAPE)
	opened = opened and game.overview.visible and game.modal==""
	game.overview.toggle()
	check.call(opened,"choosing a building on the board raises it and comes back to the map")

	for i in [1,2]:
		plots.clear_site(i)
	check.call(plots.fault(0,"war_rig_garage")!="" and plots.fault(0,"mess_hall")!="" and plots.fault(0,"chapel")=="","rivals, doubles and wrong sizes are refused")
	var hull: int = game.car.max_hull()
	var life: int = game.progress.max_hp()
	var ok: bool = plots.build(0,"chapel") and plots.build(1,"repair_shop") and plots.build(2,"knights_barracks")
	check.call(ok and game.progress.max_hp()==life+10 and game.car.max_hull()==hull and plots.guards.rows.size()==1,"bonuses and garrisons begin with the first tier")

	# Raids pay and improve; a plot told to wait does not improve itself.
	plots.sites[0].auto = false
	var food: int = game.bag.count("food")
	PlotHarvest.harvest(plots)
	check.call(game.bag.count("food")==food+4 and plots.sites[3].tier==2 and plots.sites[0].tier==1 and plots.sites[2].tier==2 and plots.guards.rows.size()>1,"a held raid pays stores and improves the plots left on auto")
	check.call(plots.upgrade(0) and plots.upgrade(0) and not plots.upgrade(0) and game.progress.max_hp()==life+35,"three tiers and no more")

	# Everything survives a save, and bad rows are turned away before anything changes.
	var snap: Dictionary = game.saves.snapshot().duplicate(true)
	game.hp = game.progress.max_hp()
	snap.player.hp = game.hp
	var text := JSON.stringify(snap,"",true,true)
	var before: Array = plots.snapshot()
	ok = game.saves.restore(text) and plots.snapshot()==before and game.hp==life+35
	var bad: Dictionary = snap.duplicate(true)
	bad.runtime.plots[1] = [1,"mercenary_quarters",1,1]
	ok = ok and not game.saves.restore(JSON.stringify(bad,"",true,true)) and plots.snapshot()==before
	bad = snap.duplicate(true)
	bad.runtime.erase("plots")
	bad.player.hp = 50
	check.call(ok and SaveManager.decode(JSON.stringify(bad,"",true,true)).runtime.plots==[],"plots are saved, rival rows are refused and older saves still open")

	# The garrison does its own shooting.
	var foe = game.spawn_enemy("ghoul",plots.guards.rows[0].body.position+Vector3(6,0,-2.6))
	await tree.physics_frame
	var full: int = foe.get_meta("hp")
	for i in 90:
		plots.guards.fight([foe])
	check.call(int(foe.get_meta("hp"))<full,"garrisons fire on raiders in reach")
	if game.targets.has(foe):
		game.targets.erase(foe)
	foe.queue_free()

	var metal: int = game.bag.count("metal_scrap")
	# Shooting that ghoul may have been worth a level, so count from here.
	var whole: int = game.progress.max_hp()
	ok = plots.demolish(0) and plots.sites[0].building=="" and game.bag.count("metal_scrap")>metal and game.progress.max_hp()==whole-35 and game.hp<=whole-35
	check.call(ok,"pulling down returns half and takes its bonus away")
	var clean := true
	for lane in yard.defense.lanes:
		var points: Array = yard.defense.way(lane)
		for i in plots.sites.size():
			for area in plots.areas(i):
				for step in 21*(points.size()-1):
					var leg := floori(step/21.0)
					var local: Vector3 = area[0].affine_inverse()*points[leg].lerp(points[leg+1],(step%21)/20.0)
					clean = clean and (absf(local.x)>area[1].x*.5+.7 or absf(local.z)>area[1].z*.5+.7)
	check.call(clean,"no plot blocks an approach")

	# The wall: walk up the stairs, along the top, and out by the truck gate.
	var moved_layout:bool=YardMoves.ready()
	var space:PhysicsDirectSpaceState3D=game.get_world_3d().direct_space_state
	var before_entrances:Array=entrance_rays(yard,space) if not moved_layout else []
	for i in range(5,12):
		clean = clean and plots.build(i,"battlement")
	await tree.physics_frame
	await tree.physics_frame
	var body: CharacterBody3D = game.player
	var home := body.position
	var line: Dictionary = plots.plan.plots[7]
	var steps_up: Transform3D = PlotWall.frames(line)[int(line.get("stair",PlotWall.STAIR)[0])]
	var stroll := [steps_up*Vector3(3.2,0,1.8),steps_up*Vector3(3.2,0,.2),PlotWall.frames(line)[1].origin,PlotWall.frames(line)[2].origin]
	body.position = steps_up*Vector3(-4.6,.01,1.8)
	for spot in stroll:
		for n in 600:
			var way: Vector3 = spot-body.position
			way.y = 0
			if way.length()<.25:
				break
			body.velocity = way.normalized()*4+Vector3.DOWN*3
			body.move_and_slide()
			await tree.physics_frame
	var reached: Vector3 = stroll[-1]+Vector3.UP*PlotWall.top(line)
	check.call(clean and body.position.distance_to(reached)<.5,"the train can be climbed and walked once it is boarded")
	if moved_layout:
		# Through the boxcar gate from outside, up one ramp and down the other.
		var across: Array = plots.plan.yard.through
		var car := Transform3D(Basis(Vector3.UP,deg_to_rad(across[2])),Vector3(across[0],0,across[1]))
		body.position = car*Vector3(0,.01,4.4)
		var climbed := 0.0
		for n in 200:
			var way: Vector3 = car*Vector3(0,0,-4.4)-body.position
			way.y = 0
			if way.length()<.25:
				break
			body.velocity = way.normalized()*4+Vector3.DOWN*3
			body.move_and_slide()
			climbed = maxf(climbed,body.position.y)
			await tree.physics_frame
		check.call(climbed>1.1 and body.position.distance_to(car*Vector3(0,0,-4.4))<.5,"the boxcar gate can be walked through")
	else:
		var zone:Node=game.get_parent()
		var stock:=zone.get_node("RollingStock/Mesh") as MeshInstance3D
		var collider:=zone.get_node("RollingStock/Collider") as CollisionShape3D
		check.call(stock.visible and not collider.disabled and collider.shape!=null and not zone.has_node("Clutter"),"incomplete freight archive retains actual baked yard collision; moved boxcar gate not active")
	body.position = home
	var ring := PackedVector2Array()
	for plot in plots.plan.plots:
		if plot.size=="wall":
			ring.append_array(plot.units.map(func(unit): return Vector2(unit[0],unit[1])))
	for row in [["shed"]+plots.plan.yard.shed]:
		ring.append(Vector2(row[1],row[2]))
	ring = Geometry2D.convex_hull(ring)
	var inside := true
	for i in plots.sites.size():
		# The two indoor plots are inside the train shed, whose brick back closes the north side.
		if plots.plan.plots[i].size in ["wall","major"]:
			continue
		for area in plots.areas(i):
			for x in [-.5,.5]:
				for z in [-.5,.5]:
					var corner: Vector3 = area[0]*(area[1]*Vector3(x,0,z))
					inside = inside and Geometry2D.is_point_in_polygon(Vector2(corner.x,corner.z),ring)
	check.call(inside,"every plot stands inside the ring")
	var after_entrances:Array=entrance_rays(yard,space)
	if moved_layout:
		check.call(after_entrances.all(func(hit):return hit.is_empty()),"all three entrances stay open with the wall finished")
	else:
		var clear_before:=0
		var preserved:=true
		for i in before_entrances.size():
			if before_entrances[i].is_empty():
				clear_before+=1
				if not after_entrances[i].is_empty():
					preserved=false
					print("BAKED_YARD_WALL_NEW_BLOCK ",i," ",after_entrances[i].collider.name)
		check.call(clear_before>0 and preserved,"baked yard wall preserves every originally clear entrance ray")
	check.call(plots.guards.rows.any(func(row): return row.body.position.y>2),"garrisons man the wall")
	game.saves.restore(JSON.stringify(kept,"",true,true))
	await tree.physics_frame


# Exact same authored source route ray cross-sections as the original Claude
# test, for both full moved layout and fallback before/after wall.
static func entrance_rays(yard,space:PhysicsDirectSpaceState3D)->Array:
	var hits:Array=[]
	# Somebody standing in a gate is not a wall.
	var folk:Array[RID]=[]
	for body in yard.game.people.find_children("*","CharacterBody3D",true,false)+yard.game.people.find_children("*","StaticBody3D",true,false):
		folk.append(body.get_rid())
	for lane in yard.defense.lanes:
		var points:Array=yard.defense.way(lane)
		var from:Vector3=points[0]+Vector3.UP
		var ahead:Vector3=points[0].direction_to(points[1])
		for side in [-1.5,0,1.5]:
			var shift:Vector3=ahead.cross(Vector3.UP)*side
			hits.append(space.intersect_ray(PhysicsRayQueryParameters3D.create(from+shift,from+ahead*20+shift,0xffffffff,folk)))
	for x in [-4.5,0,4.5]:
		hits.append(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,1,42),Vector3(x,1,21),0xffffffff,folk)))
	return hits
