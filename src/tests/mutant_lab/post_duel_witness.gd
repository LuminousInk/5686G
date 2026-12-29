extends "res://tests/mutant_lab/post_fire_witness.gd"
## Real ammunition and XP in a disposable sector session only. The player
## sends each hit through the equipped armory at a standing target.

const Duel = preload("res://tests/mutant_lab/post_duel.gd")
var duel := Duel.new()
var delivered := 0
var player_hits := 0
var stopped := 0
var shooting := -1
var restores := 0
var peak_ticks := 0
var classified := {}
var plates := 0
var sounds := {"knock": 0, "plate": 0}


func _sound(tick: int, i: int, slot: String, clip: String, at: Vector3, speed: float) -> void:
	super._sound(tick, i, slot, clip, at, speed)
	if slot == "kit.contact" and _test(clip in sounds, "surface cue"):
		sounds[clip] += 1


func _surface(i: int, at: Vector3, normal: Vector3, kind: StringName, metal: bool) -> void:
	_test(i == shooting and at.is_finite() and normal.is_normalized(), "surface feedback")
	_test(not metal or kind == &"armor", "only tagged plate")
	plates += int(metal)
	classified[kind] = int(classified.get(kind, 0)) + 1


func _replied(i: int, hp: int, terminal: bool, tick: int) -> void:
	_test(i == shooting and tick == team.ticks, "receiver and action clock")
	_test(team.bodies[i].get_meta("hp") == hp and terminal == (hp == 0), "applied HP")
	_test(duel.roster.intact(i), "session commits before response")
	delivered += 1
	stopped += int(terminal)


func _aimed(_at: Vector3, kind: String) -> void:
	_test(kind == "ichor", "host impact material")
	player_hits += 1


func _stock() -> int:
	return team.game.rounds + team.game.bag.count(team.game.weapon.ammo_id)


func _wait_ticks(count: int) -> bool:
	for j in count:
		await team.game.get_tree().physics_frame
		if not team.step():
			return _test(false, "lost world during shot " + team.issue)
	return true


func _reload_player() -> bool:
	var host := team.game
	if host.rounds:
		return true
	var before := _stock()
	if not host.reload_weapon():
		return _test(false, "no reserve available")
	restores += 1
	if not await _wait_ticks(host.delay):
		return false
	return _test(before == _stock() and host.rounds > 0, "magazine from real reserve")


func _fire_player(i: int, level: int) -> bool:
	var host := team.game
	var body := team.bodies[i]
	var player := host.player
	var before := int(body.get_meta("hp"))
	var xp: int = host.progress.xp
	var count := _stock()
	var hits_before := delivered
	var high := level == 2
	if high or level == 1 or level == 3:
		var height := duel.roster.rows[i].headroom
		var target := body.global_position + Vector3.UP * height * (0.89 if high else (0.695 if level == 1 else 0.74))
		var delta := target - player.camera.global_position
		player.camera.rotation.x = atan2(delta.y, Vector2(delta.x, delta.z).length())
	else:
		player.camera.rotation.x = 0
	if not _test(host.aim(60) == body and host.shoot(), "real shot on selected post"):
		return false
	_test(not host.shoot() and _stock() == count - 1, "one round and cooldown")
	var after := maxi(0, before - host.gun_damage())
	_test(body.get_meta("hp") == after, "host damage")
	var mark := "kill" if after == 0 else ("head" if high else "body")
	_test(host.armory.mark == mark, "host hit confirmation " + mark)
	_test(host.progress.xp == xp + (20 if after == 0 else 0), "XP once")
	if not await _wait_ticks(1):
		return false
	return _test(delivered == hits_before + 1, "one receipt per shot")


func _incoming(i: int) -> bool:
	var count := hits
	if not _test(team.order(i), "start hostile tell"):
		return false
	for tick in 150:
		if not await _wait_ticks(1):
			return false
		if hits > count:
			return true
	return _test(false, "hostile tell timed out")


func _one(i: int) -> bool:
	if not await _spawn(i):
		return false
	shooting = i
	var host := team.game
	var before := host.hp
	var count := hits
	var gun := team.guns[i]
	var body := team.bodies[i]
	var start := team.ticks
	if not await _incoming(i):
		return false
	_test(hits == count + 1 and before - host.hp == gun.damage, "one incoming round")
	for j in 5:
		if not await _reload_player() or not await _fire_player(i, j):
			return false
		if j < 4 and not await _wait_ticks(23):
			return false
	_test(gun.state == &"defeat" and not team.order(i), "terminal lock")
	_test(body.collision_layer == 0 and body not in host.targets, "collision and target removed")
	var xp: int = host.progress.xp
	host.hurt(body, host.gun_damage())
	_test(xp == host.progress.xp, "no duplicate reward")
	if not await _wait_ticks(70):
		return false
	_test(hits == count + 1 and host.hp == before - gun.damage, "no late shot")
	_test(not gun.gear.rotor or gun.gear.rotor.drive == 0, "rotor coast")
	peak_ticks = maxi(peak_ticks, team.ticks - start)
	print("Post duel | row=", i, " stock=", _stock(), " hp=", host.hp, " reward=", xp)
	return failures.is_empty()


func _drain() -> bool:
	# The headless world can run faster than the audio device. Keep driving
	# the simulation until the last host shot and hit confirmation finish.
	var audio = team.game.audio
	var start := Time.get_ticks_msec()
	var settled := 0
	while settled < 12:
		var playing := false
		for node in audio.get_children():
			if node is AudioStreamPlayer or node is AudioStreamPlayer3D:
				if node.playing and node.stream in [audio.local.get("combat.gunshot"), audio.local.get("combat.hit_confirm")]:
					playing = true
		settled = 0 if playing else settled + 1
		if Time.get_ticks_msec() - start > 4000 or not await _wait_ticks(1):
			return false
	return true


func _drill() -> bool:
	var host := team.game
	var stock := _stock()
	var before: int = host.progress.xp
	_test(duel.roster.heights.size() == (1 if team.braced.size() == team.guns.size() else 2), "cached heights")
	if team.sound:
		team.sound.performed.connect(_sound)
	for i in team.guns.size():
		team.guns[i].fired.connect(_shot.bind(i))
	duel.received.connect(_replied)
	duel.facets.contact.connect(_surface)
	host.armory.fired.connect(_aimed)
	for i in team.guns.size():
		if not await _one(i):
			return false
	_test(stock == _stock() + player_hits and player_hits == delivered, "ammo and receipts")
	_test(stopped == team.guns.size() and host.progress.xp - before == stopped * 20, "terminal tally")
	_test(not team.sound or hits == reports, "sound count")
	_test(plates > 0 and classified.has(&"body"), "body and plated impacts")
	if team.sound:
		_test(sounds.plate == plates and sounds.knock > 0, "plate and soft sound mix")
	return failures.is_empty()


func run(host: Session, path: String, pin: String, layers: Array, paths: Array, _unused: int = 0) -> bool:
	team = duel
	var original := host.targets.duplicate()
	var records := host.enemies.duplicate(true)
	var children := host.get_parent().get_children()
	if not team.deploy(host, path, pin, layers, paths):
		return _test(false, "deploy " + team.issue)
	var ok := await _drill()
	if ok:
		ok = _test(await _drain(), "host shot voices finished")
	if host.armory.fired.is_connected(_aimed):
		host.armory.fired.disconnect(_aimed)
	host.player.move(Vector2.ZERO)
	team.close()
	_test(host.targets == original and host.enemies == records, "unrelated targets and profiles")
	_test(host.get_parent().get_children() == children, "no lab children")
	print("Post surfaces | hits=", classified, " metal=", plates, " audio=", sounds)
	print("Post duel | incoming=", hits, " player shots=", player_hits, " receivers=", delivered, " down=", stopped,
			" reloads=", restores, " checks=", checks, " failures=", failures)
	return ok and failures.is_empty()
