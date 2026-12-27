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
	p.position = Vector3(14,.003,5)
	p.rotation.y = 0
	p.camera.rotation.x = -atan(1.65/3)
	await game.get_tree().physics_frame
	check.call(not yard.place("barricade",Vector3.ZERO) and not yard.place("barricade",Vector3(14,1,3)) and not yard.place("barricade",p.position),"reject pit, floating and occupied sites")
	yard.select(2)
	check.call(yard.preview(true) and yard.placed.has(Vector3(14,0,2)),"first-person snap turret")
	yard.select(-1)
	check.call(not yard.place("auto_turret",Vector3(14.2,0,2.1)) and game.bag.count("metal_scrap")==20 and game.bag.count("caps")==45,"deduct exactly once")
	check.call(yard.place("barricade",Vector3(12,0,4)) and yard.place("corrugated_wall",Vector3(12,0,6)),"build both defenses")
	check.call(not yard.place("barricade",Vector3(13,0,6)) and game.bag.count("metal_scrap")==4,"reject shortage")
	# Buy the extra two turrets from actual quest proceeds and materials.
	game.ticket.open_cue("shop")
	check.call(game.ticket.trade("food",2,false) and game.ticket.trade("metal_scrap",44,true),"fund the outer defenses")
	game.ticket.close()
	for i in [1,2]:
		var point: Vector3 = wave.ground(wave.lanes[i].pad)
		p.position = point+Vector3(0,.003,2.8) if i==1 else Vector3(1,.003,13)
		await game.get_tree().physics_frame
		check.call(yard.place("auto_turret",point),wave.lanes[i].name+" turret site")
	p.position = Vector3(14,.003,5)
	var wired := true
	for i in 3:
		var source: Vector3 = [Vector3(11,0,5),Vector3(-11,0,5),Vector3(-5,0,14)][i]
		p.position = source+Vector3(1.5,.003,1.5)
		await game.get_tree().physics_frame
		wired = wired and yard.place("generator",source) and yard.grid.connect_wire(source,wave.ground(wave.lanes[i].pad))
	p.position = Vector3(14,.003,5)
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
		for leg in points.size()-1:
			for side in [-.52,0,.52]:
				var offset: Vector3 = Vector3.UP + points[leg].direction_to(points[leg+1]).cross(Vector3.UP)*side
				var result: Dictionary = game.ray(points[leg]+offset,points[leg+1]+offset,wave.attackers.map(func(e): return e.get_rid()))
				if not result.is_empty():
					clear = false
		check.call(clear and wave.routes[i][0].distance_to(start)<.001 and wave.routes[i][-1].distance_to(end)<.001,lane.name+" unobstructed to apron")
	game.overview.toggle()
	check.call(p.camera.is_current() and game.hud.visible,"return to first person")
	# The front corridor is the longest walk in.
	for i in 900:
		await game.get_tree().physics_frame
		if not wave.active:
			break
	check.call(wave.shots==6 and game.hp==93,"three turrets intercept the ghouls")
	check.call(wave.completed==1 and game.targets.is_empty() and not wave.active,"wave clear")
