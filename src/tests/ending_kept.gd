extends SceneTree
# Close the game on the Act One ending pages and open it again. The raid is won, and the ending is still to be read.
# XDG_DATA_HOME=$(mktemp -d) LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 godot --headless --path src --fixed-fps 60 -s res://tests/ending_kept.gd
const Act = preload("res://tests/story_checks.gd")
var game
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	passed += int(ok)
	failed += int(not ok)
	print("PASS " if ok else "FAIL ",label)
	return ok


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func read_on() -> bool:
	for i in 600:
		if game.news.reading():
			return true
		await physics_frame
	return false


# What a closed app leaves behind is the file, and nothing else.
func reopen() -> bool:
	game.news.pages = []
	game.news.after = Callable()
	paused = false
	game.story.blank()
	var ok: bool = game.saves.load_game()
	await wait(3)
	return ok


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	await wait(30)
	if FileAccess.file_exists(game.saves.slot):
		print("Use a fresh isolated profile")
		quit(2)
		return
	game.front.show_state("")
	game.news.pages = []
	paused = false
	Act.game = game
	Act.check = check
	var ways := {"hold":["held",{"power":"Clinic first","spill":"[10 Caps]","name":"Put it on the board","call":"","first":"Palo Pinto first","end":"We don't give him a drop"}],
		"send":["sent",{"power":"Freight","spill":"","name":"Lock it in your drawer","call":"I'm the one who's coming","first":"The yard first","end":"Send the tanker away sealed"}]}
	for plan in ways:
		await Act.act(ways[plan][0],ways[plan][1])
		# The same story, taken back to the night before the last raid.
		var story: Dictionary = game.story.snapshot()
		while story.order and not game.story.at("act1_timetable",plan):
			story.order.pop_back()
			game.story.restore(story.duplicate(true),[])
		game.director.resume()
		game.director.acting = true
		game.yard.defense.active = false
		if not check(game.story.at("act1_timetable",plan) and game.director.due()=="raid_410",plan+": the 4:10 is still to come"):
			continue
		await wait(20)
		check(game.director.raid("raid_410"),plan+": it starts")
		for i in 1500:
			game.hp = 100
			for enemy in game.yard.defense.attackers.duplicate():
				if is_instance_valid(enemy) and game.targets.has(enemy):
					game.hurt(enemy,9999)
			if not game.yard.defense.active:
				break
			await physics_frame
		check(await read_on(),plan+": it is won, and the ending is up")
		var first: String = str(game.news.pages[0])
		check(await reopen(),plan+": the game is closed there, and its save opens")
		check(game.director.due()!="raid_410" and game.story.has("act1_complete"),plan+": the raid stays won (due: '%s')" % game.director.due())
		check(await read_on() and str(game.news.pages[0])==first,plan+": the same ending is there to read")
		for i in 20:
			if game.news.reading():
				game.news.turn = 9
				game.news.next_page()
		check(not game.news.reading(),plan+": read to the last page")
		check(await reopen(),plan+": closed and opened once more")
		await wait(240)
		check(not game.news.reading() and game.story.has("act1_complete") and game.director.due()!="raid_410",plan+": and it is over")
	print("ENDING KEPT %d passed, %d failed" % [passed,failed])
	quit(int(failed>0))
