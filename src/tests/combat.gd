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
	var showing: bool = game.armory.view.reload_left>0
	game.armory.view.fire(Vector3(4,1,12),false)
	check.call(showing and game.armory.view.reload_left==0 and game.rounds==12,"a shot cuts the reload pose without touching ammo")
	game.damage(32)
	check.call(game.hp==68 and game.heal() and game.hp==93 and game.bag.count("food")==1,"food recovery")
	p.position = Vector3(-10,.003,-16)
	await tree.physics_frame
	check.call(game.interact() and game.bag.count("ammo")==32,"locker transfer")
	check.call(not game.interact() and game.bag.count("metal_scrap")==38,"single loot")
	check.call(not game.bag.exchange({"ammo":-33,"caps":10}) and game.bag.count("caps")==15,"atomic inventory")
	check.call(game.hud.labels.ammo.visible and game.hud.labels.hp.visible,"HUD bound")
	# The actual armory clears aiming when gameplay is blocked.
	var allowed: bool = game.armory.can_aim()
	game.armory.aiming = true
	game.overview.visible = true
	game.armory._process(0.0)
	var blocked: bool = not game.armory.aiming and not game.armory.can_aim()
	game.overview.visible = false
	check.call(allowed and blocked and game.armory.can_aim() and not game.armory.aiming,"ADS clears on overview and requires fresh aim")
	# A gamepad drives the same Field Pad route as the keyboard.
	var pages := []
	var router := preload("res://gameplay/player_input.gd").new()
	p.add_child(router)
	for button in [JOY_BUTTON_BACK,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_B]:
		var press := InputEventJoypadButton.new()
		press.button_index = button
		press.pressed = true
		router._unhandled_input(press)
		pages.append(game.pad.tab)
	router.free()
	check.call(pages==[0,1,-1] and game.modal.is_empty(),"gamepad opens, pages and closes the Field Pad")
	# Feedback reflects real state; leave the rest of this integration run unchanged.
	var prev := [game.rounds,game.ap,game.delay,game.message,game.ttl]
	var reserve: int = game.bag.count(game.weapon.ammo_id)
	var full: bool = not game.reload_weapon() and game.message == "Magazine full"
	game.rounds = 0
	game.delay = 0
	var empty: bool = not game.shoot() and "Reload" in game.message and game.rounds==0
	game.hud.update_info(game)
	var hud_synced: bool = game.hud.labels.notice.text=="Empty\nR  Reload" and game.hud.labels.ammo.text.begins_with("0/")
	game.rounds = prev[0]
	game.ap = 0
	var low_ap: bool = not game.shoot() and "Low AP" in game.message and game.rounds==prev[0]
	check.call(full and empty and hud_synced and low_ap and game.bag.count(game.weapon.ammo_id)==reserve,"Weapon failure feedback and HUD state sync")
	game.ap = prev[1]
	game.delay = prev[2]
	game.message = prev[3]
	game.ttl = prev[4]
	game.hud.update_info(game)
