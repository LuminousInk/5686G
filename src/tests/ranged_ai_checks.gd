extends "res://tests/ranged_ai_fixture.gd"


static func run(game, check: Callable) -> void:
	var before: Vector3 = game.player.position
	var floor_body := block(game,Vector3(0,11.5,20),Vector3(24,1,28))
	game.player.move(Vector2.ZERO)
	game.player.velocity = Vector3.ZERO
	game.player.position = TARGET
	for i in 5: await game.get_tree().physics_frame
	for kind in ["raider","security_bot","heavy"]:
		await contact(game,kind,check)
	await corner(game,check)
	await crossing(game,check)
	await spacing(game,check)
	await footing(game,check)
	await release_checks(game,check)
	await preload("res://tests/charge_ai_checks.gd").run(game,check)
	game.player.position = before
	floor_body.free()
	await approach(game,check)


static func contact(game, kind: String, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	var brain = enlist(game,squad,kind,POST)
	var rounds: int = game.audio.counts.get("combat.enemy_shot",0)
	await tick(brain,10)
	var warned: bool = brain.eyes.sees and squad.holders.guns.has(brain) and warning(brain)
	var known := squad.known
	var screen := block(game,SCREEN,Vector3(12,3,.5))
	await game.get_tree().physics_frame
	game.player.position = TARGET+Vector3.RIGHT*3
	check.call(brain.eyes.contact().is_equal_approx(known),kind+" cannot follow hidden movement between sight samples")
	await tick(brain,42)
	var stopped: bool = not brain.eyes.sees and known.is_equal_approx(squad.known) and not squad.holders.guns.has(brain)
	stopped = stopped and not warning(brain) and Slugs.of(game).live()==0 and game.audio.counts.get("combat.enemy_shot",0)==rounds
	stopped = stopped and known.is_equal_approx(brain.eyes.contact())
	check.call(warned and stopped,kind+" drops its warning and turn behind solid cover without firing")
	screen.free()
	game.player.position = TARGET
	var raised := 0
	var first := 0.0
	var final_size := 0.0
	var fired := false
	var hp: int = game.hp
	for i in 150:
		await tick(brain)
		if not squad.holders.guns.has(brain):
			raised = 0
		elif brain.eyes.sees and warning(brain):
			final_size = brain.ploy.glint.scale.x
			if raised==0: first = final_size
			raised += 1
		if game.audio.counts.get("combat.enemy_shot",0)>rounds:
			fired = true
			break
	check.call(fired and raised>=(26 if kind=="raider" else 33) and game.hp==hp,
		kind+" gives a full new warning on reacquisition, %d ticks" % raised)
	check.call(first>0 and final_size>=first*1.2,kind+" gives a growing cue before firing at the player")
	screen = block(game,SCREEN,Vector3(12,3,.5))
	await tick(brain,24)
	check.call(fired and not squad.holders.guns.has(brain) and game.hp==hp and game.audio.counts.get("combat.enemy_shot",0)==rounds+1,
		kind+" stops a burst when the target returns to cover")
	screen.free()
	clear_squad(game,squad)


# Both rays to the player clear this corner. The short segment between
# the face and the visible starting point for the projectile does not.
static func corner(game, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	var brain = enlist(game,squad,"heavy",POST)
	var at: Vector3 = brain.eyes.eye().lerp(brain.ploy.muzzle(),.65)
	var beam := block(game,at,Vector3.ONE*.05)
	await game.get_tree().physics_frame
	await tick(brain)
	check.call(brain.eyes.sees and not squad.holders.guns.has(brain) and brain.ploy.post.is_finite(),
		"the Ironhide reserves a step around a corner instead of trying to shoot through it")
	var reserved: Vector3 = brain.ploy.post
	if reserved.is_finite():
		enlist(game,squad,"heavy",POST.lerp(reserved,.90))
		await game.get_tree().physics_frame
	var raised := 0
	var released := false
	for i in 180:
		await tick(brain)
		if warning(brain): raised += 1
		if Slugs.of(game).rows.any(func(row): return row.left>0 and row.owner==brain):
			released = true
			break
	check.call(reserved.is_finite() and (brain.actor.position.x-POST.x)*(reserved.x-POST.x)<0,
		"a squadmate cutting into the exit makes the Ironhide take the other side")
	check.call(released and raised>=33 and brain.ploy.line() and not brain.ploy.post.is_finite(),
		"the Ironhide clears the corner, gives a fresh warning and releases its own projectile")
	beam.free()
	clear_squad(game,squad)


static func crossing(game, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	var brain = enlist(game,squad,"raider",POST)
	var mate = enlist(game,squad,"raider",POST+Vector3(4,0,6))
	for i in 40:
		await tick(brain)
		if brain.ploy.left==1 and squad.holders.guns.has(brain):
			break
	var ready: bool = brain.ploy.left==1 and brain.eyes.sees
	mate.actor.position = brain.actor.position.lerp(game.player.position,.5)
	await game.get_tree().physics_frame
	await tick(brain)
	check.call(ready and brain.eyes.sees and brain.ploy.fired==0 and not squad.holders.guns.has(brain),
		"a squadmate crossing on the release tick blocks even a warning round")
	for i in 160:
		await tick(brain)
		if brain.ploy.fired: break
	check.call(brain.ploy.fired==1 and brain.ploy.line() and brain.actor.position.z<=POST.z+.5,
		"a blocked shooter opens a new line without charging through the squadmate")
	clear_squad(game,squad)
	squad = Squad.new(game.yard.defense,game)
	brain = enlist(game,squad,"raider_veteran",POST)
	await tick(brain,20)
	var direct: float = brain.ploy.glint.scale.x if warning(brain) else 0.0
	var guard := block(game,POST+Vector3(2,0,5),Vector3(.8,3,.8))
	guard.set_meta("hp",60)
	game.allies.append(guard)
	await tick(brain,12)
	check.call(brain.eyes.prey==guard and brain.eyes.since<=12 and brain.ploy.fired==0 and guard.get_meta("hp")==60,
		"switching from the player to a nearer defender requires a new warning")
	guard.position = TARGET+Vector3.RIGHT*2
	await game.get_tree().physics_frame
	await tick(brain,8)
	check.call(brain.eyes.prey==guard,"a near tie keeps the defender as the intended target")
	for i in 12:
		if warning(brain): break
		await tick(brain)
	check.call(warning(brain) and brain.eyes.prey==guard and brain.ploy.glint.scale.x<direct*.75,
		"an attack on a defender has a smaller cue than one aimed at the player")
	game.allies.erase(guard)
	guard.free()
	await tick(brain)
	check.call(brain.eyes.prey==game.player and brain.eyes.since==1,"retired defenders lose focus on the next tick")
	clear_squad(game,squad)


static func spacing(game, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	var brain = enlist(game,squad,"raider",POST)
	for side in [-1,1]:
		var mate = enlist(game,squad,"raider",POST+Vector3(4*side,0,0))
		squad.take("guns",mate)
	brain.ploy.hold()
	var owned := true
	for i in 36:
		squad.tick()
		owned = brain.act() and owned
		await game.get_tree().physics_frame
	check.call(owned and not squad.holders.guns.has(brain) and brain.ploy.fired==0 and brain.actor.position.z<=POST.z+.1,
		"a waiting hold raider keeps distance instead of handing control to pursuit")
	var shelter := POST+Vector3(0,0,3)
	var wall := block(game,SCREEN-Vector3(0,0,2),Vector3(1.2,3,.4))
	var cover := Cover.new(brain)
	var first := cover.peek(shelter,TARGET)
	squad.brains[1].ploy.post = first
	var second := cover.peek(shelter,TARGET)
	check.call(first.is_finite() and second.is_finite() and first.distance_to(second)>=2.0,
		"two raiders leave space for each other's reserved cover exits")
	wall.free()
	clear_squad(game,squad)


# A blocked shot, an interrupted spool and a pass beside two squadmates.
static func release_checks(game, check: Callable) -> void:
	var hp: int = game.hp
	for kind in ["raider","conductor"]:
		var squad := Squad.new(game.yard.defense,game)
		var brain = enlist(game,squad,kind,TARGET-Vector3(0,0,2.3))
		await tick(brain,26)
		var ready: bool = brain.windup==1 and squad.holders.claws.has(brain)
		enlist(game,squad,"raider",TARGET-Vector3(0,0,1.15))
		await game.get_tree().physics_frame
		await tick(brain)
		check.call(ready and brain.eyes.sees and game.hp==hp and brain.windup<0 and not squad.holders.claws.has(brain),
			kind+" cancels its close attack when a squadmate crosses on the last tick")
		clear_squad(game,squad)
	var squad := Squad.new(game.yard.defense,game)
	var brain = enlist(game,squad,"security_bot",POST)
	brain.actor.rotation.y = 0
	await tick(brain,42)
	var turning: bool = brain.ploy.step==1 and brain.ploy.burst<brain.ploy.ROUNDS and brain.ploy.fired==0
	var wall := block(game,SCREEN,Vector3(12,3,.5))
	await tick(brain,12)
	check.call(turning and brain.ploy.fired==0 and brain.open==1.0 and not warning(brain) and not squad.holders.guns.has(brain),
		"a Signalman still turning has no heat to vent if it never fired")
	wall.free()
	clear_squad(game,squad)
	squad = Squad.new(game.yard.defense,game)
	brain = enlist(game,squad,"raider",POST)
	for side in [-1,1]:
		enlist(game,squad,"raider",POST+Vector3(.65*side,0,8))
	var clips := []
	var impacts := []
	var tracer := func(_from, to): clips.append(to)
	var impact := func(kind, _at): impacts.append(kind)
	game.armory.vfx.passed.connect(tracer)
	game.armory.vfx.arrived.connect(impact)
	await tick(brain,32)
	game.armory.vfx.passed.disconnect(tracer)
	game.armory.vfx.arrived.disconnect(impact)
	var clipped: bool = clips.size()==1 and absf(clips[0].z-POST.z-8)<.6
	check.call(brain.ploy.fired==1 and clipped and "blood" not in impacts and game.hp==hp,
		"a clipped first miss shows no false injury on a squadmate")
	clear_squad(game,squad)


static func footing(game, check: Callable) -> void:
	var squad := Squad.new(game.yard.defense,game)
	var brain = enlist(game,squad,"raider",POST)
	var cover := Cover.new(brain)
	var at := POST+Vector3(5,0,0)
	var from := at+Vector3(0,0,9)
	var guard := block(game,at+Vector3(0,1.5,2),Vector3(1,3,.5))
	var solid := cover.hides(at,from)
	guard.set_meta("hp",60)
	game.allies.append(guard)
	check.call(solid and not cover.hides(at,from),"a standing defender is never treated as solid shelter")
	game.allies.erase(guard)
	guard.free()
	var ledge := block(game,at+Vector3.UP,Vector3(1,2,2))
	at.y += 2
	from.y += 2
	check.call(not cover.peek(at,from).is_finite(),"a clear view across a drop is not a supported step out of cover")
	var landing := block(game,at+Vector3(1.3,-1,0),Vector3(2,2,2))
	var safe := cover.peek(at,from)
	check.call(safe.is_finite() and safe.x>at.x,"a raider chooses the supported side of a ledge")
	landing.free()
	var low := block(game,at+Vector3(.6,-.9,0),Vector3(.5,1,1))
	var high := block(game,at+Vector3(1.2,-.1,0),Vector3(.5,1,1))
	check.call(not cover.supported(at,at+Vector3.RIGHT*1.2),"the step between two surfaces must also be walkable")
	low.free()
	high.free()
	brain.actor.position = at
	for i in 45:
		brain.clock += 1
		brain.ploy.sidestep(from,5.0)
		await game.get_tree().physics_frame
	check.call(brain.actor.position.distance_to(at)<.55,
		"a free sidestep without any supported exit stays on the ledge")
	ledge.free()
	brain.ploy.hide()
	brain.ploy.post = at
	brain.actor.set_meta("repath",18)
	brain.reel(8)
	check.call(not brain.ploy.post.is_finite() and brain.actor.get_meta("repath")==0,
		"an interrupted cover move frees its reservation and discards the route")
	clear_squad(game,squad)


# Send a weaving scout along an actual approach segment. An unbounded
# weave could oscillate against Services, counting sideways motion as progress.
static func approach(game, check: Callable) -> void:
	var wave = game.yard.defense
	var squad := Squad.new(wave,game)
	var points: Array = wave.way(wave.lanes[2])
	var start: Vector3 = points[0]
	var end: Vector3 = points[1]
	for i in range(2,points.size()):
		if points[i].distance_to(points[i-1])>start.distance_to(end):
			start = points[i-1]
			end = points[i]
	var forward := start.direction_to(end)
	var side := forward.cross(Vector3.UP)
	var brain = enlist(game,squad,"skitter",start+side*.4+Vector3.UP*.01)
	var actor: CharacterBody3D = brain.actor
	actor.set_meta("lane",2)
	actor.set_meta("path",PackedVector3Array([start,end]))
	actor.set_meta("next",1)
	actor.rotation.y = atan2(-forward.x,-forward.z)
	var width := 0.
	var goal := minf(21.,start.distance_to(end)-.5)
	for i in 300:
		brain.clock += 1
		brain.legs.follow(1,brain.ploy.weave)
		width = maxf(width,absf(side.dot(actor.position-start)))
		if forward.dot(actor.position-start)>=goal:
			break
		await game.get_tree().physics_frame
	check.call(forward.dot(actor.position-start)>=goal and width<1.5 and brain.legs.rescues==0,
		"a weaving scout advances down the front lane without a rescue, %.2f m lateral travel" % width)
	clear_squad(game,squad)
