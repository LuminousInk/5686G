extends RefCounted


func test(case) -> void:
	var game = case.game
	var wave = game.yard.defense
	var signals = case.sky.watch
	var before: int = signals.rings
	game.player.position = Vector3(-3,.01,10)
	game.invincible = true
	case.key(KEY_V)
	await case.hold(98)
	if not case.check(wave.active and wave.counts()==[1,1,1],"live wave sends three unique approaches"):
		return
	case.check(signals.rings==before+1 and signals.siren and signals.notified and signals.notices>0,
		"one bell and siren sequence with a directional voice")
	var set := true
	for i in 3:
		set = set and signals.lamps[i].visible and absf(signals.blades[i].rotation.z)<.02
	case.check(set,"all three arms protect occupied approaches")
	for actor in wave.attackers.duplicate():
		if actor.get_meta("lane")==1:
			game.hurt(actor,1000)
	await case.hold(68)
	case.check(wave.counts()==[1,0,1] and not signals.lamps[1].visible and signals.blades[1].rotation.z<-.92
		and signals.lamps[0].visible and signals.lamps[2].visible,"west signal clears without changing the occupied lanes")
	for actor in wave.attackers.duplicate():
		if is_instance_valid(actor):
			game.hurt(actor,1000)
	await case.hold(172)
	case.check(not wave.active and signals.rings==before+1 and not signals.previous,"end of attack releases bell, clapper and arms")
	game.invincible = false
