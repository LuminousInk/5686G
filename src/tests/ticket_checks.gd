extends RefCounted
const Talk = preload("res://tests/talker.gd")


static func run(game, check: Callable) -> void:
	var t = game.ticket
	var player: FPSController = game.player
	player.position = Vector3(-8,.003,-15)
	player.camera.rotation.x = -.36
	await game.get_tree().physics_frame
	check.call(game.interact() and "NAME" not in game.modal and game.conversation.active,"Ticket ray opens a talk")
	check.call(Talk.says(game,"I rode shotgun") and game.story.was("gunhand"),"background remembered")
	check.call(Talk.says(game,"I'll read your tag") and t.quest.stage=="inspect","accept job")
	t.close()
	check.call(game.interact() and Talk.says(game,"What am I looking for") and t.quest.flags.has("pilot_light_job_taken"),"flag survives reopening")
	t.close()
	check.call(game.interact() and Talk.says(game,"selling") and t.shopping,"stock branch")
	check.call(t.choose(1) and game.bag.count("caps")==15,"review before purchase")
	check.call(t.choose(1) and game.bag.count("caps")==7 and t.merchant.count("caps")==158,"buy with caps")
	check.call(not t.trade("food",1,true) and not t.trade("ammo",-1,true) and not t.trade("ammo",9223372036854775807,false),"reject debt and overflow")
	check.call(t.trade("food",1,false) and game.bag.count("caps")==15,"sell with caps")
	t.close()
	player.position = Vector3(-1.95,.003,-14)
	player.rotation.y = -PI/2
	player.camera.rotation.x = 0
	await game.get_tree().physics_frame
	check.call(game.interact() and t.quest.stage=="report" and "6:40" in game.modal,"read locomotive marker")
	t.close()
	player.position = Vector3(-8,.003,-15)
	player.rotation.y = 0
	player.camera.rotation.x = -.36
	await game.get_tree().physics_frame
	check.call(game.interact() and Talk.says(game,"The tag's been punched") and Talk.says(game,"They take turns") and t.quest.stage=="shared_schedule" and t.pilot.visible,"power restored")
	check.call(not game.story.apply("pilot_share") and game.bag.count("caps")==45,"terminal reward once")
	t.close()
	check.call(game.interact() and Talk.says(game,"How's the power") and "turns" in game.modal,"aftermath remembers choice")
	t.close()
