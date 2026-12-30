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
	await preload("res://tests/ai_lane_checks.gd").run(game,tree,check,raid,stop)
	await rifles(check)
	await search(check)
	await spotted_mid_search(check)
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
	await preload("res://tests/ai_lane_checks.gd").search(game,tree,check,raid,stop)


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
	var both_committed := true
	var both_exceptions := true
	var actual_dodge := 0.0
	# Use a real collidable Person, never change a person's collision layer.
	var bystander: Person
	var first = game.people.here.values()[0] if not game.people.here.is_empty() else null
	if first is Person and first.collision_layer!=0:
		bystander = first
	else:
		var ids: Array = game.people.here.keys()
		ids.sort()
		for id in ids:
			var candidate = game.people.here[id]
			if candidate is Person and candidate.collision_layer!=0:
				bystander = candidate
				break
	if not is_instance_valid(bystander):
		check.call(false,"a Tyrant's charge can be sidestepped, fixture has no collidable Person")
		check.call(false,"a Tyrant that meets a wall lies open, fixture has no collidable Person")
		return
	var home := bystander.global_transform
	var yaw: float = game.player.rotation.y
	var wall := block(Vector3(0,1.5,34),Vector3(8,3,1))
	for dodge in [false,true]:
		game.hp = game.progress.max_hp()
		# Each trial starts from the same ordinary input state, not the previous one.
		game.player.move(Vector2.ZERO)
		game.player.velocity = Vector3.ZERO
		game.player.jump_requested = false
		game.player.jump_wait = 0
		game.player.crouch(false)
		game.player.rotation.y = 0.
		game.player.position = Vector3(0,.003,28)
		# Before charge commitment the Person would legitimately block sight.
		bystander.position = Vector3(6,0,21)
		await tree.physics_frame
		print("TYRANT_FIXTURE_START dodge=",dodge," player=",game.player.position," velocity=",game.player.velocity," grounded=",game.player.is_on_floor()," yaw=",game.player.rotation.y," crouched=",game.player.crouched," invincible=",game.invincible," driving=",game.car.driving)
		var foe := lone("tyrant",Vector3(0,.003,15))
		var brain = foe.get_node("Brain")
		brain.ploy.roared = true
		# Nobody left over from an earlier check still has a turn booked.
		if brain.squad:
			brain.squad.holders.claws.clear()
			brain.squad.waiting.clear()
		foe.rotation.y = PI
		await tree.physics_frame
		var hp: int = game.hp
		var case_dazed := 0.0
		var elapsed := 0
		var committed := false
		var exception := false
		var inline_collidable := true
		var max_x := 0.0
		# A real bystander entering an already committed charge is no excuse to stop.
		for i in 260:
			elapsed = i+1
			var inline: bool = brain.ploy.step==2
			bystander.position = Vector3(0,0,21) if inline else Vector3(6,0,21)
			if inline and bystander.collision_layer==0:
				inline_collidable = false
			brain.act()
			committed = committed or brain.ploy.step==2
			# Step off the line once it has set its feet.
			game.player.move(Vector2(1,0) if dodge and brain.ploy.step==2 and game.player.position.x<3.4 else Vector2.ZERO)
			await tree.physics_frame
			exception = exception or foe.get_collision_exceptions().has(bystander)
			max_x = maxf(max_x,absf(game.player.position.x))
			dazed = maxf(dazed,brain.open)
			case_dazed = maxf(case_dazed,brain.open)
			if brain.ploy.step==4:
				break
		print("TYRANT_FIXTURE_END dodge=",dodge," elapsed=",elapsed," phase=",brain.ploy.step," player=",game.player.position," foe=",foe.position," hp_delta=",hp-game.hp," dazed=",case_dazed," committed=",committed," bystander_exception=",exception," inline_collidable=",inline_collidable," max_x=",max_x," invincible=",game.invincible," driving=",game.car.driving)
		hurt.append(hp-game.hp)
		both_committed = both_committed and committed
		both_exceptions = both_exceptions and exception and inline_collidable
		if dodge:
			actual_dodge = max_x
		remove(foe)
		game.player.move(Vector2.ZERO)
		await tree.physics_frame
	bystander.global_transform = home
	game.player.rotation.y = yaw
	game.player.move(Vector2.ZERO)
	wall.queue_free()
	game.hp = game.progress.max_hp()
	check.call(both_committed and both_exceptions and actual_dodge>=3.0 and hurt[0]>20 and hurt[1]==0,"a Tyrant's charge can be sidestepped, %d against %d" % hurt)
	check.call(both_committed and dazed==2.0,"a Tyrant that meets a wall lies open")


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


# Seen again halfway through a search, he is the errand. They used to finish the old one and stand there.
static func spotted_mid_search(check: Callable) -> void:
	var brain = game.spawn_enemy("ghoul",game.player.position+Vector3(0,0,-9)).get_node("Brain")
	brain.ploy.hunting = true
	brain.ploy.post = brain.actor.position
	brain.ploy.gaze = 40
	brain.eyes.sees = true
	brain.ploy.found()
	check.call(not brain.ploy.hunting and brain.ploy.post==Vector3.INF and brain.ploy.destination()==brain.eyes.spot(),
		"a searcher who sees the player drops the search and comes for them")
	game.targets.erase(brain.actor)
	brain.actor.queue_free()
	await tree.process_frame
