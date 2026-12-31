extends "res://tests/ranged_ai_fixture.gd"


# Exercise the committed phases with the same floor and sight lines as the
# other ranged checks. Do not advance the raid while a windup is held.
static func run(game, check: Callable) -> void:
	for kind in ["tyrant","dragoon"]:
		await interrupted(game,kind,7.0,check)
		await commitment(game,kind,check)
	await interrupted(game,"dragoon",16.0,check)
	await no_landing(game,check)
	await blocked_draw(game,check)
	game.player.position = TARGET


static func interrupted(game, kind: String, distance: float, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	game.player.position = POST+Vector3.BACK*distance
	await game.get_tree().physics_frame
	var brain = enlist(game,squad,kind,POST)
	if kind=="tyrant":
		brain.ploy.roared = true
	var turn := "guns" if distance>14 else "claws"
	var phase: int = brain.ploy.PAW if kind=="tyrant" else (brain.ploy.DRAW if turn=="guns" else brain.ploy.GATHER)
	await tick(brain,4)
	var committed: bool = squad.holders[turn].has(brain) and brain.ploy.step==phase
	brain.reel(8)
	await tick(brain,20)
	var released: bool = not squad.holders[turn].has(brain) and not warning(brain) and brain.ploy.step<0
	if kind=="dragoon":
		released = released and not is_instance_valid(brain.ploy.ring)
	for i in 90:
		if brain.ploy.step==phase: break
		await tick(brain)
	check.call(committed and released and brain.ploy.step==phase and squad.holders[turn].has(brain),
		"%s releases its %s turn when staggered and waits before trying again" % [kind,turn])
	brain.ploy.cancel()
	clear_squad(game,squad)


# Briefly hide the target before the lock, then repeat and move once the
# heading or landing is fixed. Committing is what makes a dodge possible.
static func commitment(game, kind: String, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	var point := POST+Vector3.BACK*7.0
	game.player.position = point
	await game.get_tree().physics_frame
	var brain = enlist(game,squad,kind,POST)
	if kind=="tyrant": brain.ploy.roared = true
	await tick(brain,5)
	var ready: bool = squad.holders.claws.has(brain)
	var screen := block(game,POST+Vector3(0,1.5,3),Vector3(12,3,.5))
	await game.get_tree().physics_frame
	await tick(brain,8)
	var stopped: bool = brain.ploy.step<0 and not squad.holders.claws.has(brain) and not warning(brain)
	check.call(ready and stopped,kind+" abandons a charge when sight breaks before commitment")
	screen.free()
	var lock_at := 14 if kind=="tyrant" else 16
	for i in 150:
		await tick(brain)
		if brain.ploy.step>=0 and brain.ploy.left==lock_at: break
	var locked: bool = squad.holders.claws.has(brain) and brain.ploy.left==lock_at
	game.player.position = point+Vector3.RIGHT*6
	await tick(brain,lock_at)
	if kind=="tyrant":
		locked = locked and brain.ploy.step==brain.ploy.CHARGE and brain.ploy.way.dot(Vector3.BACK)>.99
	else:
		locked = locked and brain.legs.airborne() and brain.legs.jump.to.distance_to(point)<.1
	check.call(locked,kind+" cannot follow a sidestep once committed")
	brain.ploy.cancel()
	clear_squad(game,squad)


static func no_landing(game, check: Callable) -> void:
	for distance in [6.0,10.0]:
		var squad := Squad.new(game.yard.defense,game)
		game.player.position = POST+Vector3(0,4,distance)
		game.player.velocity = Vector3.ZERO
		await game.get_tree().physics_frame
		var brain = enlist(game,squad,"dragoon",POST)
		await tick(brain)
		var open: bool = brain.eyes.sees and not brain.ploy.mark.is_finite() and squad.holders.claws.is_empty()
		check.call(open and squad.holders.guns.has(brain)==(distance>8),
			"an unreachable landing at %d m never consumes a melee turn" % distance)
		clear_squad(game,squad)
	game.player.velocity = Vector3.ZERO


static func blocked_draw(game, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	game.player.position = POST+Vector3.BACK*16
	await game.get_tree().physics_frame
	var brain = enlist(game,squad,"dragoon",POST)
	var next := Slugs.of(game).next
	await tick(brain,30)
	var raised: bool = brain.ploy.step==brain.ploy.DRAW and brain.ploy.left==1 and warning(brain)
	var screen := block(game,SCREEN,Vector3(10,3,.5))
	await game.get_tree().physics_frame
	await tick(brain)
	check.call(raised and Slugs.of(game).next==next and not warning(brain) and not squad.holders.guns.has(brain),
		"a Dragoon loses its turn if a wall closes on the last draw tick")
	screen.free()
	clear_squad(game,squad)
