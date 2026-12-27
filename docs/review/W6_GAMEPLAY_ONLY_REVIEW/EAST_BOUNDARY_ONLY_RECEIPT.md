# East boundary correction: actual player and buggy proof

Review-only incremental patch for exact PR28 previously published follow-up 9cd10a59; base owner 6ea819b7 unchanged. Apply AFTER W6_CLAUDE_FOLLOWUP_FIXES.patch and earlier documented stages including independent PR25. Changes one line in src/world/corridor.gd; only east wall center moves from x2540 to x2500. West remains x-2460, ends unchanged, no save/schema expansion.

Source envelope audit: 9 road arrays / 185 authored controls, largest east coordinate 2420 and conservative road ribbon bound x2428. 341 map labels max x2482, 58 POIs max x2420. 21 sector centers, 21 vehicle spawns and 504 authored object anchors all inside the new east boundary; furthest object conservative oriented fallback extent x2401.375. Incidental procedural decoration may exist beyond the playable edge; not a gameplay anchor.

Pinned Godot 4.6.stable.official.89cea1439; isolated stacked owner + PR25 + PR28 + three corrections. Actual east/west physical collision faces and persistent save authority tested for both real walking and actual driven buggy (safe normal exit). Full native 165/165, 42 schema, 14 UV, 10 archive checks, strict RPG/save PASS. Native logs clean for existing suite. No owner branch or binary changes.

## Exact SHA256 receipts
- `W6_EAST_BOUNDARY_ONLY.patch`: `68c1a566b16d0d451e019d34485428767fdeb27f85173320b352cacda36210a6`
- `east-native.log`: `46c056a3c334db470f79d09f2771311ee30d21fc7fbd5c7e2562c230be82ce64`
- `native-suite.log`: `71d49a0deac39f3a48e74a4b8338cd9227edbf68e4950d0cf9e40ab7e15c5c20`
- `validate.log`: `851645cca0372003519129c9b82cd185e2914a325e3f3b2bcd28492f758807a8`
- `uv.log`: `9dd3568f014480c6d999d08d360b149307468d59899c6ed6e67101f474523551`
- `archive-budget.log`: `746131dff0b51bb24bbee0ce6928b39d4706fc0e30dc260dfdcb57c80eda6712`
- `strict-save.log`: `c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026`

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

EAST_WALL_SHAPE 0 face=-2459.5
EAST_WALL_SHAPE 1 face=2499.5
EAST_WALL_FPS_PASS x=2499.17895507812 continuous pushing plateau=0.0 grounded=true save=true
EAST_WALL_BUGGY_PASS x=2497.30310058594 continued-drive plateau=0.0 safe exit=true save=true
EAST_WALL_NATIVE_PASS east only changed, actual FPS and buggy stopped in canonical save range
```

## Reproduction witness
Copy to src/tests/east_boundary_only_probe.gd only in a scratch checkout. Run pinned Godot 4.6 with new XDG dirs and disposable save; existing run_all.gd provides lean full regression.
```gdscript
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func hold(reason: String) -> void:
	print("EAST_WALL_FIXTURE_HOLD ",reason)
	quit(8)

func ground(game, w, x: float, z: float) -> Dictionary:
	var h: float = w.relief.grade(x,z)
	var at: Vector3 = w.position+Vector3(x,h,z)
	return game.ray(at+Vector3.UP*36,at-Vector3.UP*36,[game.player.get_rid(),game.car.get_rid()])

func support_strip(game,w,z: float) -> bool:
	for x in range(2482,2500,2):
		for zz in [z-2.2,z,z+2.2]:
			var hit: Dictionary = ground(game,w,x,zz)
			if hit.is_empty() or not hit.collider is Terrain3D or hit.normal.y<.92:
				return false
	return true

func run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var zone := scene.instantiate()
	root.add_child(zone)
	await ticks(15)
	var game = zone.get_node("Game")
	var w = game.corridor
	var p: FPSController = game.player
	var car = game.car
	var saves = game.saves
	var origin: Vector3 = w.position
	if w.plan.width!=5000 or car.driving or game.yard.defense.active:
		hold("unexpected initial state")
		return
	# Stage initial fixture only; both wall approaches below are real controller motion.
	p.set_physics_process(false)
	p.position = origin+Vector3(2490,w.relief.grade(2490,-3500)+1,-3500)
	p.force_update_transform()
	await ticks(10)
	if not w.active or not w.terrain is Terrain3D:
		hold("terrain not active")
		return
	var z := INF
	for candidate in [-3500.,-3400.,-3600.]:
		if support_strip(game,w,candidate):
			z = candidate
			break
	if not is_finite(z):
		hold("no actual supported low-slope actor/buggy strip")
		return
	for i in 2:
		var wall := w.edges.get_child(i) as CollisionShape3D
		var expected := -2460. if i==0 else 2500.
		if wall==null or not wall.shape is BoxShape3D or absf(wall.global_position.x-origin.x-expected)>.01 or wall.shape.size!=Vector3(1,480,14960):
			hold("wall shape/location mismatch "+str(i))
			return
		var at := Vector3(wall.global_position.x,wall.global_position.y+200,origin.z+z)
		var side := -1. if i==0 else 1.
		var hit: Dictionary = game.ray(at-Vector3.RIGHT*side*3,at+Vector3.RIGHT*side*3,[p.get_rid(),car.get_rid()])
		if hit.is_empty() or hit.collider!=w.edges or absf(hit.position.x-origin.x-(expected-.5*side))>.02:
			hold("wall actual collision ray mismatch "+str(i))
			return
		print("EAST_WALL_SHAPE ",i," face=",hit.position.x-origin.x)
	saves.slot = "user://east-wall-disposable-v1.json"
	var floor_hit: Dictionary = ground(game,w,2490,z)
	p.position = floor_hit.position+Vector3.UP*.04
	p.rotation = Vector3.ZERO
	p.camera.rotation = Vector3.ZERO
	p.force_update_transform()
	p.set_physics_process(true)
	await ticks(20)
	if not p.is_on_floor() or not saves.save_game():
		hold("inside legitimate F5 baseline")
		return
	p.move(Vector2.RIGHT)
	await ticks(210)
	var first: float = (p.position-origin).x
	await ticks(30)
	var stopped: Vector3 = p.position-origin
	p.move(Vector2.ZERO)
	await ticks(6)
	var stopped_again: Vector3 = p.position-origin
	if first<2498.4 or stopped.x>2499.5 or absf(stopped.x-first)>.08 or absf(stopped.z-z)>2 or not p.is_on_floor() or absf(stopped_again.x-stopped.x)>.08:
		hold("actual FPS wall stop not established "+str(stopped))
		return
	var player_save: bool = saves.save_game()
	var doc := SaveManager.decode(FileAccess.get_file_as_string(saves.slot))
	if not player_save or doc.is_empty() or absf(doc.runtime.pose[0]-stopped_again.x)>.001:
		hold("F5 after actor wall stop failed")
		return
	print("EAST_WALL_FPS_PASS x=",stopped_again.x," continuous pushing plateau=",absf(stopped.x-first)," grounded=true save=true")
	# Place the real buggy and player only at supported staging poses, then use actual vehicle forces.
	var vehicle_floor: Dictionary = ground(game,w,2484,z)
	var player_floor: Dictionary = ground(game,w,2484,z+2.2)
	p.set_physics_process(false)
	p.position = player_floor.position+Vector3.UP*.04
	car.freeze = true
	car.position = vehicle_floor.position+Vector3.UP*.65
	car.rotation = Vector3(0,PI/2,0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.force_update_transform()
	p.force_update_transform()
	await ticks(3)
	car.freeze = false
	car.sleeping = false
	await ticks(20)
	var wheels := 0
	for child in car.get_children():
		if child is VehicleWheel3D and child.is_in_contact():
			wheels += 1
	var car_start: Vector3 = car.position-origin
	if wheels<2 or car_start.x>2490 or car_start.x<2480 or not car.enter_vehicle():
		hold("FPS pass; buggy staging contact/entry not established")
		return
	car.drive(Vector2(0,.45))
	for i in 600:
		await physics_frame
		if (car.position-origin).x>=2496.4:
			break
	var approach: Vector3 = car.position-origin
	# Continued live drive must plateau at the wall, then brake before ordinary exit.
	await ticks(60)
	var blocked: Vector3 = car.position-origin
	await ticks(30)
	var blocked_again: Vector3 = car.position-origin
	car.drive(Vector2.ZERO)
	await ticks(75)
	var parked: Vector3 = car.position-origin
	if approach.x<2496.4 or blocked_again.x>2499.5 or absf(blocked_again.x-blocked.x)>.25 or absf(parked.z-z)>4 or car.hp<=0 or car.linear_velocity.length()>3:
		hold("FPS pass; actual buggy wall plateau or safe brake not established "+str(parked))
		return
	if not car.exit_vehicle():
		hold("FPS pass; normal buggy exit unavailable on this terrain")
		return
	await ticks(12)
	if not p.is_on_floor() or car.driving or not saves.save_game():
		hold("FPS pass; grounded buggy park F5 failed")
		return
	var car_doc := SaveManager.decode(FileAccess.get_file_as_string(saves.slot))
	if car_doc.is_empty() or not car.bay.valid(car_doc.runtime.vehicle,game.progress) or absf(car_doc.runtime.vehicle.pose[0])>2500:
		hold("FPS pass; parked buggy save invalid for load")
		return
	print("EAST_WALL_BUGGY_PASS x=",car_doc.runtime.vehicle.pose[0]," continued-drive plateau=",absf(blocked_again.x-blocked.x)," safe exit=true save=true")
	print("EAST_WALL_NATIVE_PASS east only changed, actual FPS and buggy stopped in canonical save range")
	quit(0)
```
