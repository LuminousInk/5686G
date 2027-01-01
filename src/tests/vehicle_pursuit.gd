extends SceneTree

# Focused replay of the highway save/restore and the road tests through minute().
# Run with --headless --fixed-fps 60 in an isolated XDG_DATA_HOME. The optional
# PURSUIT_SEED selects a replay, or "random" leaves the engine RNG untouched.
const Road = preload("res://tests/road_checks.gd")
var car
var game
var errors := 0
var frame := -1
var previous_speed := 0.
var replay := "3"


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ",message)
	if not ok:
		errors += 1


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or Front.wanted() or OwnerFleetAssets.enabled():
		printerr("Use an isolated headless stock profile without the live input handler.")
		quit(2)
		return
	if OS.has_environment("PURSUIT_SEED"):
		replay = OS.get_environment("PURSUIT_SEED")
	if replay!="random" and not replay.is_valid_int():
		printerr("PURSUIT_SEED must be an integer or random.")
		quit(2)
		return
	var scene: PackedScene = load("res://main.tscn")
	var initial := scene.instantiate()
	root.add_child(initial)
	await Road.ticks(initial,15)
	game = initial.get_node("Game")
	game.people.armed = false
	var truck = game.car
	game.player.position = truck.position+Vector3(1.6,.003,0)
	check(truck.bay.transfer("wood_scrap",1) and truck.install_vehicle_mod("roof_mount","heavy_mg"),"highway equipment")
	await preload("res://tests/highway_drive.gd").run(game,check)
	var checkpoint := JSON.stringify(game.saves.snapshot(),"",true,true)
	var saved: Dictionary = SaveManager.decode(checkpoint)
	var driving: bool = truck.driving
	initial.queue_free()
	await process_frame
	await process_frame
	# Use the same restore and comparison as reconciled_travel.gd, skipping
	# the unrelated sector tours, combat trials and campaign setup.
	var trial := scene.instantiate()
	root.add_child(trial)
	await Road.ticks(trial,15)
	game = trial.get_node("Game")
	game.people.armed = false
	car = game.car
	var ok: bool = not saved.is_empty() and game.saves.restore(checkpoint)
	if ok:
		var actual: Dictionary = SaveManager.decode(JSON.stringify(game.saves.snapshot(),"",true,true))
		ok = not actual.is_empty() and actual.runtime.progress==saved.runtime.progress \
			and actual.runtime.sector_deltas==saved.runtime.sector_deltas \
			and actual.player.inventory==saved.player.inventory and actual.runtime.vehicle==saved.runtime.vehicle
	if ok and driving and not car.driving:
		game.player.position = car.position+Vector3(1.6,.003,0)
		ok = car.enter_vehicle()
	check(ok and driving and car.driving,"reconciled highway checkpoint restored")
	if errors:
		quit(1)
		return
	game.hp = game.progress.max_hp()
	if replay!="random":
		seed(int(replay))
	Road.hurry(true)
	await Road.boosting(game,check)
	await Road.weapons(game,check)
	await Road.ramming(game,check)
	await Road.chase(game,check)
	if replay!="random":
		seed(int(replay))
	print("Pursuit seed=",replay," initial wedged=",car.get_meta("wedged",0))
	car.body_entered.connect(contact)
	physics_frame.connect(observe)
	await Road.minute(game,check)
	physics_frame.disconnect(observe)
	car.body_entered.disconnect(contact)
	Road.hurry(false)
	quit(1 if errors else 0)


func contact(body: Node) -> void:
	if frame>30:
		print("Contact at frame ",frame," with ",body.get_path()," at ",car.position," pace=",car.pace())


func observe() -> void:
	frame += 1
	var speed: float = car.pace()
	var drop := previous_speed-speed
	previous_speed = speed
	var wedged: int = car.get_meta("wedged",0)
	# Include the last pursuit step after the 30 settling ticks.
	if frame%60 and drop<=3 and wedged not in [-1,-60] and frame!=3629:
		return
	var world = game.corridor
	var north: float = world.position.z-car.position.z
	var center: Vector3 = world.position+world.roads[0].at_north(north)
	var contacts := []
	for wheel: TruckWheel in car.wheels:
		contacts.append(str(wheel.ground.name) if wheel.grounded and is_instance_valid(wheel.ground) else "-")
	var modes := []
	for foe in game.targets:
		if is_instance_valid(foe) and foe is RoadCar:
			modes.append(foe.mind.mode)
	print("Frame ",frame," north=",north," offset=",car.position-center," pace=",speed," axis=",car.axis,
		" gear=",car.engine.gear," wedged=",wedged," wheels=",contacts,
		" cell=",world.cell," chunks=",world.chunks.keys()," modes=",modes)
