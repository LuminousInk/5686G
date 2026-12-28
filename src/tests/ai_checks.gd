extends RefCounted

# How hostiles think: turns, flanks, cover, search, nerve, fair shots, honest charges, and fights away from the yard.
# Time runs ten to one here with the same step, so a minute of raid costs a few seconds.
const POST := Vector3(3,.003,14)
static var game
static var tree: SceneTree


static func run(session, check: Callable) -> void:
	game = session
	tree = game.get_tree()
	# No raid starts before the fresh yard's lanes are on the map, and that takes real time.
	var gate: Dictionary = game.yard.defense.lanes[0]
	var wave = game.yard.defense
	for i in 200:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(wave.get_world_3d().navigation_map,wave.ground(gate.entry),wave.ground(gate.end),true)
		if path.size()>1 and path[-1].distance_to(wave.ground(gate.end))<.05:
			break
		OS.delay_msec(10)
		await tree.physics_frame
	hurry(10)
	await tree.physics_frame
	if game.targets.has(game.dummy):
		game.targets.erase(game.dummy)
		game.dummy.queue_free()
	# Enemies alone are measured here, not the defenders who shoot at them.
	game.people.armed = false
	seed(41)
	await lanes(check)
	await rifles(check)
	await search(check)
	await nerve(check)
	await slugs(check)
	await barrels(check)
	await charge(check)
	await jam(check)
	await friends(check)
	await preload("res://tests/field_checks.gd").run(game,check)
	game.player.position = POST
	hurry(1)


static func hurry(times: int) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = 60*times
	Engine.max_physics_steps_per_frame = 8*times


static func raid(groups: Array, at := POST, filter := []) -> bool:
	game.hp = game.progress.max_hp()
	game.invincible = true
	game.player.move(Vector2.ZERO)
	game.player.velocity = Vector3.ZERO
	game.player.position = at
	return game.yard.defense.start_custom(groups,filter,"drill")


static func stop() -> void:
	for enemy in game.yard.defense.attackers.duplicate():
		if is_instance_valid(enemy):
			game.hurt(enemy,99999)
	for i in 3:
		await tree.physics_frame
	Slugs.of(game).clear()
	game.invincible = false


# A fixed block nobody's map knows about.
static func block(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	game.add_child(body)
	return body


static func lone(id: String, at: Vector3) -> CharacterBody3D:
	var enemy: CharacterBody3D = game.spawn_enemy(id,at)
	for pair in [["path",PackedVector3Array()],["wait",0],["next",1],["repath",0],["attack",0],["pursuing",true]]:
		enemy.set_meta(pair[0],pair[1])
	return enemy


static func remove(enemy: CharacterBody3D) -> void:
	game.targets.erase(enemy)
	enemy.free()


static func lanes(check: Callable) -> void:
	var wave = game.yard.defense
	var kinds := ["raider","ghoul","security_bot","skitter","stalker","marauder","dragoon","tyrant","heavy","gandy"]
	for lane in 3:
		var done := [""]
		var note := func(label: String): done[0] = label
		wave.raid_done.connect(note)
		var before: int = wave.completed
		var ok: bool = raid(kinds.map(func(id): return {"enemy_id":id,"count":1}),POST,[lane])
		ok = ok and wave.attackers.all(func(e): return e.get_meta("lane")==lane)
		var got := {}
		for i in 3600:
			await tree.physics_frame
			for enemy in wave.attackers:
				var brain = enemy.get_node("Brain")
				var gap: float = enemy.position.distance_to(game.player.position)
				if brain.eyes.sees and gap<(5.0 if brain.melee else brain.spec.range) and (brain.windup>=0 or brain.ploy.step>=0 or brain.legs.airborne()):
					got[enemy.get_meta("enemy")] = true
			if got.size()==kinds.size():
				break
		var late := kinds.filter(func(id): return not got.has(id))
		var limits: bool = wave.squad.peak.claws<=Squad.CLAWS and wave.squad.peak.guns<=Squad.GUNS+1
		check.call(ok and late.is_empty(),"%s: every kind comes to grips with the player%s" % [wave.lanes[lane].name,"" if late.is_empty() else ", not "+str(late)])
		check.call(limits,"%s: turns are kept, claws %.1f rifles %d" % [wave.lanes[lane].name,wave.squad.peak.claws,wave.squad.peak.guns])
		await stop()
		check.call(done[0]=="drill" and wave.completed==before and not wave.active,"%s: a scripted raid reports back and leaves the wave count alone" % wave.lanes[lane].name)
		wave.raid_done.disconnect(note)


static func rifles(check: Callable) -> void:
	raid([{"enemy_id":"raider","count":4}],POST,[2])
	var wave = game.yard.defense
	var kinds := {}
	var hear := func(_actor, kind): kinds[kind] = true
	Squad.said.connect(hear)
	var widest := 0.0
	var hidden := 0
	for i in 2400:
		await tree.physics_frame
		var angles := []
		for enemy in wave.attackers:
			var brain = enemy.get_node("Brain")
			var way: Vector3 = enemy.position-game.player.position
			if way.length()<20:
				angles.append(atan2(way.x,way.z))
			if brain.ploy.step==2 and brain.ploy.cover and brain.ploy.cover.hides(enemy.position,game.player.position):
				hidden += 1
		for a in angles:
			for b in angles:
				widest = maxf(widest,absf(angle_difference(a,b)))
		if widest>1.2 and hidden>30:
			break
	Squad.said.disconnect(hear)
	check.call(widest>1.2 and kinds.has("flanking"),"raiders come from two sides at once, %.0f degrees apart" % rad_to_deg(widest))
	check.call(hidden>30,"raiders reload behind something solid")
	await stop()


static func search(check: Callable) -> void:
	raid([{"enemy_id":"ghoul","count":3}],POST,[2])
	var wave = game.yard.defense
	for i in 900:
		await tree.physics_frame
		if wave.squad.fresh==0:
			break
	var seen: bool = wave.squad.fresh==0
	# Gone, without a sound, behind the shed.
	game.player.position = Vector3(-2,.003,-14)
	await tree.physics_frame
	var known: Vector3 = wave.squad.known
	for enemy in wave.attackers:
		enemy.get_node("Brain").eyes.sees = false
	var honest := true
	for i in 90:
		await tree.physics_frame
		honest = honest and (wave.squad.known.is_equal_approx(known) or wave.squad.fresh<10)
	var looked := false
	var again := false
	for i in 3000:
		await tree.physics_frame
		looked = looked or wave.attackers.any(func(e): return e.get_node("Brain").ploy.hunting)
		again = looked and wave.squad.fresh==0
		if again:
			break
	check.call(seen and honest,"out of sight, they only know where the player was")
	check.call(looked and again,"they search and find the player again")
	await stop()


static func nerve(check: Callable) -> void:
	raid([{"enemy_id":"raider","count":3}],POST,[2])
	var wave = game.yard.defense
	for i in 700:
		await tree.physics_frame
		if wave.squad.fresh==0 and i>400:
			break
	for i in 2:
		game.hurt(wave.attackers[0],999)
		await tree.physics_frame
	var last: CharacterBody3D = wave.attackers[-1]
	check.call(last.get_node("Brain").ploy.fear>0,"the last raider's nerve breaks")
	await stop()
	raid([{"enemy_id":"marauder","count":2}],POST,[2])
	for i in 20:
		await tree.physics_frame
	game.hurt(wave.attackers[0],999)
	await tree.physics_frame
	check.call(wave.attackers[0].get_node("Brain").rage,"a mutant left alone gets worse")
	await stop()


# The same gunner at the same range, against a target that stands and one that keeps changing its mind.
static func slugs(check: Callable) -> void:
	var taken := []
	var shield: int = game.progress.max_hp()
	for moving in [false,true]:
		game.player.position = Vector3(0,.003,26)
		var foe := lone("heavy",Vector3(0,.003,14))
		var total := 0
		for i in 900:
			game.hp = shield
			if moving:
				game.player.move(Vector2(1 if i/34%2 else -1,0))
			else:
				game.player.move(Vector2.ZERO)
			foe.get_node("Brain").act()
			await tree.physics_frame
			total += shield-game.hp
		taken.append(total)
		remove(foe)
		Slugs.of(game).clear()
	game.player.move(Vector2.ZERO)
	game.hp = shield
	check.call(taken[0]>40 and taken[1]<taken[0]*.6,"slow slugs punish standing still, %d against %d on the move" % taken)


# A thrown barrel is beaten by walking away from it, and by shooting it while it is still over his head.
static func barrels(check: Callable) -> void:
	var taken := []
	var shield: int = game.progress.max_hp()
	for moving in [false,true]:
		game.player.position = Vector3(0,.003,28)
		var foe := lone("gandy",Vector3(0,.003,14))
		var brain = foe.get_node("Brain")
		brain.ploy.supply = 0
		var total := 0
		for i in 210:
			game.hp = shield
			game.player.move(Vector2(1,0) if moving and brain.ploy.step<0 and brain.ploy.supply>0 and game.player.position.x<5 else Vector2.ZERO)
			brain.act()
			await tree.physics_frame
			total += shield-game.hp
		taken.append(total)
		remove(foe)
	check.call(taken[0]>=8 and taken[1]==0,"a gandy's barrel hits whoever stands still and misses whoever moves, %d and %d" % taken)
	game.player.position = Vector3(0,.003,28)
	game.hp = shield
	var foe := lone("gandy",Vector3(0,.003,14))
	var brain = foe.get_node("Brain")
	brain.ploy.supply = 0
	for i in 120:
		brain.act()
		await tree.physics_frame
		if brain.ploy.step==0 and brain.ploy.left<40:
			game.hurt(foe,45)
			break
	await tree.physics_frame
	await tree.physics_frame
	check.call(int(foe.get_meta("hp"))<240-45-60 and not brain.ploy.barrel and game.hp==shield,"shooting the barrel over its head sets it off up there (%d left)" % int(foe.get_meta("hp")))
	remove(foe)
	game.player.move(Vector2.ZERO)


static func charge(check: Callable) -> void:
	var hurt := []
	var dazed := 0.0
	var wall := block(Vector3(0,1.5,34),Vector3(8,3,1))
	for dodge in [false,true]:
		game.hp = game.progress.max_hp()
		game.player.position = Vector3(0,.003,28)
		await tree.physics_frame
		var foe := lone("tyrant",Vector3(0,.003,15))
		var brain = foe.get_node("Brain")
		brain.ploy.roared = true
		foe.rotation.y = PI
		var hp: int = game.hp
		for i in 260:
			brain.act()
			# Step off the line once it has set its feet.
			game.player.move(Vector2(1,0) if dodge and brain.ploy.step==2 and game.player.position.x<3.4 else Vector2.ZERO)
			await tree.physics_frame
			dazed = maxf(dazed,brain.open)
			if brain.ploy.step==4:
				break
		hurt.append(hp-game.hp)
		remove(foe)
	game.player.move(Vector2.ZERO)
	wall.queue_free()
	game.hp = game.progress.max_hp()
	check.call(hurt[0]>20 and hurt[1]==0,"a Tyrant's charge can be sidestepped, %d against %d" % hurt)
	check.call(dazed==2.0,"a Tyrant that meets a wall lies open")


# A wall nobody's map shows, across the way in.
static func jam(check: Callable) -> void:
	var wall := block(Vector3(0,1.5,36),Vector3(4,3,.6))
	raid([{"enemy_id":"ghoul","count":1},{"enemy_id":"heavy","count":1}],POST,[2])
	var wave = game.yard.defense
	var past := 0
	for i in 2400:
		await tree.physics_frame
		past = wave.attackers.filter(func(e): return e.position.z<34).size()
		if past==2:
			break
	check.call(past==2,"nobody stays stuck behind a new wall")
	wall.queue_free()
	await stop()


static func friends(check: Callable) -> void:
	if not "allies" in game:
		check.call(true,"no allies in this build")
		return
	var guard := block(Vector3(0,1,24),Vector3(.7,2,.7))
	guard.set_meta("hp",60)
	game.allies.append(guard)
	raid([{"enemy_id":"ghoul","count":2}],Vector3(3,.003,2),[2])
	for i in 1500:
		await tree.physics_frame
		if int(guard.get_meta("hp"))<60:
			break
	check.call(int(guard.get_meta("hp"))<60,"hostiles go for a nearer friend on the way")
	game.allies.erase(guard)
	guard.queue_free()
	await stop()
