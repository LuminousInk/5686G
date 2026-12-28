extends RefCounted

# How hostiles think: turns, flanks, cover, search, nerve, fair shots, honest charges, and fights away from the yard.
# Time runs ten to one here with the same step, so a minute of raid costs a few seconds.
const POST := Vector3(3,.003,14)
static var game
static var tree: SceneTree


static func run(session, check: Callable) -> void:
	game = session
	tree = game.get_tree()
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
	await charge(check)
	await jam(check)
	await friends(check)
	await away(check)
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
	var kinds := ["raider","ghoul","security_bot","skitter","stalker","marauder","dragoon","tyrant","heavy"]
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


static func away(check: Callable) -> void:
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
	game.player.position = POST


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
	fight.end()
	car.exit_vehicle()
	await tree.physics_frame
