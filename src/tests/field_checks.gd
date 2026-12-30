extends RefCounted

# Fights away from the yard, run by ai_checks.gd at its pace.
static var game
static var tree: SceneTree


static func run(session, check: Callable) -> void:
	game = session
	tree = game.get_tree()
	game.player.position = Vector3(150,1.2,36)
	for i in 40:
		await tree.physics_frame
	game.invincible = true
	var heard := []
	var fight := Skirmish.begin(game,[{"enemy":"skitter","at":Vector3(148,.5,80)},{"enemy":"raider","at":Vector3(151,.5,78)},{"enemy":"stalker","at":Vector3(153,.5,80)}],Vector3(150,0,62),34)
	fight.alerted.connect(func(): heard.append("alerted"))
	fight.cleared.connect(func(): heard.append("cleared"))
	for enemy in fight.attackers:
		enemy.rotation.y = PI
	for i in 60:
		await tree.physics_frame
	var calm: bool = heard.is_empty() and fight.attackers.all(func(e): return e.position.distance_to(e.get_node("Brain").ploy.home)<7)
	var grounded: bool = fight.attackers.all(func(e): return absf(e.position.y-fight.foot(e.position).y)<.1)
	game.hurt(fight.attackers[0],1)
	var close := false
	for i in 1800:
		await tree.physics_frame
		close = fight.attackers.any(func(e): return e.position.distance_to(game.player.position)<5)
		if close:
			break
	var xp: int = game.progress.xp if "xp" in game.progress else 0
	for enemy in fight.attackers.duplicate():
		game.hurt(enemy,999)
	for i in 3:
		await tree.physics_frame
	check.call(calm and grounded,"a field fight waits with its feet on the ground")
	check.call(close and heard==["alerted","cleared"] and (not "xp" in game.progress or game.progress.xp>xp),"a field fight wakes, closes in and clears")
	fight.end()
	await tree.physics_frame
	check.call(Skirmish.everyone(game).is_empty(),"a finished field fight leaves nothing behind")
	game.invincible = false
	await truck(check)


# In the field as in the yard, a manned truck is what they go for.
static func truck(check: Callable) -> void:
	var car = game.car
	car.global_transform = Transform3D(Basis.IDENTITY,Vector3(150,game.town.streets.height(150,40)+.6,40))
	car.linear_velocity = Vector3.ZERO
	game.player.position = car.position+Vector3(2,.2,0)
	for i in 30:
		await tree.physics_frame
	var aboard: bool = car.enter_vehicle()
	var hull: int = car.hp
	var fight := Skirmish.begin(game,[{"enemy":"ghoul","at":Vector3(149,.5,62)},{"enemy":"raider","at":Vector3(152,.5,64)}],Vector3(150,0,55),34)
	fight.squad.rouse(car.position)
	for i in 1800:
		await tree.physics_frame
		if car.hp<hull:
			break
	check.call(aboard and car.hp<hull,"field hostiles go for a manned truck")
	# The engine aborts when it quits with a map still baking on its worker thread.
	for i in 600:
		if fight.region.navigation_mesh:
			break
		await tree.create_timer(.05).timeout
	check.call(paired(fight.region.navigation_mesh),"field navigation contains no multiply joined edges")
	fight.end()
	car.exit_vehicle()
	await tree.physics_frame


# Three faces sharing a single edge produce ambiguous paths at a road cut.
static func paired(mesh: NavigationMesh) -> bool:
	if not mesh or mesh.get_polygon_count()<1:
		return false
	var edges := {}
	for i in mesh.get_polygon_count():
		var face := mesh.get_polygon(i)
		for j in face.size():
			var a := face[j]
			var b := face[(j+1)%face.size()]
			var key := Vector2i(mini(a,b),maxi(a,b))
			edges[key] = edges.get(key,0)+1
			if a==b or edges[key]>2:
				return false
	return true
