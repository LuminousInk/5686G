extends RefCounted

# Ready-made plans, rows built by holding place, one-press repairs and the settlement readout.
const Build = preload("res://tests/build_checks.gd")
const SPOT := Vector3(-4,0,-27)


static func run(game, check: Callable) -> void:
	var yard = game.yard
	var hand = yard.hand
	var p: FPSController = game.player
	var tree: SceneTree = game.get_tree()
	var kept: Dictionary = game.saves.snapshot()
	for id in BuildKits.PLANS:
		yard.clear()
		yard.edit.stock.clear()
		await tree.physics_frame
		p.position = SPOT+Vector3(0,.003,5)
		await tree.physics_frame
		var metal: int = game.bag.count("metal_scrap")
		var rows: int = BuildKits.PLANS[id].rows.size()
		var ok: bool = yard.place(id,SPOT) and yard.placed.size()==rows and metal-game.bag.count("metal_scrap")==int(yard.specs[id].cost.metal_scrap)
		ok = ok and yard.edit.settle()==0 and yard.placed.size()==rows
		for wire in BuildKits.PLANS[id].get("wires",[]):
			var end: Vector3 = BuildKits.rows(id,SPOT,0)[wire[1]][1]
			ok = ok and yard.placed[end].get_meta("powered",false)
		ok = ok and not yard.place(id,SPOT)
		check.call(ok and yard.edit.undo() and yard.placed.is_empty() and game.bag.count("metal_scrap")==metal,"%s goes up whole, stands and undoes in one step" % yard.specs[id].name)

	# A second shack lines up with the first and shares its wall.
	yard.clear()
	await tree.physics_frame
	var ok: bool = yard.place("kit_shack",SPOT)
	await tree.physics_frame
	p.position = SPOT+Vector3(4,.003,5.5)
	yard.select(yard.IDS.find("kit_shack"))
	hand.turn = 0.0
	Build.look_at(p,SPOT+Vector3(4.2,.9,0))
	yard.preview()
	ok = ok and hand.snapped and hand.at==SPOT+Vector3(4,0,0) and yard.preview(true)
	check.call(ok and yard.placed.size()==BuildKits.PLANS.kit_shack.rows.size()*2-2 and yard.edit.settle()==0,"a second shack joins the first and shares the wall between")
	yard.select(-1)

	# Everything damaged is repaired together, and one undo gives it back.
	var worn := [yard.placed.keys()[0],yard.placed.keys()[5]]
	for point in worn:
		yard.placed[point].set_meta("hp",20)
	ok = BuildFacts.worn(yard)==2 and yard.edit.mend()==2 and BuildFacts.worn(yard)==0 and yard.edit.undo() and BuildFacts.worn(yard)==2
	var stock: Dictionary = game.bag.stock.duplicate()
	for key in InventoryState.RESOURCES:
		game.bag.stock[key] = 0
	ok = ok and yard.edit.mend()==0 and BuildFacts.worn(yard)==2
	game.bag.stock = stock
	check.call(ok,"fix all repairs what it can afford and undoes in one step")
	var words := BuildFacts.status(yard).map(func(part): return part[0])
	check.call("BEDS 2" in words and "2 DAMAGED" in words,"the readout counts beds and damage")

	# Hold place and sweep along: a fence grows one panel at a time, and never runs on by itself.
	yard.clear()
	await tree.physics_frame
	p.position = SPOT+Vector3(0,.003,5)
	yard.select(yard.IDS.find("fence"))
	hand.turn = 0.0
	Build.look_at(p,SPOT+Vector3(-3,.6,0))
	await tree.physics_frame
	ok = yard.preview(true) and hand.pull
	for i in 40:
		await tree.physics_frame
	ok = ok and yard.placed.size()==1
	for i in 60:
		Build.look_at(p,SPOT+Vector3(-3+i*.1,.6,0))
		await tree.physics_frame
	var count: int = yard.placed.size()
	hand.pull = false
	for i in 20:
		Build.look_at(p,SPOT+Vector3(3+i*.1,.6,0))
		await tree.physics_frame
	var line := {}
	for point in yard.placed:
		line[snappedf(point.z,.1)] = true
	check.call(ok and count in [3,4] and yard.placed.size()==count and line.size()==1,"holding place builds a straight row and stops on release (%d)" % count)
	yard.select(-1)

	# Walk onto a foundation without jumping, but not up anything else that tall.
	yard.clear()
	await tree.physics_frame
	p.position = SPOT+Vector3(0,.003,4)
	await tree.physics_frame
	ok = yard.place("foundation",SPOT)
	await tree.physics_frame
	await Build.walk(game,SPOT,90)
	ok = ok and absf(p.position.y-.6)<.03
	yard.clear()
	p.position = SPOT+Vector3(0,.003,4)
	await tree.physics_frame
	ok = ok and yard.place("bed",SPOT)
	await tree.physics_frame
	await Build.walk(game,SPOT,90)
	check.call(ok and p.position.y<.1,"a foundation is one step up")
	yard.clear()
	game.saves.restore(JSON.stringify(kept,"",true,true))
	await tree.physics_frame
