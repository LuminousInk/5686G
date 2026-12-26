extends SceneTree

var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, label: String) -> void:
	if condition:
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)


func right_click(atlas, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	event.position = point
	atlas.handle(event)


func run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	if scene == null:
		print("FAIL scene")
		quit(1)
		return
	var zone := scene.instantiate()
	root.add_child(zone)
	for i in 15:
		await physics_frame

	var game = zone.get_node_or_null("Game")
	if game == null:
		print("FAIL game")
		quit(1)
		return
	var world = game.corridor
	var atlas = world.atlas
	const ID := "paluxy"
	world.set_physics_process(false)
	if not world.sectors.catalog.has(ID) or atlas.size.x <= 0 or atlas.size.y <= 50:
		print("FAIL atlas or sector source unavailable")
		quit(1)
		return

	# Discover using the existing source method; no save files or new world rules.
	var row: Dictionary = world.sectors.catalog[ID]
	world.discover(world.sectors.location(ID,[0,0,0]))
	check(ID in game.progress.beacons,"existing discovered beacon")
	game.yard.defense.active = true
	atlas.toggle()
	atlas.center = Vector2(row.xz[0]-world.position.x,row.xz[1]-world.position.z)
	var point: Vector2 = atlas.marker(ID)
	check(atlas.visible and paused and atlas.nearest_beacon(point)==ID,"actual atlas opened and beacon input located")
	var old_car: Vector3 = game.car.position
	var old_player: Vector3 = game.player.position
	var old_beacons: Array = game.progress.beacons.duplicate()
	var old_message: String = game.message
	var old_ttl: int = game.ttl

	right_click(atlas,point)
	var blocked: bool = atlas.visible and paused and game.car.position==old_car and game.player.position==old_player
	blocked = blocked and game.progress.beacons==old_beacons and game.message==old_message and game.ttl==old_ttl
	blocked = blocked and atlas.selected.size()==2 and atlas.selected[0]==row.title and atlas.selected[1]=="Travel locked · ongoing defense"
	check(blocked,"blocked actual click keeps map paused, state unchanged, inline reason")
	# Stop here if a baseline/regression closes the map; never move from a failed state.
	if not blocked:
		quit(1)
		return

	game.yard.defense.active = false
	var target: Vector3 = world.sectors.location(ID,row.vehicle_spawn)
	if world.sectors.loaded.has(ID):
		target = world.sectors.loaded[ID].get_node("VehicleSpawn").global_position
	check(world.travel_block_reason(ID).is_empty(),"existing travel authority allows beacon")
	right_click(atlas,point)
	check(not atlas.visible and not paused and game.car.position.distance_to(target)<.01 and game.message==row.title,
		"allowed actual click follows original travel path and closes atlas")

	print("RESULT atlas_travel_ui failed=",failed)
	quit(1 if failed>0 else 0)
