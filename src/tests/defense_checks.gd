extends RefCounted


static func run(game, check: Callable) -> void:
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
	check.call(not yard.place("auto_turret",Vector3(14.2,0,2.1)) and game.bag.count("salvage")==20 and game.bag.count("caps")==37,"deduct exactly once")
	check.call(yard.place("barricade",Vector3(12,0,4)) and yard.place("corrugated_wall",Vector3(12,0,6)),"build both defenses")
	check.call(not yard.place("barricade",Vector3(13,0,6)) and game.bag.count("salvage")==4,"reject shortage")
	check.call(wave.start_wave() and not wave.start_wave() and wave.attackers.size()==3 and wave.route.size()>=2,"navigation route and one active wave")
	for i in 430:
		await game.get_tree().physics_frame
		if not wave.active:
			break
	check.call(wave.shots==6 and game.hp==93,"turret kills three ghouls before breach")
	check.call(wave.completed==1 and game.targets.is_empty() and not wave.active,"wave clear")
