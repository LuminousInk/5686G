extends "res://tests/first_watch_checkpoint.gd"

# Use the same isolated First Watch environment as first_watch_checkpoint.
# The camp's direct ray is shorter than the ordinary interaction ray.
const LEGACY := "user://supply-locker-legacy.test"


func reach_locker(distance: float) -> bool:
	var locker = game.get_parent().get_node("SupplyLocker")
	var path: PackedVector2Array = watch.trail.route("locker")
	var target: Vector3 = watch.camp.aim_at("locker")
	var index := 1
	walk(true)
	for i in 420:
		face(target)
		if game.aim(distance)==locker:
			walk(false)
			var eye: Vector3 = game.player.camera.global_position
			var hit: Dictionary = game.ray(eye,eye-game.player.camera.global_basis.z*3.5,[game.player.get_rid()])
			print("LOCKER hit at ",eye.distance_to(hit.position)," m")
			return true
		var at: Vector3 = game.player.global_position
		if index<path.size()-1:
			if Vector2(at.x,at.z).distance_to(path[index])<.18:
				index += 1
			face(Vector3(path[index].x,1.65,path[index].y))
		await physics_frame
	walk(false)
	return false


func signed_locker() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not check(await launch("new") and await register(),"signed New game through registration"):
		return
	var before: Dictionary = game.bag.stock.duplicate()
	var locker = game.get_parent().get_node("SupplyLocker")
	if not check(await reach_locker(3.5) and game.aim(3.28)!=locker and not watch.field.target(),
		"signed ray hits only at ordinary reach"):
		return
	check(game.reach.focus()!="Loot supply locker","no ordinary prompt outside camp reach")
	await key(KEY_E)
	check(game.bag.stock==before and not game.looted.has("locker") and "locker" not in game.convoy.found,
		"E at the longer reach pays nothing and leaves both receipts open")
	if not check(await reach_locker(3.28) and watch.field.target()=="locker","direct camp ray hits the same locker"):
		return
	await key(KEY_E)
	before.food += 7
	before.water += 7
	check(game.bag.stock==before and game.looted.has("locker") and game.convoy.found.count("locker")==1,
		"camp E pays only seven food and seven water")
	await key(KEY_E)
	check(game.bag.stock==before and not watch.camp.usable("locker"),"no second signed payout")
	check(await resume_title() and game.bag.stock==before and not watch.camp.usable("locker")
		and game.looted.has("locker"),"camp autosave and Continue keep both receipts")


func ordinary_locker() -> void:
	var signed_bytes := FileAccess.get_file_as_bytes(SLOT)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game = current_scene.get_node("Game")
	game.saves.slot = LEGACY
	var file := FileAccess.open(LEGACY,FileAccess.WRITE)
	if not check(file!=null and file.store_buffer(FileAccess.get_file_as_bytes("res://tests/legacy_83362f4.json")),
		"stage the old unsigned campaign in a separate test slot"):
		return
	file.close()
	await key(KEY_C)
	if not check(not paused and not game.convoy.active() and game.bag.count("ammo")==24,
		"ordinary title loads the legacy slot"):
		return
	# Place the legacy fixture at its usual interaction test location.
	var locker = game.get_parent().get_node("SupplyLocker")
	game.player.position = Vector3(-10,.003,-16)
	await physics_frame
	face(locker.global_position)
	if not check(game.aim(3.5)==locker and game.reach.focus()=="Loot supply locker","ordinary E prompt on a real hit"):
		return
	var expected: Dictionary = game.bag.stock.duplicate()
	expected.ammo += 12
	expected.metal_scrap += 8
	expected.food += 1
	await key(KEY_E)
	check(game.bag.stock==expected and game.looted.has("locker"),"ordinary E pays 12 ammo, 8 metal and 1 food")
	await key(KEY_E)
	check(game.bag.stock==expected and game.reach.focus()!="Loot supply locker","no second ordinary payout")
	check(FileAccess.get_file_as_bytes(SLOT)==signed_bytes,"ordinary play leaves signed slot untouched")


func run() -> void:
	if not isolated() or FileAccess.file_exists(SLOT) or FileAccess.file_exists(LEGACY):
		print("LOCKER REFUSED needs a fresh isolated profile")
		quit(2)
		return
	await signed_locker()
	if FileAccess.file_exists(SLOT):
		await ordinary_locker()
	print("LOCKER RESULT failed=",failed)
	quit(1 if failed else 0)
