extends SceneTree

# Plays the raids with a scripted, imperfect player and reports how they went. Not part of run_all.
# godot --headless --path src --fixed-fps 60 --script res://tests/raid_sim.gd -- waves=1,2,3 style=move seeds=2
# Styles: move (strafes, breaks off to cover, eats), still (stands in the open and shoots), idle (stands and does nothing).
var game
var turn := 0.0
var react := 0
var mark: CharacterBody3D
var shots := 0
var landed := 0
var goal := Vector3.ZERO
var ticks := 0
# A story raid from content/story/pages.json instead of a wave: raids=raid_640,raid_915
var raid := ""


func _initialize() -> void:
	run.call_deferred()


func option(key: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(key+"="):
			return arg.get_slice("=",1)
	return fallback


func run() -> void:
	var zone := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(zone)
	current_scene = zone
	game = zone.get_node("Game")
	game.saves.slot = "user://raid_sim.json"
	for i in 40:
		await physics_frame
	game.targets.erase(game.dummy)
	game.dummy.queue_free()
	# built=1 defends the finished yard, nests and all.
	if option("built",""):
		YardShow.raise(game)
		print("LOOK posts ",game.plots.guards.rows.size())
		game.saves.slot = "user://raid_sim.json"
	for id in option("raids","").split(",",false):
		for s in int(option("seeds","1")):
			raid = id
			await fight(1,s,option("style","move"))
	raid = ""
	for number in option("waves","1,2,3,4,5,6,7,8").split(",",false):
		for s in int(option("seeds","1")):
			await fight(int(number),s,option("style","move"))
	quit()


func fight(number: int, chance: int, style: String) -> void:
	seed(number*100+chance)
	var wave = game.yard.defense
	wave.completed = mini(number-1,7)
	game.hp = 100
	game.ap = 100
	game.rounds = 12
	game.bag.stock.ammo = 60
	game.bag.stock.food = 3
	game.player.position = Vector3(3,.1,14)
	game.player.velocity = Vector3.ZERO
	goal = game.player.position
	# Wave 9 is not one of the yard's own: the Tallyman himself with a small escort, down the front lane.
	var ok: bool = wave.start_wave() if number<9 else wave.start_custom([{"enemy_id":"conductor","count":1,"lane":2,"delay":6},{"enemy_id":"skitter","count":3},{"enemy_id":"stalker","count":2}],[],"4:10")
	if raid:
		wave.arrival.clear()
		for enemy in wave.attackers:
			game.targets.erase(enemy)
			enemy.queue_free()
		wave.attackers.clear()
		wave.active = false
		var row: Dictionary = game.data("story/pages").raids[raid]
		ok = wave.start_custom(row.groups,row.lanes,raid)
	var hurt := 0
	var last := 100
	var worst := 0.0
	var eaten := 0
	var low := 100
	var spare := 0
	var far := {}
	ticks = 0
	shots = 0
	landed = 0
	while wave.active and ticks<60*int(option("limit","150")) and game.hp>0:
		drive(wave,style)
		var from := Time.get_ticks_usec()
		await physics_frame
		worst = maxf(worst,(Time.get_ticks_usec()-from)/1000.0)
		ticks += 1
		# The game's own "last cells", which only the title screen's flow hands out.
		if game.rounds==0 and game.bag.count("ammo")==0:
			game.bag.exchange({"ammo":12})
			spare += 12
		if game.hp<last:
			hurt += last-game.hp
		last = game.hp
		low = mini(low,game.hp)
		if style=="move" and game.hp<45 and game.hp>0 and game.bag.stock.get("food",0)>0 and ticks%60==0 and game.consume("food"):
			eaten += 1
			last = game.hp
		if OS.get_cmdline_user_args().has("trace") and ticks%120==0:
			print("LOOK   t%d hp%d %s %s" % [ticks/60,game.hp,Vector3i(game.player.position),wave.attackers.filter(func(e): return is_instance_valid(e)).map(func(e): return ("" if e.get_node("Brain").eyes.sees else "blind ")+"%s %s%s st%d %s hp%d" % [e.get_meta("enemy"),e.get_meta("state"),e.get_node("Brain").ploy.role.left(6) if e.get_node("Brain").ploy.can_flank else "",e.get_node("Brain").ploy.step,Vector3i(e.position),e.get_meta("hp")])])
	print("LOOK "+raid+" wave %d %s #%d started %s %s in %.0fs  damage %d  low %d  ate %d  ammo %d  hits %d%%  stuck %d  peak claws %.1f guns %d  left %d" % [number,style,chance,ok,
		"WON" if not wave.active else "DIED" if game.hp==0 else "TIMEOUT",ticks/60.0,hurt,low,eaten,72+spare-game.bag.count("ammo")-game.rounds,100*landed/maxi(1,shots),wave.squad.stuck,wave.squad.peak.claws,wave.squad.peak.guns,wave.attackers.size()])
	for enemy in wave.attackers:
		if is_instance_valid(enemy):
			game.targets.erase(enemy)
			enemy.queue_free()
	wave.attackers.clear()
	wave.active = false
	await physics_frame


# Aims like a person: late, a little off, and only at what is in sight.
func drive(wave, style: String) -> void:
	var player = game.player
	if style=="idle":
		return
	var eye: Vector3 = player.camera.global_position
	var best: CharacterBody3D
	var near := 30.0
	for enemy in wave.attackers:
		if not is_instance_valid(enemy) or not enemy.visible or not game.targets.has(enemy):
			continue
		var chest: Vector3 = enemy.position+Vector3.UP*enemy.get_child(0).position.y
		var gap := eye.distance_to(chest)
		if gap<near and game.ray(eye,chest,[player.get_rid()]).get("collider")==enemy:
			near = gap
			best = enemy
	if best!=mark:
		mark = best
		react = 0
	if best:
		react += 1
		var chest: Vector3 = best.position+Vector3.UP*best.get_child(0).position.y
		var way := eye.direction_to(chest)
		var want := atan2(-way.x,-way.z)
		player.rotation.y = rotate_toward(player.rotation.y,want+sin(ticks*.11)*.055+sin(ticks*.037)*.03,.085)
		player.camera.rotation.x = rotate_toward(player.camera.rotation.x,asin(way.y)+cos(ticks*.13)*.035,.06)
		if react>22 and absf(angle_difference(player.rotation.y,want))<.12 and ticks%7==0:
			game.hit = 0
			if game.shoot():
				shots += 1
				landed += 1 if game.hit else 0
	else:
		player.rotation.y += .02
		player.camera.rotation.x = 0
	if game.rounds==0 or (not best and game.rounds<7):
		game.reload_weapon()
	if style=="still":
		player.move(Vector2.ZERO)
		return
	if ticks%80==0 or player.position.distance_to(goal)<.7:
		var angle := randf()*TAU
		goal = Vector3(cos(angle)*7,0,14+sin(angle)*5)
	# Backs away from anything close, otherwise keeps crossing.
	var walk: Vector3 = goal-player.position
	if best and near<4.5:
		walk = (player.position-best.position)+walk.normalized()*2
	# People stop to aim about a third of the time.
	if ticks%200<60 and near>6 and best:
		walk = Vector3.ZERO
	walk.y = 0
	var local: Vector3 = player.basis.inverse()*walk.normalized()
	player.move(Vector2(local.x,local.z),near<6 or not best)
