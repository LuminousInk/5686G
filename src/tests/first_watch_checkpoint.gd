extends SceneTree

# Run with a fresh XDG_DATA_HOME, LONESTAR_CHECKPOINT_FIXTURE=1,
# LONESTAR_FRONT=1 and LONESTAR_FIRST_WATCH=1. Use --fixed-fps 60.
# The title, opening, camp and Continue use gameplay input. Run old-save
# and failure fixtures only after both normal Continue checks.
const SLOT := ConvoyState.SLOT
var driver := preload("res://beta/check.gd").new()
var game
var watch
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("CHECKPOINT ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failed += 1
	return ok


func key(code: int) -> void:
	driver.press(current_scene,code)
	await process_frame


func launch(action: String) -> bool:
	await process_frame
	var host = current_scene
	if not host.startup or not host.startup.title.visible or host.startup.title.cursor!=action:
		return false
	await key(KEY_ENTER)
	for i in 30000:
		if current_scene!=host:
			return false
		if is_instance_valid(host.game) and is_instance_valid(host.game.watch) and not host.menu.loading:
			game = host.game
			watch = game.watch
			return not host.startup.title.visible and game.saves.slot==SLOT
		await process_frame
	return false


func walk(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_W
	event.physical_keycode = KEY_W
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func face(point: Vector3) -> void:
	var delta: Vector3 = point-game.player.camera.global_position
	game.player.rotation.y = atan2(-delta.x,-delta.z)
	game.player.camera.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())


# Steer along the camp's own guidance and stop when the real Use action
# becomes available. No position writes or direct ledger grants.
func interact(id: String) -> bool:
	var path: PackedVector2Array = watch.trail.route(id)
	var target: Vector3 = watch.camp.aim_at(id)
	var index := 1
	walk(true)
	for i in 420:
		face(target)
		if watch.field.target()==id:
			break
		var at: Vector3 = game.player.global_position
		if index<path.size()-1:
			if Vector2(at.x,at.z).distance_to(path[index])<.18:
				index += 1
			face(Vector3(path[index].x,1.65,path[index].y))
		await physics_frame
	walk(false)
	await physics_frame
	face(target)
	if watch.field.target()!=id:
		print("UNREACHED ",id," at ",game.player.global_position," path ",path," target ",watch.field.target())
		return false
	await key(KEY_E)
	return true


func register(choices := {}) -> bool:
	if watch.opening.phase!="treatment":
		return false
	await key(KEY_E)
	await key(KEY_E)
	for i in 180:
		if watch.opening.phase=="":
			break
		await process_frame
	if not await interact("ticket"):
		return false
	for i in 240:
		if watch.creator.visible:
			break
		if watch.sub.answers:
			await key(KEY_1)
		elif watch.sub.cue:
			await key(KEY_E)
		else:
			await process_frame
	for page in 5:
		if not watch.creator.visible or watch.creator.page!=page:
			return false
		if choices.has(page):
			watch.creator.activate(choices[page])
		await key(KEY_E)
	for i in 8:
		if not watch.opening.phase:
			break
		await key(KEY_E)
	return game.story.has("heard_brief") and game.convoy.active() and game.bag.count("water")==21 and FileAccess.file_exists(SLOT)


func choose_lead(id: String) -> bool:
	if not await interact(id):
		return false
	for i in 5:
		if "plan" in watch.sub.answers:
			break
		await key(KEY_E)
	if not "plan" in watch.sub.answers:
		return false
	await key(KEY_1+watch.sub.answers.keys().find("plan"))
	await key(KEY_E)
	return game.convoy.route==id


func first_watch() -> bool:
	if not await interact("pallet") or not await interact("shelter") or not watch.note.actions.has("fix"):
		return false
	await key(KEY_1)
	if not await interact("breaker") or not await interact("randy") or not watch.note.actions.has("fix"):
		return false
	await key(KEY_1)
	if not await interact("locker") or not await choose_lead("lyle"):
		return false
	return (game.convoy.fixed==["shelter","randy"]
		and game.bag.count("circuitry")==0 and game.bag.count("wood_scrap")==7
		and game.bag.count("water")==28 and game.bag.count("food")==49)


func resume_title() -> bool:
	var saved: Dictionary = game.saves.snapshot()
	await key(KEY_F1)
	if not watch.pause.visible or not "title" in watch.pause.list:
		return false
	# Headless mode doesn't populate the panel's draw-time navigation links.
	watch.pause.activate("title")
	if watch.pause.confirm!="title":
		return false
	watch.pause.activate("yes")
	await scene_changed
	if not await launch("continue"):
		return false
	var loaded: Dictionary = game.saves.snapshot()
	for id in ["convoy","story","progress","armory","looted","history","flags"]:
		# JSON records both StringName and String locker keys as "locker".
		if JSON.stringify(loaded.runtime[id])!=JSON.stringify(saved.runtime[id]):
			print("CHANGED AFTER CONTINUE ",id)
			return false
	return not watch.opening.phase and loaded.player==saved.player and loaded.day==saved.day


func isolated() -> bool:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	return (OS.get_environment("LONESTAR_CHECKPOINT_FIXTURE")=="1" and not scratch.is_empty()
		and ProjectSettings.globalize_path("user://").begins_with(scratch+"/") and not FileAccess.file_exists(SLOT+".tmp"))


func run() -> void:
	if not isolated() or FileAccess.file_exists(SLOT):
		print("CHECKPOINT REFUSED needs a fresh isolated campaign directory")
		quit(2)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not check(await launch("new"),"New game from the First Watch title") or not check(await register(),"medical opening, Mara and all registration pages"):
		quit(1)
		return
	if not check(await first_watch(),"salvage, shelter, Randy, rations and Lyle’s route"):
		quit(1)
		return
	await key(KEY_F5)
	if not check(await resume_title(),"Continue restores first-night supplies, choices and upgrades"):
		quit(1)
		return
	if not check(await interact("fire") and "sleep" in watch.note.actions,"review first dawn"):
		quit(1)
		return
	await key(KEY_1)
	await key(KEY_2)
	check(game.convoy.day==2 and game.bag.count("metal_scrap")==17 and game.bag.count("rubber")==1
		and game.bag.count("circuitry")==5 and game.bag.count("food")==42 and game.bag.count("water")==21,
		"one Lyle delivery less seven rations")
	check(game.story.has("randy_online") and game.story.order.count("randy_reactivate")==1,"paid repair advances once")
	if not check(await resume_title(),"Continue restores the day-two quest and reward"):
		quit(1)
		return
	check(await reload_supplies() and game.story.order.count("randy_reactivate")==1 and game.bag.count("circuitry")==5
		and watch.ledger.haul().is_empty() and not watch.ledger.take("breaker") and not watch.ledger.complete("randy"),
		"reload cannot duplicate cargo, salvage or repair")
	await reload_mid_magazine()
	await old_receipts()
	await failed_writes()
	await old_upgrades()
	print("CHECKPOINT RESULT failed=",failed)
	quit(1 if failed else 0)


# Spend caps through the real ledger without the store's autosave. A no-op
# reload would leave both the new stock and the debit in the player's bag.
func reload_supplies() -> bool:
	var stock: Dictionary = game.bag.stock.duplicate()
	if not watch.ledger.buy("circuitry") or stock==game.bag.stock:
		return false
	await key(KEY_F9)
	return watch.ledger.bag==game.bag and game.bag.stock==stock


func reload_mid_magazine() -> void:
	var stock: Dictionary = game.bag.stock.duplicate()
	var armory: Dictionary = game.armory.snapshot()
	game.player.camera.rotation.x = 1.3
	if not check(game.shoot() and game.reload_weapon() and game.seat>0,"begin reloading after a shot"):
		return
	await key(KEY_F9)
	check(game.seat==0 and game.delay==0 and game.bag.stock==stock and game.armory.snapshot()==armory,
		"F9 restores ready weapon, magazine and reserve mid-reload")


func old_receipts() -> void:
	var before := FileAccess.get_file_as_string(SLOT)
	var stock: Dictionary = game.bag.stock.duplicate()
	for key_name in ["looted","found"]:
		var old: Dictionary = JSON.parse_string(before)
		if key_name=="looted":
			old.runtime.looted.erase("locker")
		else:
			old.runtime.convoy.found.erase("locker")
			old.runtime.convoy.tracked = "locker"
		check(game.saves.restore(JSON.stringify(old)) and not game.story.locker()
			and not watch.camp.usable("locker") and not watch.ledger.take("locker")
			and game.convoy.tracked=="" and game.bag.stock==stock,
			"legacy signed locker with missing "+key_name+" receipt remains spent")
		await physics_frame
	check(FileAccess.get_file_as_string(SLOT)==before and game.saves.load_game(),"loading leaves original bytes untouched")


func failed_writes() -> void:
	var before := FileAccess.get_file_as_bytes(SLOT)
	game.progress.perks.append("pack_mule") # Real perk, but no points yet.
	await key(KEY_F5)
	check(FileAccess.get_file_as_bytes(SLOT)==before and not watch.overlay.fault.is_empty(),"reject unearned perk before write")
	game.progress.perks.pop_back()
	var marks: Dictionary = game.story.marks.duplicate()
	game.story.marks.erase("was_gunhand")
	await key(KEY_F5)
	check(FileAccess.get_file_as_bytes(SLOT)==before and not watch.overlay.fault.is_empty(),"reject a conflicting signed class before write")
	game.story.marks = marks
	game.armory.upgrades.ember.append_array(["optic","optic"])
	await key(KEY_F5)
	check(FileAccess.get_file_as_bytes(SLOT)==before and not watch.overlay.fault.is_empty(),"reject duplicate upgrades before write")
	game.armory.upgrades.ember.clear()
	var temp := ProjectSettings.globalize_path(SLOT+".tmp")
	if check(DirAccess.make_dir_absolute(temp)==OK,"simulate an unavailable staging file"):
		await key(KEY_F5)
		check(FileAccess.get_file_as_bytes(SLOT)==before and not watch.overlay.fault.is_empty(),"preserve save on staging failure")
		DirAccess.remove_absolute(temp)
	check(game.saves.load_game() and game.bag.count("circuitry")==5,"last good checkpoint stays playable")


func old_upgrades() -> void:
	# A v1 fixture with a paid upgrade, a perk-backed stack above the base
	# limit and the older short progress record. No inventory grants on load.
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SLOT))
	old.runtime.progress = {"xp":100,"level":2,"perks":["pack_mule"],"discovered":false}
	old.runtime.armory.mods.ember = ["optic"]
	old.runtime.convoy.profile.name = "Jo Peña"
	for stack in old.player.inventory:
		if stack.item_id=="wood_scrap":
			stack.quantity = 1023
	if not check(game.saves.restore(JSON.stringify(old)),"read short progress record and perk-backed stock"):
		return
	await key(KEY_F5)
	check(await reload_supplies() and game.progress.points()==0 and game.progress.corridor_seed==1836 and game.bag.count("wood_scrap")==1023
		and game.armory.has_mod("optic") and game.convoy.profile.name=="Jo Peña"
		and game.story.order.count("randy_reactivate")==1 and game.bag.count("circuitry")==5,
		"upgrade, perk, profile, quest and stock survive resave")
