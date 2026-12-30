extends RefCounted

# One settlement from first building to a full crew: people take jobs, walk to them, the place grows by itself,
# says what holds it back, takes shelter in a raid and comes back from a save as it was.
static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var plots = game.plots
	var crew: PlotCrew = plots.crew
	var kept: Dictionary = game.saves.snapshot().duplicate(true)
	game.saves.restore(JSON.stringify(kept,"",true,true))
	game.yard.clear()
	game.player.position = Vector3(0,.003,6)
	plots.restore([])
	for id in InventoryState.RESOURCES:
		game.bag.stock[id] = 200
	game.bag.stock.caps = 100
	for i in [0,4]:
		plots.clear_site(i)
	var ok: bool = plots.build(4,"powerhouse") and plots.build(0,"mess_hall")
	check.call(ok and plots.sites[0].crew==["nettie"] and plots.sites[4].crew.size()==1,"a new building takes on the best person for it")

	# They walk there, by a way that goes round things, and get on with it.
	crew.tick()
	var cook: Person = game.people.here.nettie
	for i in 2400:
		await tree.physics_frame
		if cook.duty and not cook.walking:
			break
	var near: float = Vector2(cook.position.x,cook.position.z).distance_to(Vector2(plots.place(0).origin.x,plots.place(0).origin.z))
	check.call(not cook.walking and near<9 and cook.clip.begins_with("work") or cook.life==null and near<9,"the cook walks to the mess hall and works (%.1f m, %s)" % [near,cook.clip])

	# Growth: by itself with crew, power and stock; slower when people are unhappy; and one line when it is stuck.
	crew.mood.measure()
	var before: float = plots.sites[4].growth
	crew.tick()
	var glad: float = plots.sites[4].growth-before
	game.bag.stock.erase("food")
	game.bag.stock.erase("water")
	before = plots.sites[4].growth
	crew.tick()
	check.call(glad>0 and plots.sites[4].growth-before>0 and plots.sites[4].growth-before<glad,"hungry people work slower")
	game.bag.stock.food = 200
	game.bag.stock.water = 200
	game.bag.stock.metal_scrap = 10
	plots.sites[4].growth = 99.9
	crew.tick()
	ok = plots.sites[4].tier==1 and crew.blocked(4)=="Needs 50 metal more"
	game.bag.stock.metal_scrap = 200
	crew.tick()
	check.call(ok and plots.sites[4].tier==2 and plots.power.supply==34 and plots.sites[4].growth==0,"a building waits for materials, says so, then improves itself")
	var caps: int = game.bag.count("caps")
	ok = crew.rush(0) and plots.sites[0].tier==2 and game.bag.count("caps")<caps
	check.call(ok and crew.need(0)==2,"caps skip the wait")

	# Work and a spare bed bring newcomers, on foot from the gate.
	plots.demolish(4)
	ok = plots.build(4,"powerhouse") and plots.upgrade(4) and plots.clear_site(1) and plots.build(1,"field_hospital") and plots.upgrade(1)
	var heads: int = crew.working().size()
	for i in 400:
		crew.tick()
	check.call(ok and crew.working().any(func(id): return id.begins_with("settler_")) and crew.working().size()>heads,"a yard with work and beds draws newcomers")
	var one: String = plots.sites[0].crew[0]
	check.call(crew.swap(0,0) and plots.sites[0].crew[0]!=one and crew.working().all(func(id): return crew.working().count(id)==1),"the desk can put someone else on a job")
	game.hp = 20
	game.player.position = plots.place(1).origin+Vector3(0,.3,0)
	crew.tick()
	check.call(game.hp>20,"the hospital treats whoever stands by it")
	game.player.position = Vector3(0,.003,6)

	# The page and the overview both say it.
	plots.desk.open(0)
	var page := PadPages.build(game,"plot",0)
	plots.desk.close()
	game.pad.open(5)
	game.pad.cursor = 1
	var yard_page := PadPages.build(game,"pad",1)
	game.pad.input_key(KEY_ENTER)
	ok = plots.desk.screen=="plot" and plots.desk.at==0 and game.pad.tab==-1
	plots.desk.close()
	check.call(ok and page.rows.size()==1+crew.need(0) and yard_page.rows.size()==8,"one page shows every site and opens each")

	# Bonuses that used to be numbers only: hand-built turrets reach further, reloads are quicker to the eye, shelves refill.
	game.progress.extra = {"turret_range":7,"reload":4,"discount":3}
	game.yard.construct("auto_turret",Vector3(0,0,10),80)
	var gun: StaticBody3D = game.yard.placed[Vector3(0,0,10)]
	var foe = game.spawn_enemy("ghoul",Vector3(0,0,25))
	await tree.physics_frame
	game.yard.defense.attackers.append(foe)
	var whole: int = foe.get_meta("hp")
	gun.set_meta("cooldown",0)
	game.yard.defense.track(gun)
	var range_bonus_observed: bool = int(foe.get_meta("hp"))<whole
	ok = range_bonus_observed
	game.progress.extra = {}
	whole = foe.get_meta("hp")
	gun.set_meta("cooldown",0)
	game.yard.defense.track(gun)
	var baseline_range_observed: bool = int(foe.get_meta("hp"))==whole
	ok = ok and baseline_range_observed
	game.yard.defense.attackers.clear()
	game.targets.erase(foe)
	foe.queue_free()
	game.yard.clear()
	game.armory.view.begin_reload()
	var plain: float = game.armory.view.reload_left
	game.progress.extra = {"reload":4}
	game.armory.view.begin_reload()
	var reload_bonus_observed: bool = game.armory.view.reload_left<plain*.8
	ok = ok and reload_bonus_observed
	game.armory.view.reset()
	plots.apply()
	var till: int = game.ticket.merchant.count("caps")
	PlotHarvest.restock(game,2)
	var restock_observed: bool = game.ticket.merchant.count("caps")>till
	print("CREW_BONUS_OBSERVATIONS ",JSON.stringify({"range_bonus_observed":range_bonus_observed,"baseline_range_observed":baseline_range_observed,"reload_bonus_observed":reload_bonus_observed,"restock_observed":restock_observed}))
	check.call(ok and restock_observed,"turret range, reload training and the trading post all do something you can see")

	# Hours: thin at night, staggered by day.
	var night := range(9).map(func(k): return crew.life.shift(k,2,0))
	var day := range(9).map(func(k): return crew.life.shift(k,12,0))
	check.call(night.count("sleep")==6 and day.count("work")>4 and "eat" in day+range(9).map(func(k): return crew.life.shift(k,12,150)),"people sleep, eat and work by the hour")

	# A raid: off the job, under cover, and back afterwards.
	crew.life.snap = true
	crew.tick()
	game.yard.defense.start_custom([{"enemy_id":"ghoul","count":1}],[],"crew_drill")
	await tree.physics_frame
	await tree.physics_frame
	var away: Array = crew.working().filter(func(id): return game.people.here[id].hiding)
	var hours: int = crew.clock
	var food_before := 0
	for enemy in game.yard.defense.attackers.duplicate():
		game.hurt(enemy,9999)
	for i in 4:
		await tree.physics_frame
	check.call(away.size()==crew.working().size() and crew.working().all(func(id): return not game.people.here[id].hiding) and crew.clock>=hours,"the crew take shelter in a raid and come back out")

	# Stakes: a struck building stops paying but keeps its tier, and its crew put it right, faster with help or money.
	var heard := []
	var ear := func(i): heard.append(i)
	plots.struck.connect(ear)
	plots.strike(0,9999)
	plots.struck.disconnect(ear)
	ok = heard==[0] and plots.condition(0)==0 and plots.sites[0].tier==2 and plots.tier(0).is_empty() and not plots.upgrade(0) and crew.blocked(0).begins_with("Wrecked")
	food_before = game.bag.count("food")
	PlotHarvest.harvest(plots)
	ok = ok and game.bag.count("food")==food_before
	crew.life.snap = true
	crew.tick()
	var hammering: bool = crew.life.places([0,0,"build",0,2])[0].clip=="hammer"
	var slow: float = plots.condition(0)
	game.player.position = plots.place(0).origin+Vector3(0,.3,0)
	crew.tick()
	check.call(ok and hammering and slow>0 and plots.condition(0)-slow>slow*1.5,"a wrecked building pays nothing until its crew mend it, and help speeds them up")
	game.player.position = Vector3(0,.003,6)
	for id in ["metal_scrap","wood_scrap"]:
		game.bag.stock[id] = 150
	ok = plots.harm.pay(0) and plots.condition(0)==1 and not plots.tier(0).is_empty()
	plots.strike(4,9999)
	ok = ok and plots.power.supply==0 and 0 in plots.power.dark and plots.harm.pay(4) and plots.power.dark.is_empty()
	check.call(ok,"paying mends it at once, and losing the powerhouse puts the lights out")
	plots.strike(1,40)

	# Kept in the four fields saves already had, and read back the same.
	plots.sites[1].growth = 42.0
	var rows: Array = plots.snapshot()
	var text := JSON.stringify(game.saves.snapshot(),"",true,true)
	plots.sites[1].growth = 0.0
	plots.sites[1].crew = []
	ok = game.saves.restore(text) and plots.snapshot()==rows and rows.all(func(row): return row.size()==4) and plots.sites[1].growth==42 and plots.condition(1)<1
	var bad: Dictionary = JSON.parse_string(text)
	bad.runtime.plots[1][1] = "field_hospital:900:nobody here:100"
	ok = ok and not game.saves.restore(JSON.stringify(bad,"",true,true)) and plots.snapshot()==rows
	check.call(ok,"crews and growth survive a save, and a spoiled row is refused")
	var old: Dictionary = JSON.parse_string(text)
	for row in old.runtime.plots:
		row[1] = row[1].get_slice(":",0)
	ok = game.saves.restore(JSON.stringify(old,"",true,true)) and plots.sites[0].building=="mess_hall" and plots.sites[0].crew.is_empty()
	crew.tick()
	check.call(ok and not plots.sites[0].crew.is_empty(),"older saves load and the crew finds its own way back to work")
	game.saves.restore(JSON.stringify(kept,"",true,true))
	await tree.physics_frame
	preload("res://tests/repair_checks.gd").run(game,check)
