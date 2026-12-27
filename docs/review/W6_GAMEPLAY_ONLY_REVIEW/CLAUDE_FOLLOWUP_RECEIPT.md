# Claude follow-up: slope placement and safe save preflight

Review transport only; base owner `6ea819b7fe0e7c0cfcb3e39a3355df9a354267c0`, PR #28 prior head `4f7d4e29dfc52ceaa531e6e5440b60250891d7f9`. Apply all previously documented PR28 patch stages (including W6_PROSPECTIVE_CAR_RESTORE.patch) and independent PR25 as already tested; then apply W6_CLAUDE_FOLLOWUP_FIXES.patch. This incremental patch changes exactly three scripts, no binaries, no generated models, no owner pushes.

Godot 4.6 stable official 89cea1439: both actual targeted witnesses and full 165/165 native suite passed. Schema 42/42, UV 14/14, archive budget 10/10, strict RPG/save pass. A normal saved pose is restored; invalid car overlap rejects prewrite and preserves prior exact bytes. Mart uphill old box intersected actual Terrain3D; adjusted placement hit the same real support, debited exactly one item, encoded/spawned exact position, and normal aim pickup recovered it; real car obstruction refused without state mutation. No new screenshot/render claim. Persistence 299 lines; settlement 261; drop placement 55.

Patch SHA256 `f901f53d067d1ccaf16ee97af62ded6bb3a2535338ef72f5d0c843e1e0a364ea`.

## Receipts
- `prewrite-native.log`: SHA256 `a12fadd47eb747b3265b7d4c360847d5095c8df9f67c84e5033e57f938bbb7c4`
- `slope-native.log`: SHA256 `16f9d65f746bf2e93ce1c538dcf733c66324ac60e866c53a741cb9f843ee381a`
- `native-suite.log`: SHA256 `4cc0b625d4ab202e8d62e44d8f74b489f5777e3df8ad6eb4b8f735f86082908b`
- `validate.log`: SHA256 `851645cca0372003519129c9b82cd185e2914a325e3f3b2bcd28492f758807a8`
- `uv.log`: SHA256 `9dd3568f014480c6d999d08d360b149307468d59899c6ed6e67101f474523551`
- `archive-budget.log`: SHA256 `746131dff0b51bb24bbee0ce6928b39d4706fc0e30dc260dfdcb57c80eda6712`
- `strict-save.log`: SHA256 `c4a305762fd3b8d4b1c4565277af0d6e08d9e2bdd9d3acfe1326155c62c1f026`

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

CAR_PREWRITE_BAD restore=false save=false prior_bytes_intact=true current=(12.0, 0.62, 6.0)
CAR_PREWRITE_GOOD reload=true restored_pose_piece=true
CAR_PREWRITE_PASS same encoded ordinary wall overlap rejected on write and load; previous exact bytes preserved; valid prior F9 and subsequent F5/F9 pass
```

```text
Godot Engine v4.6.stable.official.89cea1439 - https://godotengine.org

REAL UPHILL mart stand=(-21.0, 26.37278, 2721.0) old=(-21.0, 26.37278, 2719.8) snapped=(-21.0, 26.5746, 2719.8) yaw=0.0 receipt={ "stand_y": 26.3427791595459, "stand_normal": "(0.05741, 0.983618, 0.170877)", "candidate_ground_y": 26.5266666412354, "candidate_normal": "(0.058192, 0.997018, 0.050684)", "floor_rid": "RID(4690104287275)", "target_ground_rid": "RID(4690104287275)", "old_overlap_count": 2 }
PASS real Terrain3D uphill old reject/new accept, exact delta/debit/spawn/codec, actual aim recovery, real car block atomic
```

## Reproduction
Copy the following two witness scripts to src/tests only in the scratch checkout; they are diagnostic witnesses, not additional permanent game test gates. Run pinned Godot 4.6 with fresh XDG directories and disposable save; then the existing native run_all.gd and validation commands.

### car_prewrite_probe.gd
```gdscript
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func hold(reason: String) -> void:
	print("CAR_PREWRITE_FIXTURE_HOLD ",reason)
	quit(8)

func run() -> void:
	var scene := load("res://main.tscn") as PackedScene
	var zone := scene.instantiate()
	root.add_child(zone)
	await ticks(15)
	var game = zone.get_node("Game")
	var yard = game.yard
	var car = game.car
	var saves = game.saves
	var point := Vector3(12,0,6)
	game.player.position = Vector3(14,.003,5)
	game.player.set_physics_process(false)
	car.freeze = true
	car.position = Vector3(13,.62,15)
	car.rotation = Vector3.ZERO
	car.force_update_transform()
	await ticks(3)
	if not yard.place("corrugated_wall",point):
		hold("real wall placement")
		return
	await ticks(2)
	saves.slot = "user://car-prewrite-overlap-disposable.json"
	if not saves.save_game():
		hold("initial valid actual save")
		return
	var before := FileAccess.get_file_as_string(saves.slot)
	var good := SaveManager.decode(before)
	var saved_car: Vector3 = car.position
	if good.is_empty() or not yard.saved_car_clear(good.runtime.vehicle,good.buildings,true):
		hold("canonical saved pose must pass prospective geometry")
		return
	# A deterministic current-body collision fixture, not a claim of natural physics frequency.
	car.position = point+Vector3.UP*.62
	car.force_update_transform()
	await ticks(3)
	var at: Vector3 = car.position
	var bad := SaveManager.decode(JSON.stringify(saves.snapshot(),"",true,true))
	if bad.is_empty() or not car.bay.valid(bad.runtime.vehicle,game.progress) or yard.saved_car_clear(bad.runtime.vehicle,bad.buildings,true):
		hold("fixture not a valid encoded pose rejected solely by prospective ordinary wall overlap")
		return
	var invalid_snapshot := JSON.stringify(saves.snapshot(),"",true,true)
	# Existing restore validation must also deny this same encoded invalid state atomically.
	var invalid_restore: bool = saves.restore(invalid_snapshot)
	var invalid_write: bool = saves.save_game()
	var unchanged: bool = not invalid_restore and not invalid_write and car.position==at and yard.placed.has(point) and FileAccess.get_file_as_string(saves.slot)==before and not FileAccess.file_exists(saves.slot+".tmp")
	print("CAR_PREWRITE_BAD restore=",invalid_restore," save=",invalid_write," prior_bytes_intact=",unchanged," current=",at)
	if not unchanged:
		hold("overlap overwrote checkpoint or altered live state")
		return
	# Existing legitimate prior file must still restore despite the current transient car/structure overlap.
	var loaded: bool = saves.load_game()
	var live_ok: bool = loaded and car.position.distance_to(saved_car)<.003 and yard.placed.has(point) and yard.placed[point].get_meta("piece")=="corrugated_wall"
	print("CAR_PREWRITE_GOOD reload=",loaded," restored_pose_piece=",live_ok)
	if not live_ok or FileAccess.get_file_as_string(saves.slot)!=before:
		hold("valid prior checkpoint did not restore")
		return
	await ticks(3)
	if not saves.save_game() or not saves.load_game():
		hold("valid save/load control rejected")
		return
	print("CAR_PREWRITE_PASS same encoded ordinary wall overlap rejected on write and load; previous exact bytes preserved; valid prior F9 and subsequent F5/F9 pass")
	quit(0)
```

### r076_slope_snap_witness.gd
```gdscript
extends SceneTree

const Drop = preload("res://world/drop_placement.gd")
var game
var world
var player: FPSController
var excluded: Array[RID]


func _initialize() -> void:
	run.call_deferred()


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func terrain_hit(hit: Dictionary) -> bool:
	if hit.is_empty() or not is_instance_valid(world.terrain):
		return false
	return hit.get("collider")==world.terrain or hit.rid==world.terrain.collision.get_rid()


func old_hits(at: Vector3) -> Array:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Drop.SIZE
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*(Drop.SIZE.y*.5+.025))
	query.collision_mask = 1
	query.exclude = excluded
	return game.get_world_3d().direct_space_state.intersect_shape(query,8)


func aim_at(at: Vector3) -> void:
	var delta: Vector3 = at-player.camera.global_position
	player.rotation.y = atan2(-delta.x,-delta.z)
	player.camera.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())
	player.force_update_transform()
	player.camera.force_update_transform()


func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	await ticks(15)
	game = zone.get_node("Game")
	world = game.corridor
	player = game.player
	excluded = [player.get_rid()]
	game.set_physics_process(false)
	player.set_physics_process(false)
	world.set_physics_process(false)
	game.car.freeze = true
	game.car.set_physics_process(false)
	game.yard.select(-1)
	game.modal = ""
	var found := false
	var sector := ""
	var base := Vector3.ZERO
	var target := Vector3.ZERO
	var old := Vector3.ZERO
	var direction := 0.
	var terrain_receipt := {}
	# Search bounded, source-authored sector vicinity using actual Jolt Terrain3D ray floors.
	# No fabricated plane or synthetic terrain. These are probes, not claimed terrain observations.
	for id in ["mart","belton","paluxy","carswell","gruene"]:
		var seed: Vector3 = world.sectors.location(id,[0,0,0])
		player.position = seed+Vector3.UP*2.
		player.force_update_transform()
		player.camera.force_update_transform()
		world.refresh(player.position)
		for i in 180:
			await process_frame
			if world.sectors.loaded.has(id) and not world.sectors.building.has(id):
				break
		if not world.sectors.loaded.has(id) or world.sectors.building.has(id):
			continue
		await ticks(3)
		for offset in [Vector3(100,0,100),Vector3(-100,0,100),Vector3(100,0,-100),Vector3(-100,0,-100),Vector3(180,0,0),Vector3(-180,0,0)]:
			var sample: Vector3 = world.sectors.location(id,[offset.x,0,offset.z])
			player.position = sample+Vector3.UP*2.
			player.force_update_transform()
			player.camera.force_update_transform()
			world.refresh(player.position)
			await ticks(3)
			var floor: Dictionary = game.ray(sample+Vector3.UP*3.,sample-Vector3.UP*3.,excluded)
			if not terrain_hit(floor) or floor.normal.y<cos(player.floor_max_angle):
				continue
			player.position = floor.position+Vector3.UP*.03
			player.force_update_transform()
			player.camera.force_update_transform()
			await ticks(2)
			for degrees in range(0,360,15):
				player.rotation.y = deg_to_rad(degrees)
				player.camera.rotation.x = 0
				player.force_update_transform()
				player.camera.force_update_transform()
				var point: Vector3 = player.position-player.global_basis.z*1.2
				var ground: Dictionary = game.ray(point+Vector3.UP*.375,point-Vector3.UP*.375,excluded)
				if not terrain_hit(ground) or ground.position.y<=floor.position.y+.03:
					continue
				var previous := old_hits(point)
				var terrain_block := false
				for item in previous:
					if terrain_hit(item):
						terrain_block = true
				if not terrain_block:
					continue
				var snapped: Variant = Drop.snap(game,point)
				if snapped==null or not Drop.can_place(game,snapped):
					continue
				if game.saves.nearest(player.position)!=id:
					continue
				base = player.position
				target = snapped
				old = point
				direction = player.rotation.y
				sector = id
				terrain_receipt = {"stand_y":floor.position.y,"stand_normal":str(floor.normal),"candidate_ground_y":ground.position.y,"candidate_normal":str(ground.normal),"floor_rid":str(floor.rid),"target_ground_rid":str(ground.rid),"old_overlap_count":previous.size()}
				found = true
				break
			if found: break
		if found: break
	if not found:
		print("HOLD: no real uphill old-collision/new-clear sample found")
		quit(1)
		return
	print("REAL UPHILL ",sector," stand=",base," old=",old," snapped=",target," yaw=",direction," receipt=",terrain_receipt)
	var count: int = game.bag.count("food")
	var before: Dictionary = game.saves.deltas.changes()
	if count<1 or not game.saves.drop("food") or game.bag.count("food")!=count-1:
		print("FAIL actual debit/drop")
		quit(1)
		return
	var rows: Dictionary = game.saves.deltas.changes()
	var keys: Array = rows.get(sector,{}).keys().filter(func(k): return not before.get(sector,{}).has(k))
	if keys.size()!=1:
		print("FAIL exactly one new drop delta ",keys)
		quit(1)
		return
	var key: String = keys[0]
	var row: Dictionary = rows[sector][key]
	var host: Node3D = world.sectors.loaded[sector]
	var local: Vector3 = host.to_local(target)
	var part: Node3D
	for child in host.get_children():
		if child.get_meta("instance_id","")==key:
			part = child
	if row.kind!="drop" or row.resource!="food" or Vector3(row.pos[0],row.pos[1],row.pos[2]).distance_to(local)>.0001 or not is_instance_valid(part) or part.global_position.distance_to(target)>.0001 or not part.has_meta("dropped"):
		print("FAIL exact persisted and instantiated center ",row)
		quit(1)
		return
	var doc := SaveManager.decode(JSON.stringify(game.saves.snapshot(),"",true,true))
	if doc.is_empty() or doc.runtime.sector_deltas[sector][key]!=JSON.parse_string(JSON.stringify(row,"",true,true)):
		print("FAIL native codec drop row")
		quit(1)
		return
	await ticks(2)
	aim_at(target+Vector3.UP*Drop.SIZE.y*.5)
	if game.aim(3.5)!=part or not game.interact() or game.bag.count("food")!=count or game.saves.deltas.changes()!=before:
		print("FAIL ordinary ray interaction recovery ",game.focus())
		quit(1)
		return
	await ticks(2)
	# Actual car collision negative control. Chassis width 1.85, length 3.8,
	# yaw perpendicular to player puts near side .875m away from standing capsule.
	player.rotation.y = direction
	player.camera.rotation.x = 0
	player.force_update_transform()
	player.camera.force_update_transform()
	var forward: Vector3 = -player.global_basis.z
	game.car.global_transform = Transform3D(Basis(Vector3.UP,direction+PI*.5),base+forward*1.8+Vector3.UP*(target.y-base.y+.12))
	game.car.force_update_transform()
	await ticks(3)
	var car_hits := old_hits(target)
	var actual_car_overlap := false
	for item in car_hits:
		if item.get("collider")==game.car:
			actual_car_overlap = true
	if not actual_car_overlap or game.saves.drop("food") or game.bag.count("food")!=count or game.saves.deltas.changes()!=before:
		print("FAIL car obstruction control; actual overlap=",actual_car_overlap)
		quit(1)
		return
	print("PASS real Terrain3D uphill old reject/new accept, exact delta/debit/spawn/codec, actual aim recovery, real car block atomic")
	quit(0)
```

