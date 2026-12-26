extends RefCounted


static func run(game, check: Callable) -> void:
	var t = game.ticket
	var player: FPSController = game.player
	player.position = Vector3(-8,.003,-15)
	player.camera.rotation.x = -.36
	await game.get_tree().physics_frame
	check.call(game.interact() and t.choices.has("offer"),"Ticket ray and guarded offer")
	check.call(t.choose(2) and t.shopping,"stock branch")
	check.call(t.choose(1) and game.bag.count("caps")==15,"review before purchase")
	check.call(t.choose(1) and game.bag.count("caps")==7 and t.merchant.count("caps")==158,"buy with caps")
	check.call(not t.trade("stim",1,true) and not t.trade("ammo",-1,true) and not t.trade("ammo",9223372036854775807,false),"reject debt and overflow")
	check.call(t.trade("stim",1,false) and game.bag.count("caps")==15,"sell with caps")
	t.close()
	check.call(game.interact() and t.choose(1) and t.choose(1) and t.quest.stage=="inspect","accept job")
	t.close()
	check.call(game.interact() and t.choices.has("waiting") and t.quest.flags.has("pilot_light_job_taken"),"flag survives reopening")
	t.close()
	player.position = Vector3(-1.95,.003,-14)
	player.rotation.y = -PI/2
	player.camera.rotation.x = 0
	await game.get_tree().physics_frame
	check.call(game.interact() and t.quest.stage=="report","read locomotive marker")
	player.position = Vector3(-8,.003,-15)
	player.rotation.y = 0
	player.camera.rotation.x = -.36
	await game.get_tree().physics_frame
	check.call(game.interact() and t.choose(1) and t.choose(3) and t.quest.stage=="shared_schedule" and t.pilot.visible,"power restored")
	check.call(not t.quest.advance("pilot_share",game.bag) and game.bag.count("caps")==45,"terminal reward once")
	t.close()
	check.call(game.interact() and t.choose(1) and "rotation" in game.modal,"aftermath remembers choice")
	t.close()
