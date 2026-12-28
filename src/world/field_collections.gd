extends RefCounted

# Authored positions in the same metre coordinates as the sector JSON. These are
# scenery, not new saveable loot, quest actors or weapon implementations.
const Stock = preload("res://world/model_stock.gd")
const Civic = preload("res://world/civic.gd")
var layout
var root: Node3D


func build(details) -> void:
	layout = details
	root = details.root
	match details.site:
		"fort_hood":
			# Leave the sloped entrance and the path to the plans unobstructed.
			rack(28.7,16.5,0.,"RECON   /   03",[0,3,4,7,16])
			display(24.65,16.53,0.,[65,61,67])
			post(30,57.,21.8,-.54)
			post(19,40.3,15.4,.1)
			at(77,56.5,-6.,.66)
			var transport := at(40,74.,-9.,-.11,14.5,380.)
			Stock.solid(transport,Vector3(3.24,2.16,7.91))
		"capitol":
			rack(-36.,-47.,.16,"RANGER   /   EVIDENCE",[5,11,17])
			post(22,-33.,-45.7,.34)
			at(29,-26.5,-46.,2.75)
			Stock.park(root,41,spot(-19.,-34.6),.33)
			at(78,-45.5,-42.,.02)
		"wattz":
			rack(99.,-25.,.1,"WATTZ   /   RETURNS",[2,8,10,14,18])
			display(105.6,-24.,-.35,[63,66,62])
			post(31,112.,-25.8,-.27)
			Stock.park(root,39,spot(117.,-21.),.23)
		"nukees":
			rack(59.,-61.,-.24,"ROAD CREW   /   TRADE",[1,6,13,15])
			Stock.park(root,47,spot(30.,-30.),-.95)
			Stock.park(root,38,spot(11.84,-25.72),.09)
			Stock.park(root,46,spot(36.,-14.),.11)
			var mill := at(57,137.,-65.,-.34,17.,558.)
			Stock.solid(mill,Vector3(3.,2.38,3.))
		"mission":
			post(34,47.3,-19.6,.35)
			var lab := at(49,57.,-21.,-.54)
			Stock.solid(lab,Vector3(2.25,1.14,1.13))
			display(61.2,-20.,.21,[76,75,70])
		"stockyards":
			rack(-33.,-28.6,.24,"NAVARRO   /   EXCHANGE",[9,12])
			display(-55.,11.,.19,[73,72,68])
			post(28,-45.1,18.6,.45)
			at(58,-59.,11.,.1)
		"eden":
			display(23.5,-44.8,-.5,[69,25])
			at(79,12.,-41.,1.84,.76)
			at(79,13.,-40.2,.49,.53)
		"carswell":
			var down := at(40,23.,26.,.8,13.,420.)
			if down:
				down.rotation.z = .37
				down.position.y -= .82
				Stock.solid(down,Vector3(3.23,2.24,7.9))
			at(27,-48.,-30.,.35,2.95,198.)
		"cota":
			Stock.park(root,45,spot(68.,-58.),.64)
			Stock.park(root,47,spot(70.6,-59.),.31)
			Stock.park(root,42,spot(84.,-59.),.39)
		"gruene":
			display(-51.69,-11.12,.22,[68,72,73])
			at(58,-55.8,-10.96,PI*.45)
			at(29,-50.,-10.,-.73)
		"dealey":
			tower(227.,-41.,.15,52.)
		"robco":
			tower(-59.,42.,-.36,42.)
			at(78,-16.,-60.,-.69)
		"paluxy":
			at(65,-12.6,24.7,-.74)
			at(61,-10.9,25.,.47)
	layout = null
	root = null


func in_store(deck: Node3D) -> void:
	# FloorCenter is 20 metres east of the named site's X coordinate.
	root = deck
	storefront()
	display(10.,6.,-.44,[74,20,26])
	var cart := at(53,-9.2,7.5,.28)
	Stock.solid(cart,Vector3(2.3,1.26,1.35))
	var pest := at(32,8.6,9.8,-1.2,.51,47.)
	Stock.cycle(pest,"giant_cockroach_armature|idle",.76)
	root = null


func spot(x: float,z: float) -> Vector3:
	return layout.location(x,z) if layout else Vector3(x,0.,z)


func at(slot: int,x: float,z: float,yaw: float,size := 0.,distance := 159.) -> Node3D:
	return Stock.place(root,slot,spot(x,z),yaw,size,distance)


func post(slot: int,x: float,z: float,yaw: float) -> void:
	Stock.solid(at(slot,x,z,yaw),Vector3(.56,1.41,.44))


func tower(x: float,z: float,yaw: float,height: float) -> void:
	var p := spot(x,z)
	var local: Vector3 = p+root.global_position-layout.world.position
	for road in layout.world.roads:
		if road.nearby(local,height*.37):
			return
	var block := Stock.place(root,55,p-Vector3.UP*1.5,yaw,height,955.)
	Stock.solid(block,Stock.dimensions(55,height)*Vector3(.92,.95,.86))


func station(x: float,z: float,yaw: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.transform = Transform3D(Basis(Vector3.UP,yaw),spot(x,z))
	root.add_child(pivot)
	return pivot


func stocked(items: Array) -> Array[int]:
	var available: Array[int] = []
	for slot: int in items:
		if Stock.available(slot):
			available.append(slot)
	return available


func display(x: float,z: float,yaw: float,selection: Array) -> void:
	var items := stocked(selection)
	if items.is_empty():
		return
	var table := station(x,z,yaw)
	var kit := Civic.new()
	var span := items.size()*.96+.21
	kit.place("steel",Vector3(0.,.81,0.),Vector3(span,.12,1.04),"926844")
	for i: float in [-1.,1.]:
		kit.place("steel",Vector3(i*(span*.5-.21),.21,0.),Vector3(.16,1.12,.92),"38595a")
	for i in items.size():
		var slot: int = items[i]
		var p := Vector3((i-(items.size()-1)*.5)*.96,.87,0.)
		var size := .34 if slot in [20,25,26,62] else 0.
		var angle := -PI*.5 if slot==66 else sin(slot)*.42
		Stock.place(table,slot,p,angle,size,63.)
	kit.publish(table,"wayfinding",Vector3.ONE)
	Stock.solid(table,Vector3(span,.89,1.04))


func rack(x: float,z: float,yaw: float,title: String,selection: Array) -> void:
	var items := stocked(selection)
	if items.is_empty():
		return
	var frame := station(x,z,yaw)
	var kit := Civic.new()
	var cols := ceili(items.size()*.5)
	var width := cols*1.48+.24
	var depth := .65
	for slot: int in items:
		var span := Stock.dimensions(slot)
		depth = maxf(depth,minf(span.x,span.z)+.24)
	kit.place("steel",Vector3(0.,1.29,-.27),Vector3(width,2.53,.15),"42514e")
	for i in 3:
		var h := .33+i*.83
		kit.place("steel",Vector3(0.,h,depth*.5-.325),Vector3(width,.093,depth),"7b5b41")
	for i in cols+1:
		kit.place("steel",Vector3(-width*.5+.12+i*1.48,1.19,-.15),
			Vector3(.094,2.92,.47),"773929")
	for i in items.size():
		var slot: int = items[i]
		var dim := Stock.dimensions(slot)
		var turn := PI*.5 if dim.z>dim.x else 0.
		var foot := Vector3((i%cols-(cols-1)*.5)*1.48,.379+floorf(float(i)/cols)*.83,depth*.5-.25)
		Stock.place(frame,slot,foot,turn,0.,81.)
	# Front fascia above the stock. The label must clear both shelf posts.
	kit.place("steel",Vector3(0.,2.32,.136),Vector3(width,.52,.13),"1c3939")
	kit.place("steel",Vector3(0.,2.62,.15),Vector3(width+.1,.074,.45),"836447")
	kit.place("lamp",Vector3(0.,2.053,.31),Vector3(width-.34,.051,.094),"ffe2a7")
	for side: float in [-1.,1.]:
		for y: float in [2.18,2.49]:
			kit.place("round",Vector3((width*.5-.085)*side,y,.209),Vector3.ONE*.055,"d3bb88")
	for i in 2:
		var level := .33+i*.83
		for j in cols:
			var plate_x := (j-(cols-1.)*.5)*1.48
			kit.place("steel",Vector3(plate_x,level,depth-.31),Vector3(.53,.112,.044),"343631")
			kit.place("stone",Vector3(plate_x,level,depth-.282),Vector3(.39,.066,.019),"c5b899")
		kit.place("steel",Vector3(0.,level+.121,depth-.35),Vector3(width,.034,.028),"ae7741")
		for side: float in [-1.,1.]:
			kit.place("steel",Vector3((width*.5-.04)*side,level+.05,depth-.348),Vector3(.055,.16,.036),"a58053")
	kit.publish(frame,"wayfinding",Vector3.ONE)
	var light := OmniLight3D.new()
	light.position = Vector3(0.,1.84,depth+.25)
	light.light_color = Color("ffe4bb")
	light.omni_range = 3.38
	light.light_energy = 1.28
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.
	frame.add_child(light)
	Stock.solid(frame,Vector3(width,2.5,depth-.03),Vector3(0.,0.,depth*.5-.325))
	var sign := Label3D.new()
	sign.text = title
	sign.pixel_size = minf(.0035,(width-.22)/(title.length()*34.))
	sign.font_size = 52
	sign.position = Vector3(0.,2.32,.211)
	sign.modulate = Color("f7d9a6")
	sign.visibility_range_end = 52.
	frame.add_child(sign)


func storefront() -> void:
	# The furniture set has hanging fittings. Supply three supporting walls
	# and a lintel at the mart's surviving shop window.
	if not Stock.available(51):
		return
	var room := station(19.5,-5.1,0.)
	var kit := Civic.new()
	kit.place("stone",Vector3(0.,-.12,0.),Vector3(7.4,.32,6.4),"807265")
	kit.place("stone",Vector3(0.,1.71,-3.),Vector3(7.1,3.59,.24),"ac9276")
	kit.place("steel",Vector3(0.,3.51,0.),Vector3(7.47,.29,6.39),"665248")
	Stock.solid(room,Vector3(7.1,3.49,.24),Vector3(0.,0.,-3.))
	for x: float in [-2.36,2.66]:
		var p := Vector3(x,0.,0.)
		kit.place("stone",p+Vector3.UP*1.72,Vector3(.19,3.5,6.26),"917462")
		Stock.solid(room,Vector3(.2,3.5,6.26),p)
	kit.place("steel",Vector3(-.061,3.12,-.4),Vector3(.031,.66,.031),"4d453e")
	kit.publish(room,"wayfinding",Vector3.ONE)
	var light := OmniLight3D.new()
	light.position = Vector3(-.061,2.49,.38)
	light.light_color = Color("ffdbac")
	light.light_energy = 3.75
	light.omni_range = 5.9
	light.distance_fade_enabled = true
	light.distance_fade_begin = 20.
	room.add_child(light)
	# The original shelf and curtains share a 27.6-degree wall axis.
	Stock.place(room,51,Vector3(0.,.04,-.1),-.482,6.38,121.)
	Stock.place(room,60,Vector3(2.47,.83,0.),PI,3.77,128.)
	Stock.solid(room,Vector3(4.09,.95,.31),Vector3(.32,0.,2.14))
	Stock.solid(room,Vector3(2.6,.89,.76),Vector3(-.42,0.,-2.32))
