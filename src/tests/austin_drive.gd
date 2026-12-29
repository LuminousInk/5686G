extends SceneTree

# Run standalone at --fixed-fps 60 with an isolated ROUNDHOUSE_TEST_SAVE.
# Pass -- --owner to require both private packs even on a fresh checkout.
const City = preload("res://world/south/austin_stock.gd")
const Crossing = preload("res://world/south/crossing_stock.gd")
const START := Vector3(8.,-11.56,3495.)
const FINISH := 3380.
var car
var hull: int
var bumps := 0
var ticks := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var folder := OS.get_environment("LONESTAR_MODELS")
	var available := not folder.is_empty() and FileAccess.file_exists(folder.path_join(City.PACK))
	for id: String in Crossing.FILES:
		available = available and FileAccess.file_exists(folder.path_join("LoneStarCrossing").path_join(id+".glb"))
	if not available and "--owner" not in OS.get_cmdline_user_args():
		print("SKIP Austin drive | requires LoneStarCities.pck and LoneStarCrossing under LONESTAR_MODELS")
		quit()
		return
	if not available:
		printerr("FAIL Austin drive | missing private city or crossing pack")
		quit(1)
		return
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	var game = zone.get_node("Game")
	var world = game.corridor
	car = game.car
	for child in game.player.get_children():
		if child.get_script()==preload("res://gameplay/player_input.gd"):
			child.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12:
		await physics_frame
	var base := ProjectSettings.globalize_path("res://")
	var loader = load(base.path_join("../tools/capture_load.gd").simplify_path())
	world.refresh(START)
	if not loader.settle(world) or not world.sectors.loaded.has("capitol"):
		fail("Capitol did not load")
		return
	if not world.relief.crossing or not world.sectors.loaded.capitol.has_node("Congress"):
		fail("Missing Congress or its bridge")
		return
	# The only set-down is on the south landing. Keep live terrain streaming
	# and suspension active for the drive uphill and the return in reverse.
	car.position = START
	car.rotation = Vector3(0,PI,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	game.player.position = START+Vector3.RIGHT*1.66
	if not car.enter_vehicle():
		fail("Could not board truck")
		return
	world.terrain.collision_target = car
	car.crashed.connect(contact)
	car.drive(Vector2.ZERO,true)
	hull = car.hp
	for i in 55:
		await physics_frame
	if not await drive(1.,FINISH,8.) or not await drive(-1.,START.z,5.5):
		fail("Crossing")
		return
	if not car.exit_vehicle():
		fail("Door obstructed at landing")
		return
	print("PASS Austin drive | four bridge sections each way, dismounted at ",game.player.position," hull=",car.hp," ticks=",ticks)
	await process_frame
	quit()


func contact(severity: float, _way: Vector3, struck: Node) -> void:
	bumps += 1
	print("Truck impact ",struck.get_path() if struck else ""," severity ",severity," position ",car.position)


func fail(reason: String) -> void:
	printerr("FAIL Austin drive | ",reason," at ",car.position," pace ",car.pace()," hull ",car.hp," bumps ",bumps)
	quit(1)


func drive(direction: float, destination: float, speed: float) -> bool:
	var touched := {}
	var drift := 0.
	var peak := 0.
	var brakes := false
	var stop := false
	for i in 2600:
		var p: Vector3 = car.position
		var remaining := (p.z-destination)*direction
		var pace: float = car.pace()*direction
		var target := minf(speed,sqrt(maxf(0.,remaining*7.2)))
		var pedal := clampf((target-pace)*.44,-.71,.65)
		# Follow the centreline with the same steering response as Temple.
		var delta := Vector2(START.x-p.x,-direction*5.8)
		var axis := Vector2(car.global_basis.x.x,car.global_basis.x.z)
		var ask := atan(3.35*2.*delta.dot(axis)/delta.length_squared())/.6
		var steer := signf(ask)*pow(absf(ask),1./1.35)
		if remaining<2.1:
			brakes = true
		if brakes:
			if pace<=1.:
				stop = true
			pedal = 0. if stop else -.77
		car.drive(Vector2(steer,pedal*direction),stop)
		await physics_frame
		ticks += 1
		drift = maxf(drift,absf(car.position.x-START.x))
		peak = maxf(peak,pace)
		var supported := false
		for wheel in car.wheels:
			if wheel.grounded:
				supported = true
				var body = wheel.ground
				if body is Node and body.get_meta("module","") in ["end_north","end_south","span"]:
					touched[body] = true
		if not supported or car.hp!=hull or bumps or drift>1.7 or car.global_basis.y.y<.8 or not car.driving:
			printerr("Lost clearance or support | grounded=",supported," lane error=",drift)
			return false
		if stop and car.linear_velocity.length()<.21:
			print("Stop ",car.position," peak m/s=",peak," lane error=",drift," sections=",touched.size())
			return absf(car.position.z-destination)<=2. and touched.size()==4
	return false
