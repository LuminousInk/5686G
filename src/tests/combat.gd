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
	game.armory.present_action(Vector3(4,1,12),false,Feel.guns[game.weapon.id])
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
	await telegraph(game,check)
	wrist(game,check)


# A hostile shows its swing or raised rifle before the hit lands.
static func telegraph(game, check: Callable) -> void:
	var health: int = game.hp
	var waits := []
	for id in ["raider","ghoul"]:
		var foe: CharacterBody3D = game.spawn_enemy(id,game.player.position+Vector3(0,0,-2))
		await game.get_tree().physics_frame
		game.hp = 90
		var count := 0
		while game.hp==90 and count<60:
			foe.get_node("Brain").act()
			count += 1
		waits.append(count)
		game.targets.erase(foe)
		foe.free()
	game.hp = health
	check.call(waits==[27,29],"hostile wind-up before damage %s" % [waits])


# The held screen maps a click back to the page. Without the asset the flat page takes over.
static func wrist(game, check: Callable) -> void:
	var pad: WristPad = game.wrist
	if not pad.unit:
		game.pad.tab = 0
		check.call(not pad.ready_to_show() and not pad.up(),"flat Field Pad covers a missing wrist model")
		game.pad.tab = -1
		return
	pad.lift = 1
	pad.show()
	pad.move_arm(0)
	var frame: Vector2 = pad.get_viewport().get_visible_rect().size
	var reach := tan(deg_to_rad(Viewmodel.LENS*.5))
	var worst := 0.0
	for spot in [Vector2.ZERO,Vector2(-.2,.25),Vector2(.2,-.2)]:
		var local := Vector3(spot.x*WristPad.GLASS.x+WristPad.CENTRE.x,.0135,spot.y*WristPad.GLASS.y-WristPad.CENTRE.y)
		var seen: Vector3 = game.player.camera.global_transform.affine_inverse()*(pad.glass.global_transform*local)
		var point := Vector2((seen.x/-seen.z/reach*frame.y/frame.x+1)*.5,(1-seen.y/-seen.z/reach)*.5)*frame
		worst = maxf(worst,pad.touch(point).distance_to((spot+Vector2(.5,.5))*WristPad.PAGE))
	pad.lift = 0
	pad.hide()
	check.call(worst<6,"wrist screen click lands on the page, worst %.1f px" % worst)
