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
	game.yard.remove_piece(Vector3(12,0,4))
	var loaded: bool = saves.load_game()
	check.call(loaded and before==saves.snapshot(),"exact transform, inventory, quest and buildings")
	check.call(game.rounds==int(before.runtime.rounds) and game.ap==int(before.runtime.ap) and game.rounds!=3 and game.ap!=41,"magazine ammo and AP restored")
	await game.get_tree().physics_frame
	check.call(saves.load_game() and before==saves.snapshot(),"second load identical")
	await game.get_tree().physics_frame
	check.call(game.yard.placed.size()==8 and game.yard.get_child_count()==10 and game.yard.placed[Vector3(14,0,2)].has_node("VisualRoot/YawPivot/PitchPivot"),"eight live structures after reload")
	check.call(game.ticket.quest.flags.has("shared_schedule_promised") and game.ticket.pilot.visible and game.bag.count("caps")==17,"quest retained without second reward")
	game.player.position = Vector3(-10,.003,-16)
	game.player.camera.rotation.x = 0
	await game.get_tree().physics_frame
	check.call(not game.interact() and game.bag.count("ammo")==32 and game.looted.has("locker"),"no duplicate locker loot after load")
	check.call(game.audio.counts.get("combat.gunshot")==4 and game.audio.counts.get("trade.cap")==4 and game.audio.counts.get("build.snap")==8 and game.audio.unresolved.has("combat.reload") and game.audio.synthesized.has("combat.reload"),"SFX hooks retain missing-asset diagnostics with original fallback")
	game.player.position = Vector3(26,.003,0)
	check.call(game.interact() and game.destination.boxes.has("I20Asphalt") and game.destination.player.size()==3,"I-20 metadata gate")
	game.player.position = Vector3(14,.003,5)
	var defense = game.yard.defense
	var shots: int = defense.shots
	check.call(defense.start_wave() and defense.attackers[0].get_meta("enemy")=="super_mutant_skirmisher","saved progress selects skirmishers")
	check.call(not saves.save_game() and FileAccess.get_file_as_string(saves.slot)==text,"wave cannot overwrite checkpoint")
	for i in 540:
		await game.get_tree().physics_frame
		if not defense.active:
			break
	check.call(defense.completed==2 and defense.shots-shots==9 and game.hp==93,"restored turret defeats skirmisher wave")
	if path.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.slot))
