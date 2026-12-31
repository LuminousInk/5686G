extends RefCounted

# The dust storm: its clock, what it does to eyes and lungs, that it gives everything back, and that a save has no storm in it.


static func run(game, check: Callable) -> void:
	var tree: SceneTree = game.get_tree()
	var storm: Weather = game.storm
	var light = game.get_parent().lighting
	var held := [game.player.position,game.hp,game.invincible,game.people.armed,game.modal]
	game.modal = ""
	game.invincible = false
	storm.settle(false)
	await tree.process_frame
	var clear := look(light)
	var nodes: int = storm.get_child_count()
	check.call(storm.phase==Weather.Phase.CALM and not storm.is_processing() and not storm.is_physics_processing() and storm.parts.is_empty()
		and Weather.sight==1.0 and Weather.reach(12)==12 and storm.depth_at(Vector3.ZERO)==0,"storm: calm costs nothing")

	var seen := []
	var note := func(phase): seen.append(phase)
	storm.changed.connect(note)
	var ok: bool = storm.begin(150) and not storm.begin(150) and storm.parts.size()==4
	await tree.process_frame
	ok = ok and storm.sight==1.0 and storm.depth_at(Vector3.ZERO)==0
	for at in [-30.0,40.0,Weather.HOLD+15,Weather.HOLD+Weather.CLEAR+20,Weather.HOLD+Weather.CLEAR+Weather.WASH+1]:
		storm.seek(at)
		await tree.process_frame
	check.call(ok and seen==[Weather.Phase.FAR,Weather.Phase.NEAR,Weather.Phase.INSIDE,Weather.Phase.CLEARING,Weather.Phase.WASHED,Weather.Phase.CALM],
		"storm: horizon, close, inside, clearing, washed, calm, once each and in order")
	storm.changed.disconnect(note)
	for i in 2:
		await tree.process_frame
	check.call(same(clear,look(light)) and storm.get_child_count()==nodes+1 and storm.land!=null and not storm.is_processing(),
		"storm: light, fog and lamps handed back exactly, only the dust remains")

	# The nose reaches the south gate before the shed.
	storm.seek(0)
	ok = storm.depth_at(Vector3(0,0,50))>.9 and storm.depth_at(Vector3(0,0,-30))==0
	storm.seek(40)
	ok = ok and storm.depth_at(Vector3(0,0,-30))==1.0
	check.call(ok,"storm: it crosses the yard from the south")

	# Eyes: everybody's, theirs and ours, and a lamp gives some of it back.
	var open_range := Weather.reach(40,Vector3(5,0,30))
	Weather.isles = [[Vector3(5,0,30),6.0]]
	var lit := Weather.reach(40,Vector3(5,0,30))
	ok = open_range<20 and lit>open_range*1.4 and lit<40
	var raider: CharacterBody3D = game.spawn_enemy("raider",Vector3(0,0,44))
	var brain = raider.get_node("Brain")
	game.player.position = Vector3(0,.003,14)
	await tree.physics_frame
	ok = ok and not brain.eyes.views(game.player)
	check.call(ok and Weather.reach(12)<6,"storm: raiders, guards and turrets see less far, further where a lamp is lit")
	game.targets.erase(raider)
	raider.free()
	check.call(await retired_roof_rows(storm,tree),"storm: retired roof rows cannot stop the live wind loop")

	# Out in it, then under the shed roof.
	storm.seek(20)
	game.hp = 80
	game.player.position = Vector3(0,.003,14)
	for i in Weather.BITE+40:
		storm.clock = 20
		await tree.physics_frame
	var bitten: int = game.hp
	game.player.position = Vector3(-6,.003,-24)
	for i in 30:
		await tree.physics_frame
	var indoors: bool = storm.sheltered
	var kept: int = game.hp
	for i in Weather.BITE+40:
		storm.clock = 20
		await tree.physics_frame
	ok = bitten<80 and bitten>=77 and indoors and game.hp==kept
	game.hp = Weather.MERCY
	game.player.position = Vector3(0,.003,14)
	for i in Weather.BITE+40:
		storm.clock = 20
		await tree.physics_frame
	check.call(ok and game.hp==Weather.MERCY,"storm: grit scratches in the open, not under the roof, and never kills")

	# Raiders come in with it, down the ordinary gate, and an ordinary raid ending follows.
	storm.settle()
	game.hp = 100
	game.invincible = true
	storm.begin(1,true)
	storm.seek(14)
	for i in 4:
		await tree.physics_frame
	var defense = game.yard.defense
	var done: int = defense.completed
	ok = defense.active and defense.label=="storm" and defense.attackers.size()+defense.arrival.rows.size()==6 and storm.came
	var started: float = defense.attackers[0].position.z
	# The first few come straight in and the rest walk up behind them.
	for i in 900:
		await tree.physics_frame
		if i>60 and defense.arrival.rows.is_empty():
			break
	ok = ok and defense.attackers.size()==6
	var glows: int = storm.parts[3].eyes.size()
	var moving: bool = defense.attackers[0].position.z<started-2
	for enemy in defense.attackers.duplicate():
		game.hurt(enemy,9999)
	for i in 3:
		await tree.physics_frame
	check.call(ok and moving and glows==6 and not defense.active and defense.completed==done,"storm: six come in inside it, lamps lit, and the raid closes cleanly")

	# A save made in the middle of one holds no storm, only the mark that there was one.
	storm.seek(50)
	ok = game.saves.save_game() and game.story.has(Weather.MARK)
	storm.seek(52)
	ok = ok and game.saves.load_game() and storm.phase==Weather.Phase.CALM and Weather.sight==1.0 and storm.dust>.5
	await tree.process_frame
	check.call(ok and same(clear,look(light)),"storm: loading ends it cleanly and the dust is still on the ground")
	if OS.get_environment("ROUNDHOUSE_TEST_SAVE").is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.saves.slot))

	# The authored one waits for a quiet yard, and only comes once.
	game.story.marks.erase(Weather.MARK)
	var acting: bool = game.director.acting
	game.director.acting = true
	game.player.position = Vector3(0,.003,14)
	storm.story_moved("act1_timetable","waybill")
	ok = storm.owed>0 and storm.phase==Weather.Phase.CALM
	storm.roll(10)
	defense.active = true
	storm.roll(60)
	ok = ok and storm.phase==Weather.Phase.CALM
	defense.active = false
	storm.roll(60)
	ok = ok and storm.phase==Weather.Phase.FAR and storm.raiders
	storm.settle(false)
	game.story.mark(Weather.MARK)
	storm.call_for()
	ok = ok and storm.owed<0
	game.director.acting = acting
	check.call(ok,"storm: the story's own waits for a quiet moment and comes once")

	game.story.marks.erase(Weather.MARK)
	storm.dust = 0
	storm.lay_dust()
	game.news.hush()
	game.player.position = held[0]
	game.hp = held[1]
	game.invincible = held[2]
	game.people.armed = held[3]
	game.modal = held[4]
	await tree.physics_frame


# A roof sheet kept by StormLand may outlive StormAir's active row, then be
# freed by litter cleanup. Both a known landed row and an unexpected stale
# row must be skipped before any typed node access, without skipping live tin.
static func retired_roof_rows(storm: Weather, tree: SceneTree) -> bool:
	if storm.parts.size()<2:
		return false
	var air := storm.parts[1] as StormAir
	if not is_instance_valid(air) or not is_instance_valid(storm.land):
		return false
	var old_tins: Array = air.tins
	var was_running := air.is_processing()
	air.set_process(false)
	var landed := MeshInstance3D.new()
	var stale := MeshInstance3D.new()
	var live := MeshInstance3D.new()
	for node in [landed,stale,live]:
		air.add_child(node)
	storm.land.keep(landed)
	storm.land.keep(stale)
	air.tins = [
		{"node":landed,"down":true},
		{"node":stale,"down":false},
		{"node":live,"down":false,"loose":false,"seat":live.transform,"bang":10.0,"go":1e9}
	]
	# Match the deferred retirement used by StormLand, without clearing
	# the genuine litter left by the existing tests.
	landed.queue_free()
	stale.queue_free()
	for i in 2:
		await tree.process_frame
	var retired: bool = not is_instance_valid(landed) and not is_instance_valid(stale)
	if retired:
		air.tear(.25)
	var ok: bool = retired and air.tins[0].down and air.tins[1].down and is_equal_approx(float(air.tins[2].bang),9.75)
	air.tins = old_tins
	live.free()
	air.set_process(was_running)
	return ok


static func look(light) -> Array:
	var env: Environment = light.env
	return [light.sun.light_energy,light.sun.light_color,env.ambient_light_energy,env.fog_density,env.fog_light_color,env.fog_light_energy,env.volumetric_fog_length,env.volumetric_fog_density]


static func same(a: Array, b: Array) -> bool:
	for i in a.size():
		if not StormLoan.same(a[i],b[i]):
			return false
	return true
