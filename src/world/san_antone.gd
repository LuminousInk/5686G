extends RefCounted

const WALK := "river_walk"
const CLEAR := "rose_watch"
# Canal center is -51 m from the sector origin. East piers reach +7 m,
# counters start at +9.23 m and solid façades at +10.4 m.
const EAST := -42.65
const PAVERS := .38
const Cast = preload("res://world/population/cast.gd")
const Member = preload("res://world/population/resident.gd")
const Guard = preload("res://world/cities/occupation.gd")
var world
var game
var speaking := false
var patrol: Array[Node3D] = []
var elapsed := 0.
var signals: Array[Label3D] = []
var lookout: Member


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
	var model := Cast.person(unit,"rose-1",int(at.z))
	if model:
		model.rotation.y += PI
	else:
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
	if not model:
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
	signals.clear()
	lookout = null
	guard(root,world.sectors.location(id,[EAST,PAVERS,22]),true).rotation.y = PI
	west_bank(root)
	boards(root)
	if secured():
		relight(root)


func west_bank(root: Node3D) -> void:
	# The sentries on the bridge and the counter on the western pavement
	# are separate from the patrol unlocked by Sister Luz on the east bank.
	member(root,19,Vector3(-3.17,5.01,.084),.45,"rose-1","Sister Alba",
		"East bank is shut. Talk to Luz, by the steps.|That red cloth means we'll take in the wounded.")
	member(root,19,Vector3(5.77,7.76,-.24),.1,"warden","Sister Sol",
		"The bells are gone. Now we strike the bridge rail.")
	member(root,33,Vector3(-7.86,.39,3.14),1.44,"porter-los-1","Sister Inés",
		"Two canteens. We boil every drop.","canteen","aid")
	member(root,33,Vector3(-7.42,.39,-2.51),-.31,"rose-1","Sister Pilar",
		"We took the shutters off the hotel to brace that bridge.|See the rose? Bring the wounded here.")
	member(root,-37,Vector3(-7.82,.39,-4.57),PI,"warden","Sister Nieves",
		"Hold your light low. They can still see it through the drain.|South watch has water. Follow the wall.")


func member(root: Node3D,z: int,at: Vector3,yaw: float,key: String,who: String,line: String,
		job := "",parcel := "") -> void:
	var deck: Vector3 = world.sectors.location(WALK,[-51,0,z])
	var p := deck+at
	var foot := root.to_local(p)
	var pos := Vector2(foot.x,foot.z)
	var atlas := p-Vector3(world.position)
	var height: float = atlas.y-world.relief.grade(atlas.x,atlas.z)
	var sister := Member.new()
	root.add_child(sister)
	if not sister.setup(world,key,who,[pos],yaw,line,job,parcel,height-.023):
		sister.free()
	elif who=="Sister Alba":
		lookout = sister


func boards(root: Node3D) -> void:
	var mount := Node3D.new()
	root.add_child(mount)
	mount.global_position = world.sectors.location(WALK,[-51,0,19])
	var kit := preload("res://world/civic.gd").new()
	for side: int in [-1,1]:
		var pos := Vector3(0,5.61,side*1.547)
		kit.place("timber",pos,Vector3(4.112,.89,.129),"422d1e")
		for dy in [-.41,.41]:
			kit.place("steel",pos+Vector3.UP*dy,Vector3(4.16,.074,.185),"886039")
		var panel := Label3D.new()
		mount.add_child(panel)
		panel.position = pos+Vector3.BACK*.083*side
		panel.rotation.y = PI if side<0 else 0.
		panel.text = "EAST CLOSED"
		panel.modulate = Color("faae73")
		panel.outline_size = 4
		panel.font_size = 80
		panel.pixel_size = .00595
		panel.visibility_range_end = 75.
		signals.append(panel)
	kit.publish(mount,"watch",Vector3(4.,1.,1.))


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
	for panel in signals:
		panel.text = "EAST CLEAR"
		panel.modulate = Color("c7efa8")
	if is_instance_valid(lookout):
		lookout.words = "Luz has the watch. We can take the mailboat in.|Two green boards. First time in months.".split("|")
		lookout.turn = 0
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
