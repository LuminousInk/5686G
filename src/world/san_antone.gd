extends RefCounted

const WALK := "river_walk"
const CLEAR := "rose_watch"
# Canal center is -51 m from the sector origin. East piers reach +7 m,
# counters start at +9.23 m and solid façades at +10.4 m.
const EAST := -42.65
const PAVERS := .38
const Guard = preload("res://world/cities/occupation.gd")
var world
var game
var speaking := false
var patrol: Array[Node3D] = []
var elapsed := 0.


func setup(corridor) -> void:
	world = corridor
	game = world.game
	world.sectors.sector_started.connect(dress)


func secured() -> bool:
	return game.saves.deltas.sectors.get(WALK,{}).has(CLEAR)


func defeated(i: int) -> bool:
	return game.saves.deltas.sectors.get(WALK,{}).has("boat_ghoul_"+str(i))


func guard(root: Node3D, at: Vector3, contact := false) -> Node3D:
	var unit := StaticBody3D.new()
	root.add_child(unit)
	unit.global_position = at
	var kit := preload("res://world/civic.gd").new()
	var maker := Guard.new()
	maker.k = kit
	maker.resident("mother_superia")
	kit.publish(unit,"sister",Vector3(.65,1.8,.55))
	var hit := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.85
	shape.radius = .34
	hit.shape = shape
	hit.position.y = .93
	unit.add_child(hit)
	var gun: Dictionary = world.resolver.spec("weapon.deliverance_flamer",Vector3(.21,.32,.92),Color("773318"),"Deliverance")
	gun.collision = "none"
	var weapon: Node3D = world.resolver.create(gun)
	weapon.position = Vector3(.31,.8,-.32)
	unit.add_child(weapon)
	if contact:
		unit.set_meta("rose_contact",true)
		game.hub.sign_at(unit,"SISTER LUZ",Vector3.UP*2.14)
	return unit


func dress(id: String,_entries: Array) -> void:
	if id not in [WALK,"mission"]:
		return
	var root: Node3D = world.sectors.loaded[id]
	if id=="mission":
		var room := preload("res://interiors/infirmary.tscn").instantiate()
		root.add_child(room)
		room.global_position = world.sectors.location(id,[45,0,-30])
		preload("res://world/garden.gd").probe(room,Vector3(0,2,0),Vector3(7.8,4.,7.8))
		for x in [49,59]:
			var sentry := guard(root,world.sectors.location(id,[x,0,-14]))
			sentry.rotation.y = PI
			var wall: Dictionary = world.resolver.spec("prop.sandbag_wall",Vector3(18,1,1.1),Color("a38561"),"Rose barricade")
			var body: Node3D = world.resolver.create(wall)
			root.add_child(body)
			body.global_position = world.sectors.location(id,[x+(-7 if x==49 else 7),0,-12])
		return
	patrol.clear()
	guard(root,world.sectors.location(id,[EAST,PAVERS,22]),true).rotation.y = PI
	if secured():
		relight(root)


func talk() -> bool:
	speaking = true
	game.player.set_paused(true)
	if secured():
		game.modal = "SISTER LUZ\n\nTwo lamps on the water. Every boatman knows what it means. Safe passage.\n\n1    Leave"
	elif defeated(0) and defeated(1):
		game.modal = "SISTER LUZ\n\nYou cleared the landing. Give me the word and the sisters will hold it.\n\n1    Light the crossing and post the watch\n2    Wait until I return"
	else:
		game.modal = "SISTER LUZ\n\nTwo ferals between here and the boat landing. Clear the east bank, then come back. We have a mailboat due tonight.\n\n1    I'll take the bank\n2    Leave"
	return true


func answer(key: int) -> void:
	if key not in [KEY_ESCAPE,KEY_1,KEY_2]:
		return
	speaking = false
	game.modal = ""
	game.player.set_paused(false)
	if key!=KEY_1 or secured():
		return
	if not defeated(0) or not defeated(1):
		game.notify("Clear the east bank and return to Sister Luz")
		return
	game.saves.deltas.record(WALK,CLEAR,{"kind":"opened"})
	relight(world.sectors.loaded[WALK])
	game.progress.gain(65)
	game.notify("Ashen Rose watch posted    +65 XP    /    F3   Night Mail")


func relight(root: Node3D) -> void:
	for z in [-6,16]:
		var p: Vector3 = world.sectors.location(WALK,[EAST,PAVERS,z])
		patrol.append(guard(root,p))
		var pole := Node3D.new()
		root.add_child(pole)
		pole.global_position = p+Vector3.LEFT*2.77
		game.hub.part(pole,Vector3.UP*2.4,Vector3(.12,4.8,.12),"59483c")
		game.hub.part(pole,Vector3.UP*4.8,Vector3(.68,.35,.41),"a4885b")
		var lamp := SpotLight3D.new()
		pole.add_child(lamp)
		lamp.position = Vector3(0,4.6,-.22)
		lamp.rotation_degrees.x = -55
		lamp.spot_angle = 56
		lamp.spot_range = 20
		lamp.light_energy = 18
		lamp.light_color = Color("ffe1a6")


func update(dt: float) -> void:
	elapsed += dt
	for i in patrol.size():
		var unit := patrol[i]
		if not is_instance_valid(unit):
			continue
		var phase := elapsed*.29+i*PI
		unit.global_position = world.sectors.location(WALK,[EAST-.48+i*.96,PAVERS,-1.+sin(phase)*9.])
		unit.rotation.y = PI if cos(phase)>0 else 0.
