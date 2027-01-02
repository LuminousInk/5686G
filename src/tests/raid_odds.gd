extends SceneTree
# How the story's raids go for a player of ordinary aim, with different amounts of preparation.
# Turns no faster than a hand, aims a little off, gives ground and eats. Measures difficulty; never fails.
# LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 godot --headless --path src --fixed-fps 60 -s res://tests/raid_odds.gd -- raid_640
const Talk = preload("res://tests/talker.gd")
const SETUP := {"raid_640":{"xp":150,"gun":1,"stage":"first_bell"},"raid_915":{"xp":450,"gun":2,"stage":"second_bell"},"raid_410":{"xp":1500,"gun":3,"stage":"hold"}}
const KITS := ["first gun, nothing built","best gun earned, nothing built","best gun earned, two garrisons and friends"]
const TRIES := 4
var game
var down := {}


func _initialize() -> void:
	run.call_deferred()


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func hold(code: Key, on: bool) -> void:
	if down.get(code,false)==on:
		return
	down[code] = on
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	hold(code,true)
	await physics_frame
	hold(code,false)


func click(on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	root.push_input(e)


func quarry() -> Node3D:
	var eye: Vector3 = game.player.camera.global_position
	var best := INF
	var found: Node3D = null
	for body in game.targets:
		if not is_instance_valid(body) or not body.visible or body==game.dummy or body.is_queued_for_deletion():
			continue
		var far := eye.distance_to(body.global_position)
		if far<best and far<45 and game.ray(eye,body.global_position+Vector3.UP*1.1,[game.player.get_rid()]).get("collider")==body:
			best = far
			found = body
	return found


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	await wait(60)
	game.front.show_state("")
	paused = false
	var args := OS.get_cmdline_user_args()
	var ids: Array = args if args else SETUP.keys()
	for id: String in ids:
		for kit in KITS.size():
			prepare(id,kit)
			for n in TRIES:
				seed(40+n)
				await fight(id,kit,n)
	print("ODDS end")
	quit()


func prepare(id: String, kit: int) -> void:
	game.story.mark("raid_prologue")
	if id!="raid_640":
		game.story.mark("raid_640")
	if id=="raid_410":
		game.story.mark("raid_915")
	if kit==2:
		for flag in ["deacon_stands","vance_stands","temple_stands","pilar_stands"]:
			game.story.mark(flag)
		game.bag.stock.merge({"metal_scrap":200,"wood_scrap":200,"circuitry":40,"rubber":20},true)
		for row in [[4,"powerhouse"],[0,"mercenary_quarters"],[1,"ranger_station"]]:
			game.plots.sites[row[0]].clear = true
			if not game.plots.sites[row[0]].building and not game.plots.build(row[0],row[1]):
				print("ODDS could not build ",row," ",game.message)
	game.people.refresh()
	game.armory.equip(SETUP[id].gun if kit else 0)


func fight(id: String, kit: int, n: int) -> void:
	game.progress.xp = SETUP[id].xp
	game.story.quests["act1_timetable"].stage = SETUP[id].stage
	game.hp = game.progress.max_hp()
	game.ap = 100
	game.bag.stock.food = 4
	game.bag.stock[game.weapon.ammo_id] = 96
	game.player.position = Vector3(-1,.1,11)
	game.player.velocity = Vector3.ZERO
	await wait(240)
	var started := false
	for i in 40:
		started = game.director.raid(id)
		if started:
			break
		await wait(30)
	# The story moves on by itself when a raid is won. Here the same raid is wanted again.
	game.director.fighting = false
	game.director.label = ""
	if not started:
		print("ODDS %s would not start: %s" % [id,game.message])
		return
	var shots := 0
	var eaten := 0
	var aim := Vector2(game.player.rotation.y,0)
	var ticks := 0
	var least: int = game.hp
	var most: int = game.yard.defense.attackers.size()
	var idle := 0
	for i in 60*240:
		ticks = i
		if not game.yard.defense.active or game.hp<=0:
			break
		most = maxi(most,game.yard.defense.attackers.size())
		least = mini(least,game.hp)
		if game.hp<50 and game.bag.count("food")>0 and i%90==0:
			eaten += 1
			await tap(KEY_H)
		if game.rounds==0 and game.seat==0 and i%20==0:
			await tap(KEY_R)
		var body := quarry()
		if body:
			idle = 0
			var eye: Vector3 = game.player.camera.global_position
			var way: Vector3 = body.global_position+Vector3.UP*(1.0+.15*sin(i*.03))-eye
			var flat := Vector2(way.x,way.z).length()
			var want := Vector2(atan2(-way.x,-way.z)+.022*sin(i*.061),atan2(way.y,flat)+.015*cos(i*.047))
			aim.x = wrapf(aim.x+clampf(angle_difference(aim.x,want.x)*.18,-.07,.07),-PI,PI)
			aim.y += clampf((want.y-aim.y)*.18,-.07,.07)
			game.player.rotation.y = aim.x
			game.player.camera.rotation.x = aim.y
			hold(KEY_S,flat<9)
			hold(KEY_A,flat<16 and i/70%2==0)
			hold(KEY_D,flat<16 and i/70%2==1)
			if absf(angle_difference(aim.x,want.x))<.05 and game.delay==0 and game.seat==0 and game.rounds>0:
				var before: int = game.rounds
				click(true)
				await physics_frame
				click(false)
				shots += maxi(0,before-game.rounds)
		else:
			for code in [KEY_S,KEY_A,KEY_D]:
				hold(code,false)
			idle += 1
			# Nobody in sight: turn to whoever is nearest, and go to look after a while.
			var near := INF
			for other in game.yard.defense.attackers:
				if is_instance_valid(other) and other.global_position.distance_to(game.player.position)<near:
					near = other.global_position.distance_to(game.player.position)
					var to: Vector3 = other.global_position-game.player.position
					aim.x = wrapf(aim.x+clampf(angle_difference(aim.x,atan2(-to.x,-to.z)),-.05,.05),-PI,PI)
			aim.y = move_toward(aim.y,0,.02)
			game.player.rotation.y = aim.x
			hold(KEY_W,idle>240 and near>12)
		if idle==0:
			hold(KEY_W,false)
		await physics_frame
	for code in [KEY_S,KEY_A,KEY_D,KEY_W]:
		hold(code,false)
	var end := "died" if game.hp<=0 else "won" if not game.yard.defense.active else "still going"
	print("ODDS %s | %s | try %d | %s | %.0f s | health %d of %d, lowest %d | %d left | %d shots, %d meals, gun %s" % [id,KITS[kit],n+1,end,ticks/60.0,game.hp,game.progress.max_hp(),least,game.yard.defense.attackers.size(),shots,eaten,game.weapon.name])
	if end!="won":
		game.hp = maxi(game.hp,0)
		await wait(120)
		game.front.retry()
		game.front.show_state("")
		paused = false
	for plot in game.plots.sites:
		plot.condition = 1.0
	await wait(30)
