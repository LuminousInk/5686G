extends RefCounted


static func run(game, check: Callable) -> void:
	# Actual actor spawn accepts a valid optional scene path, but empty geometry
	# must preserve the ordinary visible actor instead of an invisible target.
	var empty: CharacterBody3D = game.spawn_enemy("ghoul",Vector3(0,0,40),"res://tests/fixtures/empty_enemy_visual.tscn")
	var visual := empty.get_node("VisualRoot")
	var has_mesh := false
	for part in visual.find_children("*","MeshInstance3D",true,false):
		has_mesh = has_mesh or (part.mesh != null and part.mesh.get_surface_count()>0)
	var collision := empty.get_child(0) as CollisionShape3D
	check.call(game.targets.has(empty) and empty.get_meta("hp")==int(game.enemies.ghoul.max_hp)
		and has_mesh and empty.has_meta("rag") and collision.shape is CapsuleShape3D,
		"Gate 4 | empty optional enemy visual preserves ordinary fallback")
	game.targets.erase(empty)
	empty.queue_free()
	var yard = game.yard
	var wave = yard.defense
	var p: FPSController = game.player
	p.position = TestSpots.of(game,Vector3(14,.003,5))
	p.rotation.y = 0
	p.camera.rotation.x = -atan(1.65/3)
	await game.get_tree().physics_frame
	check.call(not yard.place("barricade",Vector3.ZERO) and not yard.place("barricade",TestSpots.of(game,Vector3(14,1,3))) and not yard.place("barricade",p.position),"reject pit, floating and occupied sites")
	yard.select(2)
	check.call(yard.preview(true) and yard.placed.has(TestSpots.of(game,Vector3(14,0,2))),"first-person snap turret")
	yard.select(-1)
	check.call(not yard.place("auto_turret",TestSpots.of(game,Vector3(14.2,0,2.1))) and game.bag.count("metal_scrap")==20 and game.bag.count("caps")==45,"deduct exactly once")
	check.call(yard.place("barricade",TestSpots.of(game,Vector3(12,0,4))) and yard.place("corrugated_wall",TestSpots.of(game,Vector3(12,0,6))),"build both defenses")
	check.call(await stagger_structure(game,TestSpots.of(game,Vector3(12,0,4))),"Gate 4 | nonfatal stagger pauses actual structure damage then resumes")
	check.call(not yard.place("barricade",TestSpots.of(game,Vector3(13,0,6))) and game.bag.count("metal_scrap")==4,"reject shortage")
	# Buy the extra two turrets from actual quest proceeds and materials.
	game.ticket.open_shop()
	check.call(game.ticket.trade("food",2,false) and game.ticket.trade("metal_scrap",44,true),"fund the outer defenses")
	game.ticket.close()
	for i in [1,2]:
		var point: Vector3 = wave.ground(wave.lanes[i].pad)
		p.position = point+Vector3(0,.003,2.8) if i==1 or TestSpots.moved(game) else Vector3(1,.003,13)
		await game.get_tree().physics_frame
		check.call(yard.place("auto_turret",point),wave.lanes[i].name+" turret site")
	p.position = TestSpots.of(game,Vector3(14,.003,5))
	var wired := true
	for i in 3:
		var source: Vector3 = TestSpots.sources(game)[i]
		p.position = source+Vector3(1.5,.003,1.5)
		await game.get_tree().physics_frame
		wired = wired and yard.place("generator",source) and yard.grid.connect_wire(source,wave.ground(wave.lanes[i].pad))
	p.position = TestSpots.of(game,Vector3(14,.003,5))
	game.overview.toggle()
	check.call(wired and game.overview.visible and game.overview.camera.is_current() and not game.hud.visible,"live overhead map")
	check.call(wave.start_wave() and not wave.start_wave() and wave.attackers.size()==3 and wave.routes.size()==3,"one wave, three routes")
	check.call(wave.counts()==[1,1,1],"simultaneous mutant approaches")
	for i in wave.lanes.size():
		var lane: Dictionary = wave.lanes[i]
		var points: Array = wave.way(lane)
		var start: Vector3 = points[0]
		var end: Vector3 = points[-1]
		var clear := true
		# This gate checks built/static route clearance, not passing townspeople.
		var skip: Array = wave.attackers.map(func(e): return e.get_rid())
		for person in game.people.here.values():
			if is_instance_valid(person) and person is Person:
				skip.append(person.get_rid())
		for leg in points.size()-1:
			for side in [-.52,0,.52]:
				var offset: Vector3 = Vector3.UP + points[leg].direction_to(points[leg+1]).cross(Vector3.UP)*side
				var result: Dictionary = game.ray(points[leg]+offset,points[leg+1]+offset,skip)
				if not result.is_empty():
					clear = false
		check.call(clear and wave.routes[i][0].distance_to(start)<.001 and wave.routes[i][-1].distance_to(end)<.001,lane.name+" unobstructed to apron")
	game.overview.toggle()
	check.call(p.camera.is_current() and game.hud.visible,"return to first person")
	# They start beyond the rise outside the gates and walk the whole way.
	var each := ceili(float(game.enemies.stalker.max_hp)/(int(yard.specs.auto_turret.defense_rating)+game.progress.bonus("turret")))
	for i in 2400:
		await game.get_tree().physics_frame
		if not wave.active:
			break
	check.call(wave.shots==each*3 and game.hp>=79,"three turrets bring down three stalkers, %d rounds, health %d" % [wave.shots,game.hp])
	check.call(wave.completed==1 and game.targets.is_empty() and not wave.active,"wave clear")


# Reuse the real placed barricade and ordinary actor; restore the test fixture
# before the existing wave scenario continues. No extra loot, rewards or costs.
static func stagger_structure(game, point: Vector3) -> bool:
	var yard = game.yard
	var wave = yard.defense
	if not yard.placed.has(point) or wave.active:
		return false
	var block: StaticBody3D = yard.placed[point]
	var hp := int(block.get_meta("hp"))
	var damage := int(game.enemies.ghoul.game_damage)
	var player_hp := int(game.hp)
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var progress: Dictionary = game.progress.snapshot()
	var targets: Array = game.targets.duplicate()
	var wave_state := [wave.active,wave.completed,wave.shots,wave.attackers.duplicate()]
	var enemy: CharacterBody3D = game.spawn_enemy("ghoul",point+Vector3(0,.003,.85))
	enemy.set_meta("wait",0)
	enemy.set_meta("attack",0)
	for i in 3:
		await game.get_tree().physics_frame
	var brain = enemy.get_node("Brain")
	var enemy_hp := int(enemy.get_meta("hp"))
	var floor_hit: Dictionary = game.ray(enemy.position+Vector3.UP*.6,enemy.position+Vector3.DOWN,[enemy.get_rid(),game.player.get_rid()])
	var ok: bool = hp>damage and enemy.position.distance_to(point)<1.1 and not floor_hit.is_empty() and floor_hit.normal.y>.9
	game.hurt(enemy,5)
	ok = ok and enemy.get_meta("state")=="stagger" and brain.stagger==11 and enemy.get_meta("hp")==enemy_hp-5
	for tick in 11:
		wave.advance(enemy)
		ok = ok and block.get_meta("hp")==hp and brain.stagger==10-tick and enemy.get_meta("attack")==0
	wave.advance(enemy)
	ok = ok and block.get_meta("hp")==hp-damage and brain.stagger==0 and enemy.get_meta("state")=="attack" and enemy.get_meta("attack")==45
	wave.advance(enemy)
	ok = ok and block.get_meta("hp")==hp-damage and enemy.get_meta("attack")==44 and enemy.get_meta("hp")==enemy_hp-5 and game.targets.has(enemy)
	block.set_meta("hp",hp)
	game.targets.erase(enemy)
	enemy.collision_layer = 0
	enemy.queue_free()
	await game.get_tree().process_frame
	await game.get_tree().process_frame
	return ok and not is_instance_valid(enemy) and game.targets==targets and game.hp==player_hp and game.bag.stock==stock and game.progress.snapshot()==progress and [wave.active,wave.completed,wave.shots,wave.attackers]==wave_state and yard.placed.get(point)==block and block.get_meta("hp")==hp
