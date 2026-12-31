extends RefCounted


static func run(game, check: Callable) -> void:
	var saves = game.saves
	var path := OS.get_environment("ROUNDHOUSE_TEST_SAVE")
	saves.slot = path if path else "user://phase3_test.json"
	var before: Dictionary = saves.snapshot()
	check.call(saves.save_game(),"write version 1")
	var text := FileAccess.get_file_as_string(saves.slot)
	var bad: Dictionary = JSON.parse_string(text)
	bad.schema_version = 2
	check.call(not saves.restore(JSON.stringify(bad)) and before==saves.snapshot(),"reject unknown version atomically")
	bad.schema_version = 1
	bad.player.inventory.append(bad.player.inventory[0])
	check.call(not saves.restore(JSON.stringify(bad)) and before==saves.snapshot(),"reject duplicate stacks")
	bad = JSON.parse_string(text)
	bad.buildings.append(bad.buildings[0])
	check.call(not saves.restore(JSON.stringify(bad)) and before==saves.snapshot(),"reject duplicate building cells")
	bad = JSON.parse_string(text)
	bad.runtime.flags.clear()
	check.call(not saves.restore(JSON.stringify(bad)) and before==saves.snapshot(),"reject inconsistent quest flags")
	game.bag.exchange({"ammo":10,"caps":5})
	game.ticket.merchant.exchange({"caps":5})
	game.looted.clear()
	game.damage(20)
	game.rounds = 3
	game.ap = 41
	game.player.position = Vector3(11,0,0)
	game.player.rotation.y = 1.1
	game.yard.remove_piece(TestSpots.of(game,Vector3(12,0,4)))
	var loaded: bool = saves.load_game()
	check.call(loaded and before==saves.snapshot(),"exact transform, inventory, quest and buildings")
	check.call(game.rounds==int(before.runtime.rounds) and game.ap==int(before.runtime.ap) and game.rounds!=3 and game.ap!=41,"magazine ammo and AP restored")
	await game.get_tree().physics_frame
	check.call(saves.load_game() and before==saves.snapshot(),"second load identical")
	await game.get_tree().physics_frame
	check.call(game.yard.placed.size()==8 and game.yard.get_child_count()==10 and game.yard.placed[TestSpots.of(game,Vector3(14,0,2))].get_meta("yaw").is_ancestor_of(game.yard.placed[TestSpots.of(game,Vector3(14,0,2))].get_meta("pitch")),"eight live structures after reload")
	check.call(game.ticket.quest.flags.has("shared_schedule_promised") and game.ticket.pilot.visible and game.bag.count("caps")==17,"quest retained without second reward")
	game.player.position = Vector3(-10,.003,-16)
	game.player.camera.rotation.x = 0
	await game.get_tree().physics_frame
	check.call(not game.interact() and game.bag.count("ammo")==32 and game.looted.has("locker"),"no duplicate locker loot after load")
	check.call(game.audio.counts.get("combat.gunshot")==4 and game.audio.counts.get("trade.cap")==4 and game.audio.counts.get("build.snap")==8 and game.audio.unresolved.has("combat.reload") and game.audio.synthesized.has("combat.reload"),"SFX hooks retain missing-asset diagnostics with original fallback")
	game.player.position = Vector3(26,.003,0)
	check.call(game.interact() and game.destination.boxes.has("I20Asphalt") and game.destination.player.size()==3,"I-20 metadata gate")
	game.player.position = TestSpots.of(game,Vector3(14,.003,5))
	var defense = game.yard.defense
	var shots: int = defense.shots
	check.call(defense.start_wave() and defense.attackers[0].get_meta("enemy")=="stalker" and defense.attackers.size()+defense.arrival.rows.size()==9,"saved progress selects the second wave")
	check.call(not saves.save_game() and FileAccess.get_file_as_string(saves.slot)==text,"wave cannot overwrite checkpoint")
	# The real saving refusal above must explain a reachable recovery route.
	var watch = preload("res://first_watch/play/watch.gd")
	var wayfinding = preload("res://first_watch/ui/wayfinding.gd")
	check.call(watch.checkpoint_failure_hint(game)=="Clear the yard.\nThen Menu > Save game.","checkpoint recovery explains the actual active-wave refusal")
	var safe := true
	for sizes:Array in [[Vector2(320,480),Vector2(320,480)],[Vector2(480,320),Vector2(480,320)],[Vector2(1280,720),Vector2(1280,720)],[Vector2(1280,1920),Vector2(320,480)],[Vector2(1080,720),Vector2(480,320)]]:
		var logical:Vector2 = sizes[0]
		var physical:Vector2 = sizes[1]
		# Exercise a physical top hit strip at phone size in both stretched and
		# unscaled coordinates. The rendered route also inspects the real live pads.
		var blocked:Array[Rect2]=[]
		if physical.x<physical.y:
			blocked.append(Rect2(0,0,physical.x,44))
		var bounds:Rect2 = wayfinding.checkpoint_fault_bounds(logical,physical,blocked)
		var ratio := physical/logical
		var fault := Rect2(bounds.position*ratio,bounds.size*ratio)
		safe = safe and fault.has_area() and Rect2(Vector2.ZERO,physical).grow(.1).encloses(fault) and is_equal_approx(fault.size.y,52.)
		if physical.x<physical.y:
			safe = safe and fault.position.y>=48.9 and not fault.intersects(blocked[0])
		elif physical.x<820.:
			safe = safe and fault.position.y>=95.9 and fault.end.y<physical.y*.5
	check.call(safe,"checkpoint recovery stays inside compact portrait and landscape viewports")
	# A kennel and its keeper, and one post of guns to stop them.
	for i in 5400:
		await game.get_tree().physics_frame
		if not defense.active:
			break
	check.call(defense.completed==2 and defense.shots-shots>=13 and game.hp>40,"restored turret defeats the second wave, %d rounds, health %d" % [defense.shots-shots,game.hp])
	if path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.slot))


# Say what did not come back, so a failure explains itself.
static func changed(old, new, path := "") -> void:
	if typeof(old)==typeof(new) and old is Dictionary:
		for key in old.keys()+new.keys().filter(func(k): return not old.has(k)):
			changed(old.get(key),new.get(key),path+"/"+str(key))
	elif typeof(old)==typeof(new) and old is Array and old.size()==new.size():
		for i in old.size():
			changed(old[i],new[i],path+"/"+str(i))
	elif typeof(old)!=typeof(new) or old!=new:
		print("SAVE CHANGED ",path," ",str(old).left(160)," > ",str(new).left(160))


static func settlement(game, check: Callable) -> void:
	var yard = game.yard
	yard.edit.shelve("wall",77)
	var before: Dictionary = game.saves.snapshot()
	var text := JSON.stringify(before,"",true,true)
	var ok: bool = game.saves.restore(text)
	changed(before,game.saves.snapshot())
	check.call(ok and before==game.saves.snapshot() and yard.edit.stock.wall==[77],"heights, turns, wires and stock survive a load")
	var hostile := 0
	var edits := [
		func(d): d.buildings[0].x = 1e30, func(d): d.buildings[0].y = "up", func(d): d.buildings[0].turn = -5,
		func(d): d.buildings[0].building_id = "palace", func(d): d.buildings[0].hp = 100000, func(d): d.buildings[0].erase("z"),
		func(d): d.buildings[0] = null, func(d): d.buildings = {}, func(d): d.runtime.wires = [[0,999]], func(d): d.runtime.wires = [[0]],
		func(d): d.runtime.wires = [["a","b"]], func(d): d.runtime.wires = [[1.5,2]], func(d): d.runtime.wires = [null], func(d): d.runtime.stock = {"wall":[-1]},
		func(d): d.runtime.stock = {"palace":[5]}, func(d): d.runtime.stock = {"wall":"x"}, func(d): d.runtime.stock = [], func(d): d.buildings[1] = d.buildings[0]]
	for change in edits:
		var doc: Dictionary = JSON.parse_string(text)
		change.call(doc)
		if game.saves.restore(JSON.stringify(doc)) or before!=game.saves.snapshot():
			hostile += 1
			print("ACCEPTED ",edits.find(change))
	check.call(hostile==0,"hostile settlement data is refused and changes nothing")
	# A save from before free placement, with a barricade standing where the yard now has a locker.
	var old: Dictionary = JSON.parse_string(text)
	old.runtime.erase("stock")
	old.buildings = []
	var by := Vector2i(9,4) if TestSpots.moved(game) else Vector2i.ZERO
	for row in [["generator",43+by.x,37+by.y],["auto_turret",46+by.x,34+by.y],["light",42+by.x,37+by.y],["barricade",22,14]]:
		old.buildings.append({"instance_id":"piece_%d_%d" % [row[1],row[2]],"building_id":row[0],"grid_x":row[1],"grid_y":row[2],"rotation_quarters":0,"hp":50})
	old.runtime.wires = [[11+by.x,5+by.y,14+by.x,2+by.y],[11+by.x,5+by.y,10+by.x,5+by.y]]
	ok = game.saves.restore(JSON.stringify(old))
	check.call(ok and yard.placed.has(TestSpots.of(game,Vector3(11,0,5))) and yard.placed[TestSpots.of(game,Vector3(14,0,2))].get_meta("powered") and yard.grid.links.size()==2
		and yard.placed.size()+yard.edit.stock.size()==4,"grid saves with integer wires still load")
