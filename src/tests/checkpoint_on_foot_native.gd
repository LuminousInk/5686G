extends SceneTree

# Reproduction only: public legacy v1 fixture, actual counted drill and a
# deliberately blocked private test temporary file. No user save is loaded.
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

func run() -> void:
	var slot := OS.get_environment("ROUNDHOUSE_TEST_SAVE")
	if slot.is_empty() or not slot.is_absolute_path() or FileAccess.file_exists(slot) or DirAccess.dir_exists_absolute(slot) or FileAccess.file_exists(slot+".tmp") or DirAccess.dir_exists_absolute(slot+".tmp"):
		print("ONFOOT HOLD test slot must be fresh")
		quit(2)
		return
	change_scene_to_file("res://main.tscn")
	await scene_changed
	for i in 15:
		await physics_frame
	var game = current_scene.get_node("Game")
	var saves = game.saves
	saves.slot = slot
	var old := FileAccess.get_file_as_string("res://tests/legacy_83362f4.json")
	if not check(saves.restore(old) and not game.convoy.active() and saves.save_game(),"actual initial ordinary v1 checkpoint"):
		quit(2)
		return
	if not game.front:
		Front.new().setup(game,true)
	game.director.set_physics_process(false)
	var defense = game.yard.defense
	var wave: int = defense.completed
	var prior := FileAccess.get_file_as_bytes(slot)
	var temp := slot+".tmp"
	if not check(not game.car.driving and game.hp>0 and DirAccess.make_dir_absolute(temp)==OK,"on foot living, deliberate temp-directory obstruction"):
		quit(2)
		return
	check(FileAccess.open(temp,FileAccess.WRITE)==null and FileAccess.get_file_as_bytes(slot)==prior,"actual write-open failure with prior file unchanged")
	if not check(defense.start_custom([{"enemy_id":"skitter","count":1}],[],"drill",true),"actual counted drill starts"):
		DirAccess.remove_absolute(temp)
		quit(2)
		return
	for i in 30:
		await physics_frame
		if game.front.fighting and defense.attackers:
			break
	if not check(game.front.fighting and defense.attackers.size()==1,"one actual active attacker before test-only damage"):
		DirAccess.remove_absolute(temp)
		quit(2)
		return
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
	if not check(not defense.active and not game.car.driving and defense.completed==wave+1 and game.bag.stock==expected,"actual raid cleared and exactly one supplies payout on foot"):
		DirAccess.remove_absolute(temp)
		quit(2)
		return
	var after_clear := FileAccess.get_file_as_bytes(slot)
	print("ONFOOT ACTUAL blocked bytes_equal=",after_clear==prior," owed=",saves.owed," retry_at=",saves.retry_at," notice=",game.message)
	check(after_clear==prior,"prior checkpoint remains byte identical on actual storage failure")
	check(saves.owed and saves.retry_at>Engine.get_physics_frames() and "save" in game.message.to_lower() and not "get out" in game.message.to_lower(),"failed automatic on-foot checkpoint is pending with truthful bounded-retry feedback")
	if not check(DirAccess.remove_absolute(temp)==OK,"remove only intentional test-directory obstruction"):
		quit(2)
		return
	for i in 2*Engine.physics_ticks_per_second+5:
		await physics_frame
	var after_retry := FileAccess.get_file_as_bytes(slot)
	print("ONFOOT ACTUAL recovered bytes_changed=",after_retry!=prior," owed=",saves.owed," notice=",game.message)
	check(not saves.owed and after_retry!=prior,"exactly one automatic retry publishes new checkpoint when storage clears")
	check(saves.load_game() and defense.completed==wave+1 and game.bag.stock==expected,"actual disk reload retains one wave/reward, not old checkpoint")
	print("ONFOOT RESULT passed=",passed," failed=",failed)
	quit(1 if failed else 0)
