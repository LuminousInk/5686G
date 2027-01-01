extends SceneTree

# Public synthetic v1 fixture; actual counted drill and a deliberately blocked
# isolated test temporary file. No real user slot, story or profile is used.
var passed := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, text: String) -> bool:
	print("ONFOOT ", "PASS " if ok else "FAIL ", text)
	if ok:
		passed += 1
	else:
		failed += 1
	return ok

func fresh(path: String) -> bool:
	return path.is_absolute_path() and not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path) and not FileAccess.file_exists(path+".tmp") and not DirAccess.dir_exists_absolute(path+".tmp")

func wait_retry() -> void:
	for i in 2*Engine.physics_ticks_per_second+5:
		await physics_frame

func guards(game, slot: String) -> void:
	var saves = game.saves
	var prior := FileAccess.get_file_as_bytes(slot)
	var hp: int = game.hp
	# Deliberate detached guard probes only, with no intervening gameplay tick.
	game.hp = 0
	saves.checkpoint()
	check(not saves.owed and not saves.write_failed and FileAccess.get_file_as_bytes(slot)==prior,"dead on-foot guard is not an I/O retry")
	game.hp = 384
	saves.checkpoint()
	check(not saves.owed and not saves.write_failed and FileAccess.get_file_as_bytes(slot)==prior,"invalid preflight is not an I/O retry")
	game.hp = hp
	saves.slot = ConvoyState.SLOT
	saves.checkpoint()
	check(not saves.owed and not saves.write_failed and not FileAccess.file_exists(ConvoyState.SLOT),"ordinary campaign cannot queue a signed slot write")
	saves.slot = slot

func drill(game, slot: String, old: String, trial: String) -> bool:
	var saves = game.saves
	saves.slot = slot
	if not check(saves.restore(old) and not game.convoy.active() and saves.save_game(),trial+": actual initial ordinary v1 checkpoint"):
		return false
	if not game.front:
		Front.new().setup(game,true)
	game.director.set_physics_process(false)
	for i in 15:
		await physics_frame
	var defense = game.yard.defense
	var wave: int = defense.completed
	var prior := FileAccess.get_file_as_bytes(slot)
	var prior_stock: Dictionary = game.bag.stock.duplicate()
	var temp := slot+".tmp"
	if not check(not game.car.driving and game.hp>0 and DirAccess.make_dir_absolute(temp)==OK,trial+": on foot living, actual temp-directory obstruction"):
		return false
	check(FileAccess.open(temp,FileAccess.WRITE)==null and FileAccess.get_file_as_bytes(slot)==prior,trial+": actual open failure preserves prior bytes")
	if not check(defense.start_custom([{"enemy_id":"skitter","count":1}],[],"drill",true),trial+": actual counted drill starts"):
		DirAccess.remove_absolute(temp)
		return false
	for i in 30:
		await physics_frame
		if game.front.fighting and defense.attackers:
			break
	if not check(game.front.fighting and defense.attackers.size()==1,trial+": one actual attacker before fixture-only damage"):
		DirAccess.remove_absolute(temp)
		return false
	saves.checkpoint()
	check(not saves.owed and not saves.write_failed and FileAccess.get_file_as_bytes(slot)==prior,trial+": active wave guard is not an I/O retry")
	for attacker in defense.attackers.duplicate():
		game.hurt(attacker,9999)
	var expected: Dictionary = game.bag.stock.duplicate()
	for id in Front.SUPPLIES:
		var got: int = mini(Front.SUPPLIES[id],game.bag.limit(id)-game.bag.count(id))
		if got>0:
			expected[id] = game.bag.count(id)+got
	for i in 30:
		await physics_frame
		if not defense.active and game.front.cleared==wave+1 and not game.front.fighting:
			break
	if not check(not defense.active and not game.car.driving and defense.completed==wave+1 and game.bag.stock==expected,trial+": actual clear and exactly one supply payout on foot"):
		DirAccess.remove_absolute(temp)
		return false
	var after_clear := FileAccess.get_file_as_bytes(slot)
	print("ONFOOT ACTUAL ",trial," blocked bytes_equal=",after_clear==prior," owed=",saves.owed," retry_at=",saves.retry_at," notice=",game.message)
	check(after_clear==prior,trial+": prior checkpoint unchanged on actual write failure")
	check(saves.owed and saves.write_failed and saves.retry_at>Engine.get_physics_frames() and "Save delayed" in game.message and not "Get out" in game.message,trial+": bounded on-foot retry pending with truthful receipt")
	if trial!="persistent":
		if not check(DirAccess.remove_absolute(temp)==OK,trial+": remove only deliberate test obstruction"):
			return false
	if trial=="load":
		check(saves.load_game() and not saves.owed and defense.completed==wave and game.bag.stock==prior_stock,trial+": ordinary load cancels pending retry and restores prior state")
		check(game.bag.exchange({"caps":1}),trial+": fixture mutation proves later retry stays canceled")
	await physics_frame
	check(FileAccess.get_file_as_bytes(slot)==prior,trial+": no immediate write loop")
	await wait_retry()
	var after_retry := FileAccess.get_file_as_bytes(slot)
	print("ONFOOT ACTUAL ",trial," after retry bytes_changed=",after_retry!=prior," owed=",saves.owed," notice=",game.message)
	if trial=="temporary":
		check(not saves.owed and after_retry!=prior and game.message=="Progress saved",trial+": exactly one recovered automatic save")
		await wait_retry()
		check(FileAccess.get_file_as_bytes(slot)==after_retry and not saves.owed,trial+": no extra write after success")
		check(saves.load_game() and defense.completed==wave+1 and game.bag.stock==expected,trial+": disk reload retains one wave and supply payout")
	else:
		if trial=="persistent":
			check(not saves.owed and after_retry==prior and "Could not save" in game.message,trial+": one failed retry gives final warning and retains prior bytes")
			if not check(DirAccess.remove_absolute(temp)==OK,trial+": remove deliberate obstruction after bounded exhaustion"):
				return false
			await wait_retry()
			check(FileAccess.get_file_as_bytes(slot)==prior and not saves.owed,trial+": no late retry after exhaustion")
		else:
			check(not saves.owed and after_retry==prior,trial+": canceled retry never rewrites prior slot")
		check(saves.load_game() and defense.completed==wave and game.bag.stock==prior_stock,trial+": prior slot remains recoverable without duplicate reward")
	return true

func run() -> void:
	var base := OS.get_environment("ROUNDHOUSE_TEST_SAVE")
	if base.is_empty() or not base.is_absolute_path() or FileAccess.file_exists(ConvoyState.SLOT):
		print("ONFOOT HOLD fresh isolated profile and slot required")
		quit(2)
		return
	for suffix in [".guards",".temporary",".persistent",".load"]:
		if not fresh(base+suffix):
			print("ONFOOT HOLD test paths must be fresh")
			quit(2)
			return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	for i in 15:
		await physics_frame
	var game = current_scene.get_node("Game")
	var saves = game.saves
	var old := FileAccess.get_file_as_string("res://tests/legacy_83362f4.json")
	saves.slot = base+".guards"
	if not check(saves.restore(old) and saves.save_game(),"actual prior slot for guard probes"):
		quit(2)
		return
	guards(game,saves.slot)
	for trial in ["temporary","persistent","load"]:
		if not await drill(game,base+"."+trial,old,trial):
			print("ONFOOT HOLD failed fixture setup")
			quit(2)
			return
	print("ONFOOT FIX RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)
