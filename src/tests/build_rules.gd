extends RefCounted

# Undo cannot heal an assault or build through a truck, a wave won at the wheel is saved, and the bar stays readable.
const At := preload("res://tests/build_checks.gd")


static func run(game, check: Callable) -> void:
	await undo(game,check)
	await stunned(game,check)
	looks(game,check)
	await ghost(game,check)
	await words(game,check)
	await owed(game,check)


static func undo(game, check: Callable) -> void:
	var yard = game.yard
	var tree: SceneTree = game.get_tree()
	var spot := Vector3(8,0,-24)
	var post := Vector3(9,0,-21)
	game.player.position = Vector3(11,.003,-24)
	await tree.physics_frame
	yard.edit.history.clear()
	var ok: bool = yard.place("wall",spot) and yard.place("barricade",post)
	yard.damage(spot,150)
	var metal: int = game.bag.count("metal_scrap")
	ok = ok and not yard.edit.undo() and yard.placed[spot].get_meta("hp")==50 and yard.placed.has(post) and game.bag.count("metal_scrap")==metal
	yard.damage(post,9999)
	check.call(ok and not yard.edit.undo() and not yard.placed.has(post) and game.bag.count("metal_scrap")==metal,"undo never takes back damage")
	# Park where a scrapped wall stood.
	var truck: Transform3D = game.car.global_transform
	yard.edit.scrap(spot)
	game.car.global_position = spot
	for i in 3:
		await tree.physics_frame
	ok = not yard.edit.undo() and not yard.placed.has(spot) and game.message=="Something is in the way"
	game.car.global_transform = truck
	for i in 3:
		await tree.physics_frame
	check.call(ok and yard.edit.undo() and yard.placed[spot].get_meta("hp")==50,"undo waits for a parked truck to leave")
	ok = yard.place("fence",post)
	var fill: int = game.bag.limit("metal_scrap")-game.bag.count("metal_scrap")
	game.bag.exchange({"metal_scrap":fill})
	ok = ok and not yard.edit.undo() and game.message=="No room for the refund"
	game.bag.exchange({"metal_scrap":-fill})
	check.call(ok and yard.edit.undo() and not yard.placed.has(post),"a full bag is named as the reason")


static func stunned(game, check: Callable) -> void:
	var yard = game.yard
	var post := Vector3(9,0,-21)
	game.player.position = Vector3(11,.003,-24)
	await game.get_tree().physics_frame
	var ok: bool = yard.place("barricade",post)
	var enemy = game.spawn_enemy("ghoul",post+Vector3(0,.003,.9))
	for pair in [["lane",0],["wait",0],["next",9],["repath",99],["attack",0],["path",PackedVector3Array()]]:
		enemy.set_meta(pair[0],pair[1])
	var health: int = yard.placed[post].get_meta("hp")
	game.hurt(enemy,5)
	var players: Array = enemy.find_children("*","AnimationPlayer",true,false)
	if players:
		players[0].advance(.1)
		var before: float = players[0].current_animation_position
		game.hurt(enemy,5)
		check.call(before>.09 and players[0].current_animation_position<.01,"a second hit restarts the flinch")
	for i in 11:
		yard.defense.advance(enemy)
	ok = ok and yard.placed[post].get_meta("hp")==health
	yard.defense.advance(enemy)
	check.call(ok and yard.placed[post].get_meta("hp")<health,"a stunned hostile leaves the wall alone until it recovers")
	game.targets.erase(enemy)
	enemy.free()
	yard.remove_piece(post)
	yard.edit.history.clear()


static func looks(game, check: Callable) -> void:
	var yard = game.yard
	var top := 0.0
	for mesh: MeshInstance3D in game.get_parent().get_node("Rails").find_children("*","MeshInstance3D",true,false):
		var box: AABB = mesh.global_transform*mesh.get_aabb()
		if Vector2(box.get_center().x,box.get_center().z).length()<31 and box.end.y<.5:
			top = maxf(top,box.end.y)
	check.call(top>0 and BuildBook.SIZE.floor.y>top+.015,"floors cover the rails")
	var seen := {}
	for i in 3:
		seen[yard.skin.quilt("wall",Vector3(i*2,.18,5))] = true
	var art := ResourceLoader.exists("res://archive/build/wall_b.gltf")
	check.call(seen.size()==(3 if art else 1) and yard.skin.quilt("fence",Vector3.ZERO)=="fence","neighbouring walls differ")
	var lamp := StaticBody3D.new()
	yard.add_child(lamp)
	yard.skin.dress(Visuals.pivot(lamp,"VisualRoot"),"light",Vector3.ZERO)
	yard.grid.attach(lamp,"light")
	var lens = lamp.get_node("VisualRoot").find_child("Lens",true,false)
	var ok: bool = not lens or lens.material_override==yard.grid.dull()
	lamp.set_meta("powered",true)
	yard.grid.show_state(lamp)
	check.call(ok and (not lens or lens.material_override==null),"a dead lamp has a dark lens")
	lamp.free()


static func ghost(game, check: Callable) -> void:
	var yard = game.yard
	var p: FPSController = game.player
	p.position = Vector3(12,.003,-16)
	p.rotation.y = .3
	p.camera.rotation.x = -.45
	yard.select(yard.IDS.find("bed"))
	yard.hand.free = true
	var steps := []
	var last := Vector3.INF
	for i in 50:
		p.rotation.y -= .006
		await game.get_tree().physics_frame
		if i>20:
			steps.append(yard.ghost.goal.origin.distance_to(last))
		last = yard.ghost.goal.origin
	yard.hand.free = false
	steps.sort()
	check.call(steps[0]>.7*steps[15] and steps[-1]<1.3*steps[15],"the ghost keeps pace with a steady turn")


static func words(game, check: Callable) -> void:
	var yard = game.yard
	var window: Window = game.get_tree().root
	var old := window.size
	var scale := window.content_scale_size
	var ok := true
	window.content_scale_size = Vector2i.ZERO
	yard.select(yard.IDS.find("auto_turret"))
	for touch in [false,true]:
		Front.touch = touch
		for shape in [Vector2i(1600,720),Vector2i(1280,720),Vector2i(1024,768)]:
			window.size = shape
			await game.get_tree().process_frame
			yard.hint = "Click to place\nOn an attack lane"
			game.hud.update_info(game)
			var text: Rect2 = game.hud.labels.prompt.get_rect()
			var bar = yard.bar
			ok = ok and bar.size==Vector2(shape) and text.end.y<bar.box.position.y and text.size.y>30*bar.unit() and bar.box.end.x<=shape.x
			ok = ok and bar.tabs.all(func(tab): return not tab.intersects(text)) and bar.column.size.x>300*bar.unit()
			ok = ok and (not touch or (bar.tabs[0].size.y>=56*bar.unit() and bar.cell()>=100*bar.unit()))
	Front.touch = false
	yard.select(-1)
	window.size = old
	window.content_scale_size = scale
	await game.get_tree().process_frame
	check.call(ok,"build prompts stay clear of the bar on wide, 16:9 and 4:3 screens")


static func owed(game, check: Callable) -> void:
	var saves = game.saves
	var slot: String = saves.slot
	saves.slot = "user://owed_test.json"
	game.car.driving = true
	saves.checkpoint()
	saves.settle()
	var ok: bool = saves.owed and not FileAccess.file_exists(saves.slot)
	game.car.driving = false
	saves.settle()
	check.call(ok and not saves.owed and FileAccess.file_exists(saves.slot),"a wave won at the wheel is saved once the driver gets out")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.slot))
	saves.slot = slot
