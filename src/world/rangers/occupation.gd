extends RefCounted

# All services have a visible supply chain. A grain elevator feeds the
# exchange, poles serve the radios, and a cistern feeds the water troughs.
const Batch = preload("res://world/static_batch.gd")
const Stock = preload("res://world/model_stock.gd")
const Plants = preload("res://world/dry_scrub.gd")
const WOOD := "714631"
const INK := "352e2a"
const OXIDE := "9f482a"
const METAL := "857568"
const GREEN := "4d665a"
const CANVAS := "b7996b"
var lot
var rng := RandomNumberGenerator.new()
var plants := Plants.new()
var clusters := {}


func stock(site,info: Dictionary) -> void:
	lot = site
	rng.seed = info.id.hash()*325
	var town: bool = info.kind=="Village"
	var x := 27.32 if town else 22.89
	var z := 31.5 if town else 20.67
	for side in [-1.,1.]:
		nest(Vector2(side*x,z),21,4.7)
		nest(Vector2(side*x,-z*.74),18,4.4)
		nest(Vector2(side*4.41,z+3.66),9,1.86)
		for index in 5:
			nest(Vector2(side*(x+.45),rng.randf_range(-z*.5,z)),8,1.54)
	for i in 34:
		var across := rng.randf_range(4.2,7.)*(-1 if i%2 else 1)
		nest(Vector2(across,rng.randf_range(z+1.,info.length-14.)),3,.84)
	if town:
		nest(Vector2(-10.15,1.38),9,1.84)
		nest(Vector2(9.03,-15.2),14,3.14)
		nest(Vector2(16.8,-13.3),9,2.09)
		nest(Vector2(-14.15,18.54),17,2.61)
		nest(Vector2(-21.71,10.23),19,2.355)
		utility(info.id=="elgin_switch")
		if info.id=="elgin_switch":
			elevator()
		else:
			clinic()
	else:
		nest(Vector2(-12.,-12.),11,4.32)
		nest(Vector2(-14.,10.12),9,2.62)
		nest(Vector2(-6.83,-3.14),8,2.159)
		nest(Vector2(4.53,-1.),13,1.01)
		washline(Vector2(-18.24,-3.31),Vector2(-18.27,4.7))
		irrigate(info.id)
	for id in clusters:
		clusters[id].publish(lot.body,"Yucca_%s"%id,Plants.material(),163.)


func nest(center: Vector2,n: int,radius: float) -> void:
	var species := [0,1,1,2,3,6,7,8,9,10]
	for k in n:
		var pos := center+Vector2.from_angle(rng.randf()*TAU)*radius*sqrt(rng.randf())
		if absf(pos.x)<3.16:
			continue
		var p: Vector3 = lot.at(pos.x,pos.y)
		if k%6==0:
			var r := rng.randf_range(.13,.396)
			var spin := Basis(Vector3.UP,k*1.89)*Basis(Vector3.RIGHT,rng.randf_range(-.31,.31))
			lot.part("stone",p,Vector3(1.22*r,r*.74,r*.972),"87735b",spin)
		var id: int = species[rng.randi()%species.size()]
		if not clusters.has(id):
			var batch := Batch.new()
			batch.template = plants.mesh(id)
			clusters[id] = batch
		var scale := rng.randf_range(.28,.91)
		var b := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(scale,scale*rng.randf_range(.56,1.03),scale))
		clusters[id].add(Transform3D(b,p),Color(1.,rng.randf_range(.73,1.),.753))


func utility(north: bool) -> void:
	var side := -1. if north else 1.
	var previous := Vector3.ZERO
	for z in [-20.6,1.,19.,36.,53.]:
		var p: Vector3 = lot.at(side*(7.7 if z>33. else 14.12),z)
		var top := p+Vector3.UP*rng.randf_range(7.67,9.37)
		var lift := top+Vector3.RIGHT*rng.randf_range(-.39,.29)
		lot.beam(p-Vector3.UP*.27,lift,.236,WOOD,"board")
		lot.shape(p+Vector3.UP*1.23,Vector3(.28,2.46,.28))
		lot.part("board",lift,Vector3(2.68,.17,.191),WOOD)
		for s: float in [-1.,1.]:
			var point := lift+Vector3(s*.97,.185,0)
			lot.part("drum",point,Vector3(.14,.26,.14),INK)
			lot.beam(lift-Vector3.UP*.83,point,.069,INK)
			if previous!=Vector3.ZERO:
				lot.wire(previous+Vector3(s*.97,.185,0),point,1.62 if s<0. else 1.02,.04)
		previous = lift
	for a in [[-8.,17.],[7.7,23.4],[-7.,30.],[-19.,-4.1]]:
		var p: Vector3 = lot.at(a[0],a[1])
		var key := "BlueBarrel_LOD2" if a[1]>19 else "RedBarrel_LOD2"
		var drum := Stock.place(lot.body,54,p,.16,.956,167.,key)
		if drum:
			Stock.solid(drum,Vector3(.55,.87,.57))
		else:
			lot.part("drum",p+Vector3.UP*.45,Vector3(.6,.91,.62),OXIDE,Basis.IDENTITY,true)
	for s in [-1.,1.]:
		var base: Vector3 = lot.at(s*7.39,33.111)
		for j in 3:
			var p := base+Vector3(.08*j,.257*j,0)
			if not Stock.place(lot.body,54,p,j*.738,.776,131.,"Tyre_LOD2"):
				lot.part("drum",p+Vector3.UP*.12,Vector3(.724,.211,.724),INK)
		var start: Vector3 = lot.at(s*17.4,30.94)
		lot.piece("railing" if s<0 else "stockade",start-Vector3.UP*.121,5.27,.05)
	washline(Vector2(-24.,-8.92),Vector2(-16.78,-7.9))


func washline(a: Vector2,b: Vector2) -> void:
	var start: Vector3 = lot.at(a.x,a.y)
	var end: Vector3 = lot.at(b.x,b.y)
	for p in [start,end]:
		lot.beam(p-Vector3.UP*.12,p+Vector3.UP*2.78,.118,WOOD,"board")
	lot.wire(start+Vector3.UP*2.65,end+Vector3.UP*2.65,.233,.023)
	var yaw := atan2(a.y-b.y,b.x-a.x)
	for i in range(1,8):
		var t := i*.125
		var len := rng.randf_range(.61,1.155)
		var p := start.lerp(end,t)+Vector3.UP*(2.657-.932*t*(1.-t)-len*.5)
		var tint := "ac6446" if i%3==0 else ("d3b993" if i%2 else "426567")
		lot.part("board",p,Vector3(.64,len,.018),tint,Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,.193*i*.24))


func sacks(x: float,z: float,n: int) -> void:
	var p: Vector3 = lot.at(x,z)
	lot.part("board",p+Vector3.UP*.021,Vector3(2.58,.431,1.49),WOOD,Basis.IDENTITY,true)
	lot.shape(p+Vector3.UP*.511,Vector3(2.355,.98,1.245))
	for j in n:
		for c in range(4-j):
			for k in 2:
				var point := p+Vector3((c-(3-j)*.5)*.566,.482+.386*j,(k-.5)*.671)
				var b := Basis(Vector3.UP,rng.randf_range(-.218,.23))
				lot.part("round",point,Vector3(.581,.567,.736),CANVAS if k==0 else "a18253",b)
				lot.part("board",point,Vector3(.139,.445,.724),"725645" if j%2 else GREEN,b)


func elevator() -> void:
	var a: Vector3 = lot.at(16.9,19.77)+Vector3.UP*9.812
	var b: Vector3 = lot.at(22.84,19.77)+Vector3.UP*8.378
	var end: Vector3 = lot.at(8.44,7.77)+Vector3.UP*3.46
	for point in [a,b]:
		lot.part("steel",point,Vector3(2.,1.139,2.08),OXIDE)
		lot.beam(point,a,.649,INK)
	for s: float in [-1.,1.]:
		var off := Vector3(s*.54,0,0)
		lot.beam(a+off,end+off,.151,INK)
		lot.beam(a+off+Vector3.UP*.71,end+off+Vector3.UP*.71,.088,OXIDE)
		for j in 13:
			var k := a.lerp(end,j/13.)+off
			lot.beam(k,k+Vector3.UP*.81,.086,INK)
			lot.beam(k,a.lerp(end,(j+1)/13.)+off+Vector3.UP*.71,.054,METAL)
	lot.beam(a,end,.743,"6f5946")
	lot.beam(end,lot.at(8.44,7.77),.44,OXIDE)
	sacks(6.45,8.34,3)
	sacks(8.79,10.,2)
	sacks(-11.96,-.478,3)
	sacks(-9.42,-.16,2)
	var gate: Vector3 = lot.at(-18.2,31.54)
	lot.piece("hoarding",gate,5.36,.016)
	for i in 6:
		var p: Vector3 = lot.at(-21.+i*1.81,29.41)
		lot.part("board",p+Vector3.UP*.583,Vector3(1.75,1.17,1.396),CANVAS,Basis.IDENTITY,true)


func clinic() -> void:
	var medic: Vector3 = lot.at(-7.791,-15.7)+Vector3.UP*5.41
	lot.beam(medic-Vector3.UP*2.26,medic,.149,INK)
	lot.part("steel",medic,Vector3(2.54,2.51,.16),"ded2bc")
	lot.part("steel",medic+Vector3.BACK*.116,Vector3(1.964,.63,.102),GREEN)
	lot.part("steel",medic+Vector3.BACK*.118,Vector3(.61,1.921,.102),GREEN)
	var basin: Vector3 = lot.at(-8.11,-2.493)
	lot.part("drum",basin+Vector3.UP*.446,Vector3(.711,.881,.717),GREEN)
	Stock.place(lot.body,76,basin+Vector3.UP*.89,.31,.423,75.)
	var depot: Vector3 = lot.at(-16.,30.88)
	lot.piece("wire",depot-Vector3.UP*.114,6.67,.034)
	var ride := Stock.park(lot.body,38,lot.at(-12.76,13.6),-1.11,9.67)
	if ride==null:
		lot.piece("hauler",lot.at(-10.64,14.19),6.59,-.977,true)
	for j in 3:
		var p: Vector3 = lot.at(6.68+j*1.698,7.27)
		lot.piece("oil_drums",p-Vector3.UP*.098,1.64,.234*j,true)


func irrigate(id: String) -> void:
	var well := id=="brushy_wells"
	var p: Vector3 = lot.at(-6.09,-8.646)
	var length := 6.48 if well else 3.52
	var wet := p+Vector3(0,.511,1.84+length*.5)
	lot.part("steel",wet-Vector3.UP*.38,Vector3(1.1,.65,length),OXIDE,Basis.IDENTITY,true)
	for side in [-1.,1.]:
		lot.part("board",wet+Vector3(.51*side,0,0),Vector3(.096,.38,length),WOOD)
		lot.part("steel",wet+Vector3(0,0,length*.5*side),Vector3(1.117,.38,.09),OXIDE)
	var liquid := MeshInstance3D.new()
	liquid.mesh = BoxMesh.new()
	liquid.scale = Vector3(.979,.102,length-.06)
	liquid.position = wet+Vector3.UP*.029
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("36535a")
	mat.roughness = .19
	mat.metallic = .34
	mat.normal_enabled = true
	mat.normal_texture = preload("res://world/materials/dry_river_pebbles_normal.webp")
	mat.normal_scale = .131
	liquid.material_override = mat
	lot.body.add_child(liquid)
	lot.beam(p+Vector3.UP*.14,p+Vector3.UP*1.428,.144,METAL,"drum")
	lot.beam(p+Vector3.UP*1.382,p+Vector3(0,1.38,2.416),.147,METAL,"drum")
	lot.beam(p+Vector3(0,1.382,2.416),p+Vector3(0,1.18,2.416),.145,METAL,"drum")
	if id=="creedmoor":
		sacks(-8.904,11.47,3)
		sacks(-6.26,12.34,2)
		var scare: Vector3 = lot.at(10.84,2.996)
		lot.beam(scare,scare+Vector3.UP*3.28,.116,WOOD,"board")
		lot.beam(scare+Vector3(-1.54,2.58,0),scare+Vector3(1.57,2.396,0),.11,WOOD,"board")
		lot.part("round",scare+Vector3.UP*2.191,Vector3(.647,1.039,.418),GREEN)
		lot.part("round",scare+Vector3.UP*2.95,Vector3(.496,.572,.483),CANVAS)
		lot.part("drum",scare+Vector3.UP*3.198,Vector3(.894,.086,.879),WOOD)
		lot.part("round",scare+Vector3.UP*3.294,Vector3(.596,.326,.611),WOOD)
