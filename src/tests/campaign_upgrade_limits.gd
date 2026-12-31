extends SceneTree

# Exercise the ordinary v1 campaign with seeded XP, supplies and a position
# at the bay. Use the real purchase, construction, upgrade and repair checks.
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("UPGRADES ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1
	return ok


func build(game, index: int, id: String) -> bool:
	var plots = game.plots
	for resource in InventoryState.RESOURCES:
		game.bag.stock[resource] = 800
	if not plots.sites[index].clear and not plots.clear_site(index):
		return false
	return plots.build(index,id) and plots.upgrade(index) and plots.upgrade(index)


func garage(game, old: String, destination: String) -> void:
	game.saves.slot = destination
	if not check(game.saves.restore(old),"restore ordinary campaign before garage upgrades"):
		return
	game.progress.gain(2500)
	check(game.pick_perk("grease_monkey"),"buy Grease Monkey")
	var upgrades := {4:"powerhouse",0:"tyre_works",12:"war_rig_garage",13:"cinder_foundry"}
	for index in upgrades:
		if not check(build(game,index,upgrades[index]),"tier 3 "+upgrades[index]):
			return
	# The older depot parks the truck outside the current bay.
	game.car.position = game.car.HOME
	game.player.position = game.car.bay.terminal.position+Vector3.LEFT
	check(game.car.install_vehicle_mod("chassis_armor","welded_plate"),"purchase welded plate at the bay")
	while game.car.hp<game.car.max_hull() and game.car.repair():
		pass
	check(game.plots.power.dark.is_empty() and game.car.hp==565,"powered garage repairs to 565 hull")
	check(game.saves.save_game(),"save at maximum ordinary hull")
	game.car.hp = 160
	check(game.saves.load_game() and game.car.hp==565 and game.car.max_hull()==565
		and game.car.mounts.chassis_armor=="welded_plate","exact hull, perk and plate on disk reload")
	var before: Dictionary = game.saves.snapshot()
	var bad := before.duplicate(true)
	bad.runtime.vehicle.hp = 566
	check(not game.saves.restore(JSON.stringify(bad)) and game.saves.snapshot()==before,"reject excess hull")
	bad = before.duplicate(true)
	bad.runtime.plots.clear()
	check(not game.saves.restore(JSON.stringify(bad)) and game.saves.snapshot()==before,"reject hull without the garage")


func storage(game, old: String, destination: String) -> void:
	game.saves.slot = destination
	if not check(game.saves.restore(old),"restore ordinary campaign before storage upgrades"):
		return
	game.progress.gain(200)
	check(game.pick_perk("pack_mule"),"buy Pack Mule")
	if not check(build(game,4,"powerhouse") and build(game,0,"mess_hall"),"build powered supply depot"):
		return
	var room: int = game.bag.limit("wood_scrap")-game.bag.count("wood_scrap")
	check(game.bag.exchange({"wood_scrap":room}) and game.bag.count("wood_scrap")==1449
		and not game.bag.exchange({"wood_scrap":1}),"Pack Mule plus tier 3 shelves hold exactly 1449")
	check(not game.plots.demolish(0),"cannot demolish required shelves")
	check(game.saves.save_game(),"save at maximum stock")
	game.bag.exchange({"wood_scrap":-900})
	check(game.saves.load_game() and game.bag.count("wood_scrap")==1449
		and game.bag.capacity==450,"exact stock and shelves on disk reload")
	var before: Dictionary = game.saves.snapshot()
	var bad := before.duplicate(true)
	bad.runtime.plots[0][2] = 2
	check(not game.saves.restore(JSON.stringify(bad)) and game.saves.snapshot()==before,"reject overflow after losing a tier")


# A single-enemy counted drill runs the real wave completion and automatic
# Front payout. Resolve combat with fixture damage while still at the wheel.
func win_at_wheel(game) -> bool:
	var defense = game.yard.defense
	game.player.position = game.car.position+Vector3.LEFT*2.
	if not game.car.enter_vehicle() or not defense.start_custom([{"enemy_id":"skitter","count":1}],[],"drill",true):
		return false
	for i in 30:
		await physics_frame
		if game.front.fighting and defense.attackers:
			break
	for attacker in defense.attackers.duplicate():
		game.hurt(attacker,9999)
	# Enemy drops precede the wave reward.
	var expected: Dictionary = game.bag.stock.duplicate()
	for id in Front.SUPPLIES:
		expected[id] = game.bag.count(id)+Front.SUPPLIES[id]
	for i in 30:
		await physics_frame
		if game.saves.owed:
			return not defense.active and game.car.driving and game.bag.stock==expected
	return false


func deferred_wave(game, old: String, destination: String) -> void:
	var saves = game.saves
	saves.slot = destination
	if not check(saves.restore(old) and saves.save_game(),"stage a playable pre-wave save"):
		return
	if not game.front:
		Front.new().setup(game,true)
	# Each old-save reload would otherwise schedule the unrelated prologue raid.
	game.director.set_physics_process(false)
	var temp := ProjectSettings.globalize_path(destination+".tmp")
	for trial in ["temporary","persistent","load"]:
		var before := FileAccess.get_file_as_bytes(destination)
		var wave: int = game.yard.defense.completed
		for i in 15:
			await physics_frame
		if not check(await win_at_wheel(game),"wave supply payout at the wheel in the "+trial+" case"):
			return
		var rewarded: Dictionary = game.bag.stock.duplicate()
		if not check(FileAccess.get_file_as_bytes(destination)==before and game.car.exit_vehicle(),"defer the win until exit"):
			return
		if not check(DirAccess.make_dir_absolute(temp)==OK,"block the first write after exit"):
			return
		await physics_frame
		check(saves.owed and FileAccess.get_file_as_bytes(destination)==before,"keep the failed checkpoint pending")
		if trial!="persistent":
			DirAccess.remove_absolute(temp)
		if trial=="load":
			check(saves.load_game() and not saves.owed,"loading cancels a pending retry")
			game.bag.exchange({"caps":1})
		await physics_frame
		check(FileAccess.get_file_as_bytes(destination)==before,"no immediate write loop")
		for i in 2*Engine.physics_ticks_per_second+5:
			await physics_frame
		if trial=="persistent":
			DirAccess.remove_absolute(temp)
			await physics_frame
		check(not saves.owed,"retry is bounded")
		if trial=="temporary":
			check(saves.load_game() and game.yard.defense.completed==wave+1
				and game.bag.stock==rewarded,"restored storage keeps exactly one wave and supply payout")
		else:
			check(FileAccess.get_file_as_bytes(destination)==before and saves.load_game()
				and game.yard.defense.completed==wave,"prior slot survives "+trial)


func run() -> void:
	var destination := OS.get_environment("ROUNDHOUSE_TEST_SAVE")
	for path in [destination,destination+".garage",destination+".storage",destination+".wave"]:
		if destination.is_empty() or FileAccess.file_exists(path) or FileAccess.file_exists(path+".tmp"):
			print("UPGRADES REFUSED set ROUNDHOUSE_TEST_SAVE to an unused test path")
			quit(2)
			return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	for i in 15:
		await physics_frame
	var game = current_scene.get_node("Game")
	game.saves.slot = destination
	var old := FileAccess.get_file_as_string("res://tests/legacy_83362f4.json")
	if not check(game.saves.restore(old) and not game.convoy.active(),"original ordinary v1 campaign"):
		quit(1)
		return
	game.progress.gain(2500)
	check(game.pick_perk("hardy") and game.progress.level()==26,"level 26 and Hardy")
	var upgrades := {4:"powerhouse",0:"field_hospital",1:"chapel",2:"bunkhouse",12:"power_armour_works",13:"biodome"}
	for index in upgrades:
		if not check(build(game,index,upgrades[index]),"tier 3 "+upgrades[index]):
			quit(1)
			return
	game.story.mend()
	var sites: Array = game.plots.snapshot()
	check(game.plots.power.dark.is_empty() and game.hp==350,"powered settlement heals to 350 HP")
	var saved: Dictionary = game.saves.snapshot()
	check(game.saves.save_game(),"save at maximum upgraded HP")
	game.damage(80)
	check(game.saves.load_game() and game.hp==350 and game.plots.snapshot()==sites
		and game.progress.perks==["hardy"] and not game.convoy.active(),"exact ordinary HP, perk and sites on disk reload")
	var before: Dictionary = game.saves.snapshot()
	var bad := saved.duplicate(true)
	bad.player.hp = 351
	check(not game.saves.restore(JSON.stringify(bad)) and game.saves.snapshot()==before,"reject HP beyond the ordinary maximum")
	bad = saved.duplicate(true)
	bad.runtime.progress.perks.clear()
	check(not game.saves.restore(JSON.stringify(bad)) and game.saves.snapshot()==before,"reject HP without the earned perk")
	bad = saved.duplicate(true)
	bad.runtime.plots.clear()
	check(not game.saves.restore(JSON.stringify(bad)) and game.saves.snapshot()==before,"reject HP without the upgrades")
	garage(game,old,destination+".garage")
	storage(game,old,destination+".storage")
	await deferred_wave(game,old,destination+".wave")
	print("UPGRADES RESULT failed=",failed)
	quit(1 if failed else 0)
