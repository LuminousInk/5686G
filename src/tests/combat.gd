extends RefCounted


static func run(game, check: Callable) -> void:
	var p: FPSController = game.player
	var tree: SceneTree = game.get_tree()
	p.position = Vector3(4,.003,15)
	p.rotation.y = 0
	p.camera.rotation.x = 0
	await tree.physics_frame
	var target = game.targets[0]
	check.call(game.shoot() and target.get_meta("hp")==33 and game.hit>0,"Ember ray hit")
	check.call(not game.shoot() and game.rounds==11,"fire interval")
	for i in 3:
		for tick in 5:
			await tree.physics_frame
		game.shoot()
	check.call(game.targets.is_empty(),"dummy defeated")
	check.call(game.reload_weapon() and game.rounds==12 and game.bag.count("ammo")==20,"reload from reserve")
	game.damage(32)
	check.call(game.hp==68 and game.heal() and game.hp==93 and game.bag.count("food")==1,"food recovery")
	p.position = Vector3(-10,.003,-16)
	await tree.physics_frame
	check.call(game.interact() and game.bag.count("ammo")==32,"locker transfer")
	check.call(not game.interact() and game.bag.count("metal_scrap")==38,"single loot")
	check.call(not game.bag.exchange({"ammo":-33,"caps":10}) and game.bag.count("caps")==15,"atomic inventory")
	check.call(game.hud.labels.ammo.visible and game.hud.labels.caps.visible,"HUD bound")
