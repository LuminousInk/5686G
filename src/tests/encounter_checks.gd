extends RefCounted

static func run(game, check: Callable) -> void:
	var wave = game.yard.defense
	var start: int = game.bag.count("circuitry")
	game.player.position = Vector3(0,.003,37)
	# The Horde brings its own people now; the machine and the beasts still turn up in raids of their own.
	var ok: bool = wave.start_custom([{"enemy_id":"skitter","count":2},{"enemy_id":"stalker","count":2},{"enemy_id":"security_bot","count":1}],[],"drill",true)
	await ticks(game,20)
	ok = ok and wave.attackers.size()==5 and wave.arrival.rows.is_empty()
	var bot
	var hunter
	for actor in wave.attackers:
		if actor.get_meta("enemy")=="security_bot":
			bot = actor
		elif actor.get_meta("enemy")=="stalker" and not hunter:
			hunter = actor
	if not bot or not hunter:
		check.call(false,"Gate 4 | third assault composition")
		return
	# People and ghouls go limp when they fall; beasts have a death of their own.
	var ghoul = game.spawn_enemy("ghoul",Vector3(4,.003,30))
	game.hurt(ghoul,5)
	ok = ok and ghoul.get_meta("state")=="stagger"
	game.hurt(ghoul,100)
	ok = ok and ghoul.get_meta("state")=="dead" and ghoul.has_meta("rag")
	game.hurt(hunter,5)
	ok = ok and hunter.get_meta("state")=="stagger"
	game.hurt(hunter,100)
	ok = ok and hunter.get_meta("state")=="dead"
	# Shielded from the swarm, face the machine: it spins up, its first round goes wide, the stream then finds a still target.
	for actor in wave.attackers.duplicate():
		if actor!=bot:
			game.hurt(actor,1000)
	bot.set_meta("wait",0)
	bot.position = Vector3(0,.003,43)
	bot.set_meta("path",wave.routes[2])
	game.player.position = bot.position-bot.position.direction_to(Vector3.ZERO)*6
	var hp: int = game.hp
	await ticks(game,34)
	ok = ok and bot.get_meta("state")=="attack" and game.hp==hp
	for i in 6:
		await ticks(game,60)
		if game.hp<hp:
			break
	ok = ok and game.hp<hp
	game.hurt(bot,1000)
	# The dead lie where they fell while anybody is looking, then go. Walk past them and look away.
	game.player.position = Vector3(0,.003,62)
	game.player.rotation.y = PI
	for i in 60:
		await ticks(game,50)
		if not is_instance_valid(bot) and not is_instance_valid(hunter) and not is_instance_valid(ghoul):
			break
	check.call(ok and not wave.active and not is_instance_valid(bot) and not is_instance_valid(hunter) and not is_instance_valid(ghoul)
		and game.bag.count("circuitry")==start+3,"Gate 4 | stagger, collapse, suppression, recover parts and clean up")


static func ticks(game, count: int) -> void:
	for i in count:
		await game.get_tree().physics_frame
