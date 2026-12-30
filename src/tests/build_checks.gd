extends RefCounted

# A two-storey hut from empty ground: snapped, walked, wired, edited, attacked, saved and loaded.
const BASE := Vector3(-4,0,-27)
# Tops of the ground floor, the walls on it and the storey above.
const DECK := .18
const HEAD := DECK+2.6


static func look_at(p: FPSController, point: Vector3) -> void:
	var way := point-(p.position+Vector3.UP*1.65)
	p.rotation.y = atan2(-way.x,-way.z)
	p.camera.rotation.x = atan2(way.y,Vector2(way.x,way.z).length())


static func walk(game, to: Vector3, limit := 240) -> void:
	var p: FPSController = game.player
	for i in limit:
		var way := to-p.position
		way.y = 0
		if way.length()<.12:
			break
		p.rotation.y = 0
		p.move(Vector2(way.x,way.z).normalized())
		await game.get_tree().physics_frame
	p.move(Vector2.ZERO)


static func press(game, code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game.yard.hand.input(event)


static func run(game, check: Callable) -> void:
	var yard = game.yard
	var hand = yard.hand
	var p: FPSController = game.player
	var tree: SceneTree = game.get_tree()
	var began: Dictionary = game.saves.snapshot()
	game.bag.capacity = 5000
	game.bag.exchange({"metal_scrap":400,"wood_scrap":60,"rubber":10,"circuitry":10})
	yard.clear()
	yard.edit.stock.clear()
	p.position = BASE+Vector3(0,.003,4)
	await tree.physics_frame

	# Snapping: the second floor finds the first one's edge, holds on through a small swing and lets go in free mode.
	var ok: bool = yard.place("floor",BASE)
	yard.select(yard.IDS.find("floor"))
	hand.turn = 0.0
	look_at(p,BASE+Vector3(1.7,0,.2))
	yard.preview()
	ok = ok and hand.snapped and hand.at==BASE+Vector3(2,0,0) and hand.problem.is_empty()
	var steady := true
	for i in 12:
		look_at(p,BASE+Vector3(1.2+(i%2)*.25,0,.9))
		hand.solve()
		steady = steady and hand.at==BASE+Vector3(2,0,0)
	check.call(ok and steady,"floors snap edge to edge without flicker")
	look_at(p,BASE+Vector3(1.7,0,.2))
	hand.act("snap")
	yard.preview()
	hand.rotate(1)
	hand.solve()
	ok = not hand.snapped and hand.angle==15 and hand.problem!=""
	hand.act("snap")
	hand.turn = 0.0
	ok = ok and yard.preview(true) and yard.placed.has(BASE+Vector3(2,0,0))
	check.call(ok and hand.problem=="" and yard.place("floor",BASE+Vector3(0,0,-2)) and yard.place("floor",BASE+Vector3(2,0,-2)),"free placement turns in 15 degree steps")

	# Walls by eye on the near edge, then the rest of the storey.
	yard.select(yard.IDS.find("doorway"))
	hand.turn = 0.0
	look_at(p,BASE+Vector3(0,1.4,1))
	ok = yard.preview(true) and yard.placed.has(BASE+Vector3(0,DECK,1))
	yard.select(yard.IDS.find("gate_door"))
	hand.turn = 0.0
	ok = ok and yard.preview(true)
	var door := BASE+Vector3(-.525,DECK+.02,1)
	check.call(ok and yard.placed.has(door),"doorway stands on the floor edge and takes a door")
	yard.select(-1)
	ok = yard.place("wall",BASE+Vector3(2,DECK,1)) and yard.place("wall_window",BASE+Vector3(3,DECK,0),90) and yard.place("wall",BASE+Vector3(3,DECK,-2),90)
	ok = ok and yard.place("wall",BASE+Vector3(-1,DECK,0),90) and yard.place("wall",BASE+Vector3(-1,DECK,-2),90)
	p.position = BASE+Vector3(1,DECK+.003,-5)
	ok = ok and yard.place("wall",BASE+Vector3(0,DECK,-3)) and yard.place("wall",BASE+Vector3(2,DECK,-3))
	check.call(ok and not yard.place("wall",BASE+Vector3(2,DECK,-3)),"corners close and a taken edge refuses")

	yard.select(yard.IDS.find("floor"))
	hand.turn = 0.0
	p.position = BASE+Vector3(0,.003,6)
	await tree.physics_frame
	look_at(p,BASE+Vector3(0,2.7,0))
	ok = yard.preview(true) and yard.placed.has(BASE+Vector3(0,HEAD,0))
	check.call(ok,"upper deck snaps to the tops of the walls")
	yard.select(-1)
	ok = yard.place("floor",BASE+Vector3(0,HEAD,2)) and yard.site("half_wall",BASE+Vector3(0,3.4,3))=="Nothing holds it up"
	ok = ok and yard.site("wall",BASE+Vector3(6,2.9,3))=="Nothing holds it up" and yard.site("bed",BASE+Vector3(0,1,4))=="Nothing holds it up"
	check.call(ok,"nothing floats")
	p.position = BASE+Vector3(2,.003,7)
	await tree.physics_frame
	yard.select(yard.IDS.find("stairs"))
	hand.turn = 0.0
	look_at(p,BASE+Vector3(0,1.3,5))
	hand.solve()
	var climb: bool = yard.preview(true)
	var foot := BASE+Vector3(0,DECK,5)
	check.call(climb and yard.placed.has(foot),"stairs hang from the deck edge")
	yard.select(-1)
	p.position = BASE+Vector3(0,.003,8.2)
	await tree.physics_frame
	await walk(game,BASE+Vector3(0,0,-.2))
	for i in 10:
		await tree.physics_frame
	check.call(absf(p.position.y-HEAD-DECK)<.03 and p.is_on_floor(),"walk up the stairs onto the upper storey")

	# Doorway: closed stops, open lets through.
	p.position = BASE+Vector3(0,.2,2.4)
	await tree.physics_frame
	look_at(p,BASE+Vector3(0,1.2,1))
	await walk(game,BASE+Vector3(0,0,-.5),50)
	ok = p.position.z>BASE.z+1.2
	look_at(p,BASE+Vector3(0,1.2,1))
	await tree.physics_frame
	ok = ok and yard.focus()=="Open door" and yard.use()
	for i in 24:
		await tree.physics_frame
	await walk(game,BASE+Vector3(0,0,-.5),70)
	check.call(ok and p.position.z<BASE.z and absf(p.position.y-DECK)<.03,"a door opens and lets the player through")

	# Editing: move keeps health, scrap refunds part, what loses its footing goes into stock, undo restores it all.
	await edit(game,check)
	await power(game,check)
	await assault(game,check)
	await preload("res://tests/build_rules.gd").run(game,check)
	await preload("res://tests/build_kit_checks.gd").run(game,check)
	await preload("res://tests/beast_checks.gd").run(game,check)
	await preload("res://tests/creature_checks.gd").run(game,check)
	await preload("res://tests/feel_checks.gd").run(game,check)
	await preload("res://tests/body_checks.gd").run(game,check)
	preload("res://tests/save_checks.gd").settlement(game,check)
	yard.clear()
	yard.edit.stock.clear()
	game.saves.restore(JSON.stringify(began,"",true,true))
	await tree.physics_frame


static func edit(game, check: Callable) -> void:
	var yard = game.yard
	var hand = yard.hand
	var p: FPSController = game.player
	var tree: SceneTree = game.get_tree()
	var spot := Vector3(8,0,-28)
	p.position = Vector3(11,.003,-28)
	await tree.physics_frame
	var ok: bool = yard.place("bed",spot)
	yard.placed[spot].set_meta("hp",40)
	yard.select(yard.last)
	hand.act("edit")
	look_at(p,spot+Vector3.UP*.3)
	await tree.physics_frame
	yard.preview()
	ok = ok and hand.target==spot and yard.ghost.marked==yard.placed[spot]
	var metal: int = game.bag.count("metal_scrap")
	hand.act("move")
	ok = ok and hand.carried() and not yard.placed[spot].visible
	hand.back()
	ok = ok and yard.placed[spot].visible and not hand.carried()
	yard.preview()
	hand.act("move")
	look_at(p,spot+Vector3(0,0,3))
	ok = ok and yard.preview(true) and not yard.placed.has(spot)
	var now: Vector3 = yard.placed.keys().back()
	ok = ok and now.z>-27 and yard.placed[now].get_meta("hp")==40 and game.bag.count("metal_scrap")==metal
	check.call(ok,"move or cancel a piece without losing its wounds")
	yard.edit.repair(now)
	ok = yard.placed[now].get_meta("hp")==80 and game.bag.count("metal_scrap")==metal-1
	yard.edit.undo()
	ok = ok and yard.placed[now].get_meta("hp")==40 and game.bag.count("metal_scrap")==metal
	yard.edit.store(now)
	ok = ok and yard.edit.stock.bed==[40] and not yard.placed.has(now)
	ok = ok and yard.place("bed",spot) and yard.edit.stock.is_empty() and yard.placed[spot].get_meta("hp")==40 and game.bag.count("metal_scrap")==metal
	yard.edit.scrap(spot)
	ok = ok and game.bag.count("metal_scrap")==metal+1
	check.call(ok and yard.edit.undo() and yard.placed.has(spot) and game.bag.count("metal_scrap")==metal,"repair, store, re-place, scrap and undo settle their costs")
	var before: Dictionary = yard.edit.record()
	var far := BASE+Vector3(0,DECK,5)
	var floor_at := BASE+Vector3(0,HEAD,2)
	yard.edit.scrap(floor_at)
	ok = not yard.placed.has(far) and yard.edit.stock.has("stairs")
	yard.edit.undo()
	check.call(ok and yard.edit.record().rows==before.rows and yard.edit.stock==before.stock,"unsupported pieces go to stock and come back with undo")
	yard.select(-1)


static func power(game, check: Callable) -> void:
	var yard = game.yard
	var p: FPSController = game.player
	p.position = Vector3(9,.003,-26)
	var source := Vector3(14,0,-26)
	var pole := Vector3(4,0,-27)
	var ok: bool = yard.place("generator",source) and yard.place("pylon",pole)
	p.position = Vector3(-7.5,.003,-24)
	var lamp := Vector3(-8,0,-27)
	var pump := Vector3(-9,0,-25)
	await game.get_tree().physics_frame
	ok = ok and yard.place("light",lamp) and yard.place("water_pump",pump) and not yard.grid.connect_wire(source,lamp)
	ok = ok and yard.grid.connect_wire(pole,lamp) and not yard.placed[lamp].get_meta("powered") and yard.grid.connect_wire(source,pole)
	ok = ok and yard.placed[lamp].get_meta("powered") and yard.placed[lamp].get_node("Lamp").visible and yard.grid.connect_wire(pole,pump)
	ok = ok and not yard.grid.connect_wire(lamp,pump) and not yard.grid.connect_wire(pump,pole)
	p.position = Vector3(9,.003,-26)
	await game.get_tree().physics_frame
	look_at(p,source+Vector3.UP*.5)
	yard.grid.wire_action()
	yard.wire.trace()
	ok = ok and yard.grid.selected==source and yard.wire.line.visible
	yard.grid.selected = Vector3.INF
	yard.edit.scrap(pole)
	ok = ok and yard.grid.links.is_empty() and not yard.placed[lamp].get_meta("powered") and not yard.placed[lamp].has_node("Socket/Wire")
	check.call(ok and yard.edit.undo() and yard.grid.links.size()==3 and yard.placed[lamp].get_meta("powered"),"a pylon carries power, and losing it leaves no wire behind")


static func baked(wave) -> void:
	for i in 240:
		OS.delay_msec(2)
		await wave.get_tree().physics_frame
		if not wave.baking and i>5:
			break
	# The server swaps the new surface in on its own thread, in real time however fast the ticks run.
	for i in 12:
		OS.delay_msec(15)
		await wave.get_tree().physics_frame


static func spawn_hut_enemy(game,at: Vector3) -> CharacterBody3D:
	var enemy = game.spawn_enemy("ghoul",at)
	for pair in [["lane",0],["wait",0],["next",9],["repath",0],["attack",0],["path",PackedVector3Array()]]:
		enemy.set_meta(pair[0],pair[1])
	return enemy


static func run_alert(game,wave,enemy,to: Vector3) -> void:
	var p: FPSController = game.player
	for i in 240:
		var way := to-p.position
		way.y = 0
		if way.length()<.12:
			break
		p.rotation.y = 0
		p.move(Vector2(way.x,way.z).normalized(),true)
		wave.advance(enemy)
		wave.tick += 1
		wave.squad.tick()
		await game.get_tree().physics_frame
	p.move(Vector2.ZERO)


static func sensed_inside(game,wave,enemy,approach: Vector3,check: Callable,phase: String) -> bool:
	var tree: SceneTree = game.get_tree()
	var before_hp: int = game.hp
	var before_walls: Array = game.yard.placed.values().map(func(piece): return piece.get_meta("hp"))
	var before_actor: Vector3 = enemy.position
	wave.show_up(enemy)
	game.player.position = approach
	await tree.physics_frame
	enemy.get_node("Brain").eyes.look()
	var seen: bool = enemy.get_node("Brain").eyes.sees and wave.squad.known.distance_to(game.player.position)<.1
	print("HUT_R003_ACTUAL_INITIAL_SIGHT phase=",phase," seen=",seen," known=",wave.squad.known," player=",game.player.position)
	check.call(seen,phase+" actual initial sight")
	await run_alert(game,wave,enemy,BASE+Vector3(0,.003,2.5))
	await run_alert(game,wave,enemy,BASE+Vector3(0,DECK+.003,-.5))
	await run_alert(game,wave,enemy,BASE+Vector3(1,DECK+.003,-1))
	# Allow ordinary momentum to settle, continue actual hearing ticks.
	for i in 12:
		wave.advance(enemy)
		wave.tick += 1
		wave.squad.tick()
		await tree.physics_frame
	var actual_goal := BASE+Vector3(1,DECK+.003,-1)
	var known_ok: bool = game.player.position.distance_to(actual_goal)<.65 and wave.squad.known.distance_to(game.player.position)<1.2 and wave.squad.fresh<=55
	print("HUT_R003_ACTUAL_INSIDE phase=",phase," player=",game.player.position," velocity=",game.player.velocity," known=",wave.squad.known," fresh=",wave.squad.fresh," expected_inside=",actual_goal)
	var no_prelude_damage: bool = game.hp==before_hp and before_walls==game.yard.placed.values().map(func(piece): return piece.get_meta("hp"))
	var relative: Vector3 = enemy.position-BASE
	# Authored hut walls are x -1..3 and z -3..1. The enemy remains on the exterior.
	var outside: bool = relative.x<=-1.05 or relative.x>=3.05 or relative.z<=-3.05 or relative.z>=1.05
	var moved: bool = enemy.position.distance_to(before_actor)>.005
	var ready: bool = seen and known_ok and no_prelude_damage and outside and moved
	print("HUT_R004_CONCURRENT_PRELUDE phase=",phase," actor_initial=",before_actor," actor_actual=",enemy.position," outside=",outside," actual_move=",moved," hp_before=",before_hp," hp_now=",game.hp," structures_unchanged=",before_walls==game.yard.placed.values().map(func(piece): return piece.get_meta("hp"))," ready=",ready)
	check.call(ready,phase+" actual concurrent ordinary traversal and sensory knowledge without prelude damage")
	return ready


static func trace(phase: String,n: int,game,wave,enemy) -> void:
	var b = enemy.get_node("Brain")
	var path: PackedVector3Array = enemy.get_meta("path",PackedVector3Array())
	print("HUT_R003_TRACE phase=",phase," tick=",n," actor=",enemy.position," player=",game.player.position," gap=",enemy.position.distance_to(game.player.position)," hp=",game.hp," sees=",b.eyes.sees," prey=",b.eyes.spot()," serial=",b.eyes.serial," unseen=",b.eyes.unseen," known=",wave.squad.known," fresh=",wave.squad.fresh," alert=",wave.squad.alert," brains=",wave.squad.brains.size()," state=",enemy.get_meta("state","")," post=",b.ploy.post," hunting=",b.ploy.hunting," gaze=",b.ploy.gaze," step=",b.ploy.step," stagger=",b.stagger," route_goal=",b.legs.goal," jump=",b.legs.jump," haste=",b.ploy.haste," windup=",b.windup," path=",path," next=",enemy.get_meta("next")," repath=",enemy.get_meta("repath")," barrier=",enemy.get_meta("barrier",Vector3.INF))


static func retire(game,enemy) -> void:
	game.targets.erase(enemy)
	enemy.queue_free()
	await game.get_tree().physics_frame


static func open_route(wave,enemy,player) -> bool:
	var path: PackedVector3Array = wave.route_between(enemy.position,player.position)
	var through := false
	for point in path:
		through = through or Vector2(point.x-BASE.x,point.z-BASE.z-1).length()<.6
	return through and not path.is_empty() and path[-1].distance_to(player.position)<1.2


static func assault(game, check: Callable) -> void:
	var yard = game.yard
	var wave = yard.defense
	var tree: SceneTree = game.get_tree()
	var prior_squad: Squad = wave.squad
	print("HUT_R003_ACTUAL_FULL_PRELUDE squad=",prior_squad.get_instance_id()," brains=",prior_squad.brains.size()," known=",prior_squad.known," fresh=",prior_squad.fresh," alert=",prior_squad.alert," tick=",wave.tick," physics=",Engine.get_physics_frames())
	# Hidden-player search is not expected to know the exact target. Observe it separately.
	# This fresh squad is exactly the creation in real Defense.begin.
	wave.squad = Squad.new(wave,game)
	var probe := spawn_hut_enemy(game,BASE+Vector3(6.5,0,-1))
	game.player.position = BASE+Vector3(1,DECK+.003,-1)
	game.hp = game.progress.max_hp()
	wave.changed = true
	wave.bake()
	await baked(wave)
	for i in 20:
		await tree.physics_frame
	check.call(open_route(wave,probe,game.player),"hostiles find the open door around the walls")
	wave.show_up(probe)
	var brain = probe.get_node("Brain")
	brain.eyes.look()
	var unknown_before: bool = not brain.eyes.sees and wave.squad.known==Vector3.INF
	trace("hidden",0,game,wave,probe)
	var original_pos: Vector3 = probe.position
	var hidden_health: Array = yard.placed.values().map(func(piece): return piece.get_meta("hp"))
	for i in 8:
		wave.advance(probe)
		wave.tick += 1
		wave.squad.tick()
		await tree.physics_frame
	trace("hidden",8,game,wave,probe)
	var rumour_gap: float = wave.squad.known.distance_to(game.player.position)
	var search_known: bool = wave.squad.known!=Vector3.INF and not brain.eyes.sees and rumour_gap>=2.9 and rumour_gap<=8.1
	print("HUT_R003_HIDDEN_SEARCH real_unknown=",unknown_before," rumor_gap=",rumour_gap," sees=",brain.eyes.sees)
	var search_motion: bool = probe.position.distance_to(original_pos)>.005 or brain.ploy.hunting or brain.legs.goal!=Vector3.INF
	check.call(unknown_before and search_known and search_motion and hidden_health==yard.placed.values().map(func(piece): return piece.get_meta("hp")) and game.hp==game.progress.max_hp(),"hidden player triggers actual non-omniscient search")
	await retire(game,probe)
	# Independent known-target doorway trial: real visual acquisition, then normal sprint into the hut.
	wave.squad = Squad.new(wave,game)
	var enemy := spawn_hut_enemy(game,BASE+Vector3(6.5,0,-1))
	var open_ready: bool = await sensed_inside(game,wave,enemy,BASE+Vector3(6.5,.003,2.5),check,"open")
	open_ready = open_ready and game.hp==game.progress.max_hp()
	check.call(open_route(wave,enemy,game.player),"known player still has an actual open doorway route")
	var count: int = yard.placed.size()
	var health: Array = yard.placed.values().map(func(b): return b.get_meta("hp"))
	trace("open",0,game,wave,enemy)
	for i in 700:
		wave.advance(enemy)
		wave.tick += 1
		wave.squad.tick()
		await tree.physics_frame
		if i%35==0 or i==699 or game.hp<game.progress.max_hp():
			trace("open",i+1,game,wave,enemy)
		if game.hp<game.progress.max_hp():
			break
	print("HUT_R003_OPEN_RESULT hp=",game.hp," max=",game.progress.max_hp()," structures_unchanged=",health==yard.placed.values().map(func(b): return b.get_meta("hp")))
	check.call(open_ready and game.hp<game.progress.max_hp() and health==yard.placed.values().map(func(b): return b.get_meta("hp")),"a hostile walks in through the doorway")
	await retire(game,enemy)
	# Independent closed-wall trial: spawn ordinary fresh hostile west of hut, establish real player
	# knowledge while the door is open, then seal it. No teleport of a running/jumping brain.
	wave.squad = Squad.new(wave,game)
	var sealed := spawn_hut_enemy(game,BASE+Vector3(-3,0,-1))
	var sealed_ready: bool = await sensed_inside(game,wave,sealed,BASE+Vector3(-3,.003,2.5),check,"sealed")
	var door := BASE+Vector3(-.525,DECK+.02,1)
	yard.placed[door].set_meta("open",false)
	yard.placed[door].rotation.y = 0
	yard.placed[door].set_meta("hp",20)
	var wall := BASE+Vector3(-1,DECK,-2)
	yard.placed[wall].set_meta("hp",20)
	yard.placed[BASE+Vector3(-1,DECK,0)].set_meta("hp",20)
	wave.bake()
	await baked(wave)
	var actual_barriers: Array = [int(yard.placed[door].get_meta("hp")),int(yard.placed[wall].get_meta("hp")),int(yard.placed[BASE+Vector3(-1,DECK,0)].get_meta("hp"))]
	var sealed_hp_ready: bool = actual_barriers==[20,20,20] and not yard.placed[door].get_meta("open") and yard.placed.size()==count
	print("HUT_R004_ACTUAL_SEALED_BARRIERS hp=",actual_barriers," door_closed=",not yard.placed[door].get_meta("open")," count=",yard.placed.size()," expected_count=",count)
	check.call(sealed_hp_ready,"sealed actual closed door and both walls start with 20 HP")
	# No path or actor reset: the same live actor reacts to the newly closed actual door.
	trace("sealed",0,game,wave,sealed)
	for i in 400:
		wave.advance(sealed)
		wave.tick += 1
		wave.squad.tick()
		await tree.physics_frame
		if i%25==0 or i==399 or yard.placed.size()<count:
			trace("sealed",i+1,game,wave,sealed)
		if yard.placed.size()<count:
			break
	print("SEALED_HUT_ACTUAL_BREAK door=",not yard.placed.has(door)," west_low=",not yard.placed.has(wall)," west_high=",not yard.placed.has(BASE+Vector3(-1,DECK,0)))
	check.call(sealed_ready and sealed_hp_ready and yard.placed.size()<count and (not yard.placed.has(door) or not yard.placed.has(wall) or not yard.placed.has(BASE+Vector3(-1,DECK,0))),"a sealed wall gets broken down")
	await retire(game,sealed)
	wave.squad = prior_squad
	game.hp = game.progress.max_hp()
