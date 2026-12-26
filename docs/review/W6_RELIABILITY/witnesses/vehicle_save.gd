extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame
	var game = zone.get_node("Game")
	var saves = game.saves
	saves.slot = OS.get_cmdline_user_args()[0]
	var valid_write: bool = saves.save_game()
	var before: String = FileAccess.get_sha256(saves.slot)
	var car = game.car
	car.freeze = true
	var origin: Vector3 = game.corridor.position
	var at: Vector3 = car.position
	at.y = game.corridor.relief.grade(at.x-origin.x,at.z-origin.z)-51.0
	car.position = at
	var doc: Dictionary = saves.snapshot()
	var encoded := JSON.stringify(doc)
	var decoded: Dictionary = SaveManager.decode(encoded)
	var decoder_accepts: bool = not decoded.is_empty()
	var bay_rejects: bool = not game.car.bay.valid(doc.runtime.vehicle,game.progress)
	var invalid_write: bool = saves.save_game()
	var after: String = FileAccess.get_sha256(saves.slot)
	var changed: bool = before!=after
	var load_result: bool = saves.load_game()
	var results := {"valid_write":valid_write,"relative_vehicle_y":doc.runtime.vehicle.pose[1],"decoder_accepts":decoder_accepts,"bay_rejects":bay_rejects,"invalid_write":invalid_write,"slot_overwritten":changed,"load_result":load_result}
	print("SAVE_WITNESS ",JSON.stringify(results))
	quit(0 if valid_write and decoder_accepts and bay_rejects else 2)
