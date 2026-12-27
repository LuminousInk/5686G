extends RefCounted

# The Tyrant ignores small hits, reels at each lost quarter, claws from its own reach, breaks walls and shoves back at a truck.


static func run(game, check: Callable) -> void:
	var yard = game.yard
	var tree: SceneTree = game.get_tree()
	var home := Vector3(9,0,-21)
	game.player.position = Vector3(11,.003,-24)
	await tree.physics_frame
	var ok: bool = yard.place("barricade",home)
	var beast = game.spawn_enemy("tyrant",home+Vector3(0,.003,1.9))
	for pair in [["lane",0],["wait",0],["next",9],["repath",99],["attack",0],["path",PackedVector3Array()]]:
		beast.set_meta(pair[0],pair[1])
	var brain = beast.get_node("Brain")
	var full: int = game.enemies.tyrant.max_hp
	var wall: int = yard.placed[home].get_meta("hp")
	yard.defense.advance(beast)
	check.call(ok and yard.placed[home].get_meta("hp")==wall-22,"a beast claws the wall in front of it")
	yard.remove_piece(home)
	game.hurt(beast,10)
	ok = brain.stagger==0
	game.hurt(beast,full/4)
	ok = ok and brain.stagger==40 and beast.get_meta("state")=="stagger"
	brain.stagger = 0
	game.hurt(beast,10)
	check.call(ok and brain.stagger==0,"a beast reels once for each lost quarter")
	# Its claws land from 3 m, on the beat of the swing.
	game.player.position = beast.position+Vector3(0,0,3)
	await tree.physics_frame
	var hp: int = game.hp
	for i in 20:
		brain.act()
	ok = game.hp==hp
	brain.act()
	check.call(ok and game.hp<hp,"a beast's claw lands on its beat")
	game.hp = hp
	# A truck at speed is stopped, and the beast is moved but not thrown.
	var car = game.car
	var truck: Transform3D = car.global_transform
	var held: bool = car.freeze
	car.freeze = false
	car.global_transform = Transform3D(Basis.IDENTITY,beast.position+Vector3(0,.4,3.6))
	car.linear_velocity = Vector3(0,0,-12)
	var ram: TruckRam = car.ram
	for i in 12:
		await tree.physics_frame
		if ram.thrown.has(beast):
			break
	check.call(ram.thrown.has(beast) and ram.thrown[beast].length()<6 and car.linear_velocity.length()<6.5,"a beast stops a charging truck")
	car.linear_velocity = Vector3.ZERO
	car.freeze = held
	car.global_transform = truck
	var xp: int = game.progress.xp if "xp" in game.progress else 0
	game.hurt(beast,full)
	check.call(beast.get_meta("state")=="dead" and not game.targets.has(beast) and beast.collision_layer==0 and (not "xp" in game.progress or game.progress.xp!=xp),"a beast dies and pays")
	beast.queue_free()
	await tree.physics_frame
