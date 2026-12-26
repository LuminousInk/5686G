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


func mouse(controls, button: MouseButton, down: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = point
	controls._unhandled_input(event)


func key(controls, code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	controls._unhandled_input(event)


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
	var controls
	for child in game.player.get_children():
		if child.get_script() and child.get_script().resource_path=="res://gameplay/player_input.gd":
			controls = child
	if not controls:
		controls = preload("res://gameplay/player_input.gd").new()
		game.player.add_child(controls)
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
	key(controls,KEY_N)
	atlas.center = Vector2(row.xz[0]-world.position.x,row.xz[1]-world.position.z)
	var point: Vector2 = atlas.marker(ID)
	check(atlas.visible and paused and atlas.nearest_beacon(point)==ID,"routed N opens actual atlas and beacon input is located")
	check(game.hud.screen.current().is_empty(),"atlas does not expose terminal pause controls")
	mouse(controls,MOUSE_BUTTON_LEFT,true,point)
	check(atlas.drag,"left press follows atlas handler")
	mouse(controls,MOUSE_BUTTON_LEFT,false,point)
	check(not atlas.drag,"left release follows atlas handler")
	var old_car: Vector3 = game.car.position
	var old_player: Vector3 = game.player.position
	var old_beacons: Array = game.progress.beacons.duplicate()
	var old_message: String = game.message
	var old_ttl: int = game.ttl

	mouse(controls,MOUSE_BUTTON_RIGHT,true,point)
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
	mouse(controls,MOUSE_BUTTON_RIGHT,true,point)
	check(not atlas.visible and not paused and game.car.position.distance_to(target)<.01 and game.message==row.title,
		"allowed actual click follows original travel path and closes atlas")

	print("RESULT merged_atlas_controls failed=",failed)
	quit(1 if failed>0 else 0)
