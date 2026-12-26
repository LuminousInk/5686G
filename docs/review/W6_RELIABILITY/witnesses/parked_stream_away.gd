extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func hold(label: String) -> void:
	print("PARK_SETUP_HOLD ",label)
	quit(2)

func support(game, p: Vector3) -> String:
	var hit: Dictionary = game.ray(p+Vector3.UP*3,p-Vector3.UP*5,[game.car.get_rid(),game.player.get_rid()])
	return String(hit.collider.name) if hit.has("collider") else "MISS"

func lattice(world, p: Vector3) -> Dictionary:
	var grid := p.snapped(Vector3(8,1,8))
	var local: Vector3 = grid-world.position
	var got: float = world.terrain.data.get_height(grid)
	var expected: float = world.relief.ground(local.x,local.z)
	return {"resident":is_finite(got), "matches_grade":is_finite(got) and absf(got-expected)<.002, "height":got if is_finite(got) else null,"expected":expected}

func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await ticks(15)
	var game = scene.get_node("Game")
	var world = game.corridor
	var car = game.car
	var road = world.roads[0]
	var park: Vector3 = world.position+road.at_north(5995.0)
	var far: Vector3 = world.position+road.at_north(12472.0)
	var tile := Vector2i(floori(park.x/2048.0),floori(park.z/2048.0))
	var chunk := floori((world.position.z-park.z)/float(world.plan.chunk))
	game.player.position = car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():
		hold("cannot enter initial vehicle")
		return
	car.position = park+Vector3.UP*.63
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.drive(Vector2.ZERO)
	car.sleeping = false
	await ticks(90)
	if not world.active or not world.chunks.has(chunk) or not world.terrain.tiles.has(tile):
		hold("park support not resident")
		return
	var pre = lattice(world,park)
	var road_pre := support(game,park)
	if not pre.matches_grade or not road_pre.ends_with("Pavement") or car.position.distance_to(park)>3 or not car.exit_vehicle():
		hold("actual park pavement, grade, or exit failed")
		return
	await ticks(12)
	for i in 120:
		if car.linear_velocity.length()<=0.5:
			break
		await physics_frame
	var parked: Vector3 = car.position
	var sleeping_before: bool = car.sleeping
	var parked_v: Vector3 = car.linear_velocity
	if car.driving or parked_v.length()>0.5 or not support(game,park).ends_with("Pavement"):
		print(JSON.stringify({"driving":car.driving,"velocity":str(parked_v),"support":support(game,park),"park":str(park),"parked":str(parked),"sleeping":sleeping_before}))
		hold("vehicle did not settle after real exit")
		return
	game.player.position = far+Vector3.UP*.2
	game.player.velocity = Vector3.ZERO
	game.player.move(Vector2.ZERO)
	await ticks(15)
	var old_tile_gone: bool = not world.terrain.tiles.has(tile)
	var old_chunk_gone: bool = not world.chunks.has(chunk)
	var old_support := support(game,park)
	var far_support := support(game,far)
	var far_grade = lattice(world,far)
	var old_grade = lattice(world,park)
	if not old_tile_gone or not old_chunk_gone or old_support!="MISS" or not far_support.ends_with("Pavement") or not far_grade.matches_grade:
		print(JSON.stringify({"old_chunk_gone":old_chunk_gone,"old_tile_gone":old_tile_gone,"old_support":old_support,"old_grade":old_grade,"far_support":far_support,"far_grade":far_grade}))
		hold("true stream-away support-removal not established")
		return
	await ticks(300)
	var after: Vector3 = car.position
	var drift := after-parked
	var relative_y: float = game.saves.snapshot().runtime.vehicle.pose[1]
	var valid: bool = game.car.bay.valid(game.saves.snapshot().runtime.vehicle,game.progress)
	print(JSON.stringify({"park_road":road_pre,"park_grade":pre,"old_chunk_gone":old_chunk_gone,"old_tile_gone":old_tile_gone,"old_support":old_support,"old_grade":old_grade,"far_support":far_support,"far_grade":far_grade,"parked":str(parked),"after":str(after),"drift":str(drift),"velocity_y":car.linear_velocity.y,"sleep_before":sleeping_before,"sleep_after":car.sleeping,"relative_saved_y":relative_y,"vehicle_restore_valid":valid,"physics_frames_after_stream_away":300}))
	if drift.y < -.25 or not valid:
		print("PARK_PHYSICAL_HOLD: actual offstream drift or invalid restore pose")
		quit(1)
		return
	var owner_frozen: bool = world.parked_stream_frozen and car.freeze
	var stable: bool = drift.length()<=.002 and owner_frozen and valid
	var saved_vehicle: Dictionary = game.saves.snapshot().runtime.vehicle
	var saved := JSON.stringify(game.saves.snapshot(),"",true,true)
	var restored: bool = game.saves.restore(saved)
	await ticks(100)
	var after_restore: Dictionary = game.saves.snapshot().runtime.vehicle
	var parity: bool = saved_vehicle.hp==after_restore.hp and saved_vehicle.trunk==after_restore.trunk and saved_vehicle.mounts==after_restore.mounts
	for i in 6:
		parity = parity and absf(float(saved_vehicle.pose[i])-float(after_restore.pose[i]))<=.003
	var far_frozen: bool = world.parked_stream_frozen and car.freeze and support(game,park)=="MISS"
	game.player.position = park+Vector3(2.15,.1,0)
	game.player.velocity = Vector3.ZERO
	game.player.move(Vector2.ZERO)
	await ticks(90)
	var return_support: bool = support(game,park).ends_with("Pavement") and world.terrain.tiles.has(tile) and world.chunks.has(chunk)
	var thaw: bool = not world.parked_stream_frozen and not car.freeze
	var vertical_ok: bool = absf(car.position.y-parked.y)<=.25 and car.bay.valid(game.saves.snapshot().runtime.vehicle,game.progress)
	var entered: bool = car.enter_vehicle()
	var pre_drive: Vector3 = car.position
	if entered:
		car.drive(Vector2(0,1))
		await ticks(120)
		car.drive(Vector2.ZERO)
	var moved: bool = car.position.distance_to(pre_drive)>1.0
	var drive_valid: bool = car.bay.valid(game.saves.snapshot().runtime.vehicle,game.progress)
	print("PARK_EXTENDED ",JSON.stringify({"stable":stable,"restored":restored,"parity":parity,"far_frozen":far_frozen,"return_support":return_support,"thaw":thaw,"vertical_ok":vertical_ok,"entered":entered,"moved":moved,"drive_valid":drive_valid}))
	quit(0 if stable and restored and parity and far_frozen and return_support and thaw and vertical_ok and entered and moved and drive_valid else 3)
