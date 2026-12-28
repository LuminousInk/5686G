extends RefCounted

# The established W6/Garden checks assume the original live highway-drive fixture.
# Claude's road suite wrecks/tows the vehicle and changes progression. Run each
# scenario independently from the same canonical checkpoint, with real restore.
static func ticks(tree:SceneTree,count:int)->void:
	for i in count:
		await tree.physics_frame


static func run(tree:SceneTree,scene:PackedScene,zone:Node,game,check:Callable)->void:
	var checkpoint:=JSON.stringify(game.saves.snapshot(),"",true,true)
	var saved:Dictionary=SaveManager.decode(checkpoint)
	var was_driving:bool=game.car.driving
	var w = game.corridor
	check.call(await preload("res://tests/wayside_trip.gd").run(w),"Waysides | visit all stops, verify ground and clearance, unload")
	preload("res://tests/world_sector.gd").backbone(w,check)
	await preload("res://tests/world_sector.gd").regions(w,check)
	check.call(await preload("res://tests/city_tour.gd").run(w),"City tour | stream four districts, collision, bindings, 70 percent ruins and unload")
	check.call(await preload("res://tests/world_sector.gd").travel(w),"W6 | discover, restore, travel with buggy and encounter a Deathclaw")
	check.call(await preload("res://tests/garden_checks.gd").run(game),"Garden | sector mutations, interior GI, edge CCD and camera precision")
	var trial = scene.instantiate()
	zone.queue_free()
	await tree.process_frame
	tree.root.add_child(trial)
	await ticks(tree,15)
	check.call(await preload("res://tests/garden_checks.gd").gate(trial.get_node("Game")),"Boneyard | place, open, reload and protect the gate passage")
	trial.queue_free()
	await tree.process_frame
	await tree.process_frame
	var wall_trial:=scene.instantiate()
	tree.root.add_child(wall_trial)
	await ticks(tree,15)
	var wall_game=wall_trial.get_node("Game")
	check.call(wall_game.car.hp==160 and wall_game.yard.placed.is_empty(),"W6 | fresh physical wall/vehicle trial")
	check.call(await preload("res://tests/garden_checks.gd").vehicle_occlusion(wall_game),"W6 | solid wall protects buggy from nearby mutant; clear encounter unchanged")
	check.call(await preload("res://tests/feel_checks.gd").run(wall_game),"Gate A2 | tracer, hit marks, flinch, ammo, vehicle readout and settings")
	wall_trial.queue_free()
	await tree.process_frame
	check.call(await preload("res://tests/desktop_trip.gd").run(tree),"A0 | desktop, legacy receipt, travel, rollback and warm streaming")

	# Road tests start from the prior highway fixture, not the altered garden/desktop trial.
	var road_trial:=scene.instantiate()
	tree.root.add_child(road_trial)
	await ticks(tree,15)
	var road_game=road_trial.get_node("Game")
	road_game.people.armed=false
	var ok:bool=not saved.is_empty() and road_game.saves.restore(checkpoint)
	if ok:
		var actual:Dictionary=SaveManager.decode(JSON.stringify(road_game.saves.snapshot(),"",true,true))
		ok=not actual.is_empty() and actual.runtime.progress==saved.runtime.progress \
			and actual.runtime.sector_deltas==saved.runtime.sector_deltas \
			and actual.player.inventory==saved.player.inventory and actual.runtime.vehicle==saved.runtime.vehicle
	if ok and was_driving and not road_game.car.driving:
		road_game.player.position=road_game.car.position+Vector3(1.6,.003,0)
		ok=road_game.car.enter_vehicle()
	check.call(ok and road_game.car.driving==was_driving,"Reconciled road fixture | canonical highway checkpoint restored")
	if ok and road_game.car.driving==was_driving:
		await preload("res://tests/road_checks.gd").run(road_game,check)
	road_trial.queue_free()
	await ticks(tree,3)
	# The original Claude AI suite requires a fresh, unbuilt yard.
	var hostile_trial:=scene.instantiate()
	tree.root.add_child(hostile_trial)
	await ticks(tree,30)
	await preload("res://tests/ai_checks.gd").run(hostile_trial.get_node("Game"),check)
	hostile_trial.queue_free()
	await tree.process_frame

