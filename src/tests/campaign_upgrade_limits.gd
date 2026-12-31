extends SceneTree

# Exercise the ordinary v1 campaign, with no signed profile. Seed XP and
# supplies only. Use the real purchase, construction and upgrade checks.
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


func run() -> void:
	var destination := OS.get_environment("ROUNDHOUSE_TEST_SAVE")
	if destination.is_empty() or FileAccess.file_exists(destination) or FileAccess.file_exists(destination+".tmp"):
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
	print("UPGRADES RESULT failed=",failed)
	quit(1 if failed else 0)
