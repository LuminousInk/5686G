extends RefCounted

# The street kit is an attachment of the replaceable sector slot. All dimensions
# are in metres. Keep the walking spine and the vehicle spawn clear.
const Civic = preload("res://world/civic.gd")
const IRON := "403e3c"
const OAK := "815233"
const WOOD := "bd8852"
const WHITE := "ead7a7"
const RED := "993623"
const TEAL := "376b63"
const BLACK := "201f1f"
const GOLD := "d58b31"
var streamer
var kit
var site: String
var origin: Vector3
var root_node: Node3D
var rng := RandomNumberGenerator.new()


func dress(root: Node3D, id: String) -> void:
	site = id
	root_node = root
	origin = streamer.location(id,[0,0,0]) if streamer else root.global_position
	rng.seed = id.hash()
	kit = Civic.new()
	match id:
		"capitol": inspection()
		"mission": hospice()
		"river_walk": cantina()
		"stockyards": exchange()
		"dealey": fallout()
		_: return
	var body := StaticBody3D.new()
	body.name = "StreetFurniture"
	root.add_child(body)
	var detail := Node3D.new()
	body.add_child(detail)
	kit.publish(detail,"street",Vector3.ONE)
	kit = null


func point(x: float, z: float) -> Vector3:
	var up := .38 if site=="river_walk" else 0.
	if streamer:
		return streamer.location(site,[x,up,z])-origin
	return Vector3(x,up,z)


func box(p: Vector3, size: Vector3, tint: String, spin := Basis.IDENTITY) -> void:
	kit.place("stone",p,size,tint,spin)


func post(p: Vector3, w: float, h: float, hue: String) -> void:
	kit.place("drum",p+Vector3.UP*h*.5,Vector3(w,h,w),hue)


func beam(a: Vector3,b: Vector3,w: float,tint: String) -> void:
	var axis := Basis(Quaternion(Vector3.UP,a.direction_to(b)))
	box((a+b)*.5,Vector3(w,a.distance_to(b)+.006,w),tint,axis)


func plank(p: Vector3,w: float,title: String,paint: String) -> void:
	box(p,Vector3(w,.56,.09),paint)
	for side in [-1,1]:
		box(p+Vector3.UP*(.26*side),Vector3(w+.03,.035,.112),WHITE)
		for x in [-1,1]:
			kit.place("round",p+Vector3(x*(w*.5-.093),side*.176,.05),Vector3.ONE*.05,IRON)
	kit.labels.append([p+Vector3.BACK*.055,minf(.005,w/(title.length()*34.)),51,Color(WHITE),title])


func canopy(p: Vector3,title: String,paint: String) -> void:
	for x in [-1.74,1.74]:
		for z in [-1.12,1.12]:
			box(p+Vector3(x,1.31,z),Vector3(.093,2.74,.093),IRON)
			beam(p+Vector3(x,2.04,z),p+Vector3(x*.7,2.61,z),.07,WOOD)
		beam(p+Vector3(x,2.58,-1.22),p+Vector3(x,2.58,1.22),.08,WOOD)
	for z in [-1.12,1.12]:
		box(p+Vector3(0,2.64,z),Vector3(3.76,.095,.09),OAK)
	for j in 16:
		var hue := paint if j%4!=1 else WHITE
		var x := (j-7.5)*.245
		box(p+Vector3(x,2.89,0),Vector3(.245,.04,2.92),hue,Basis(Vector3.RIGHT,.114))
		box(p+Vector3(x,2.62,1.444),Vector3(.243,rng.randf_range(.21,.36),.037),hue)
	box(p+Vector3(0,.434,.8),Vector3(3.28,.86,.61),OAK)
	box(p+Vector3(0,.87,.8),Vector3(3.55,.09,.75),WOOD)
	for i in 14:
		box(p+Vector3((i-6.5)*.23,.416,1.125),Vector3(.221,.8,.028),paint if i%3 else OAK)
	plank(p+Vector3(0,2.19,1.17),3.32,title,paint)
	kit.boxes.append([p+Vector3(0,1.19,0),Vector3(3.56,2.38,2.3)])


func crate(p: Vector3, hue := WOOD) -> void:
	box(p+Vector3.UP*.3,Vector3(.86,.58,.65),OAK)
	for side in [-1,1]:
		for i in 4:
			box(p+Vector3(0,.079+i*.148,side*.34),Vector3(.88,.137,.038),hue)
		box(p+Vector3(side*.397,.3,0),Vector3(.078,.62,.77),IRON)
		beam(p+Vector3(-.36,.061,side*.375),p+Vector3(.36,.54,side*.375),.058,WOOD)
	kit.boxes.append([p+Vector3.UP*.3,Vector3(.87,.6,.75)])


func barrel(p: Vector3, hue: String) -> void:
	post(p,.614,.92,hue)
	for y in [.02,.26,.65,.9]:
		post(p+Vector3.UP*y,.641,.036,IRON)
	post(p+Vector3(.16,.92,.1),.09,.026,BLACK)
	kit.boxes.append([p+Vector3.UP*.46,Vector3(.58,.92,.58)])


func bottles(p: Vector3,count: int) -> void:
	for j in count:
		var at := p+Vector3(j*.142,0,rng.randf_range(-.06,.06))
		var hue: String = [TEAL,OAK,BLACK][rng.randi()%3]
		var h := rng.randf_range(.136,.24)
		post(at,.092,h,hue)
		post(at+Vector3.UP*h,.041,.101,hue)
		post(at+Vector3.UP*.055,.094,.066,WHITE)
		post(at+Vector3.UP*(h+.097),.05,.015,RED)


func garland(a: Vector3,b: Vector3,drop: float,colors: Array) -> void:
	var prev := a
	for j in range(1,21):
		var u := j*.05
		var at := a.lerp(b,u)-Vector3.UP*drop*4*u*(1.-u)
		beam(prev,at,.025,BLACK)
		if j%2:
			beam(at,at-Vector3.UP*.16,.036,IRON)
			kit.place("beacon",at-Vector3.UP*.20,Vector3(.129,.168,.129),colors[j/2%colors.size()])
		prev=at


func inspection() -> void:
	var shack := point(-62,-63)
	canopy(shack,"RANGER  •  INTAKE",TEAL)
	for i in 5:
		box(shack+Vector3(-.85,.932+i*.034,.82),Vector3(.33,.032,.23),WHITE,Basis(Vector3.UP,i*.091))
	box(shack+Vector3(.92,1.09,.8),Vector3(.59,.36,.34),IRON)
	for j in 9:
		box(shack+Vector3(.79+j*.032,1.08,.98),Vector3(.016,.23,.02),BLACK)
	beam(shack+Vector3(1.1,1.24,.68),shack+Vector3(1.23,1.91,.65),.022,BLACK)
	for side in [-1,1]:
		var at := point(-55+side*4.6,-55)
		box(at+Vector3.UP*.6,Vector3(2.9,.32,.12),BLACK)
		for j in 8:
			box(at+Vector3((j-3.5)*.36,.6,.07),Vector3(.162,.345,.02),GOLD,Basis(Vector3.BACK,.44))
		for x in [-1.14,1.14]:
			for z in [-.36,.36]:
				beam(at+Vector3(x,0,z),at+Vector3(x,.81,0),.07,OAK)
		kit.boxes.append([at+Vector3.UP*.4,Vector3(2.92,.8,.62)])
		barrel(point(-55+side*7.8,-56),TEAL)
	var board := point(-47,-61)
	for x in [-1.45,1.45]:
		post(board+Vector3.RIGHT*x,.11,2.81,IRON)
	box(board+Vector3.UP*1.4,Vector3(3.1,1.61,.18),OAK)
	plank(board+Vector3.UP*2.49,3.25,"MISSING   /   DISTRICT  4",RED)
	for i in 12:
		var p := board+Vector3((i%6-2.5)*.468,1.05+(i/6)*.71,.11)
		box(p,Vector3(.4,.592,.02),WHITE,Basis(Vector3.BACK,rng.randf_range(-.1,.1)))
		box(p+Vector3(0,.064,.018),Vector3(.24,.235,.02),IRON)
		for j in 3:
			box(p+Vector3(0,-.126-j*.054,.018),Vector3(.27,.019,.02),OAK)
	kit.boxes.append([board+Vector3.UP*1.34,Vector3(3.1,2.68,.2)])


func hospice() -> void:
	avenue()
	var p := point(61,-30)
	canopy(p,"ASHEN ROSE   /   TONICS",RED)
	bottles(p+Vector3(-1.47,.92,.84),6)
	bottles(p+Vector3(.41,.92,.81),8)
	for x in [-1.,1.]:
		crate(p+Vector3(x*2.35,0,.83),WHITE)
		box(p+Vector3(x*2.35,.32,1.24),Vector3(.3,.086,.04),RED)
		box(p+Vector3(x*2.35,.32,1.24),Vector3(.087,.31,.04),RED)
	for i in 3:
		var cot := point(42.1+1.36*i,-30)
		box(cot+Vector3.UP*.55,Vector3(.92,.14,2.11),WHITE)
		box(cot+Vector3(0,.66,.32),Vector3(.96,.104,1.34),TEAL)
		kit.place("round",cot+Vector3(0,.693,-.74),Vector3(.77,.26,.48),WHITE)
		for side in [-1,1]:
			for z in [-1.,1.]:
				beam(cot+Vector3(.43*side,0,z),cot+Vector3(-.43*side,.57,z),.062,IRON)
		kit.boxes.append([cot+Vector3.UP*.356,Vector3(.92,.71,2.1)])
	for x in [43.,63.]:
		post(point(x,-31),.097,5.1,OAK)
	garland(point(43,-31)+Vector3.UP*5,point(63,-31)+Vector3.UP*5,1.1,["ffcf83","ffa960"])


func cantina() -> void:
	for i in 5:
		var z := 27.-14*i
		var side := 1 if i%2==0 else -1
		var table := point(-51+side*9.61,z)
		for x in [-.23,.23]:
			for end in [-1.,1.]:
				post(table+Vector3(x,0,end),.072,.83,OAK)
		box(table+Vector3.UP*.82,Vector3(.75,.085,2.46),WOOD)
		for j in 4:
			bottles(table+Vector3(-.14,.864,(j-1.5)*.47),3)
		kit.boxes.append([table+Vector3.UP*.46,Vector3(.76,.92,2.43)])
		garland(point(-61.3,z)+Vector3.UP*6,point(-40.7,z)+Vector3.UP*6,1.53,["ffc563","fb7b44","68ceb9"])
		if i<3:
			var sign_pos := point(-51+side*8.58,z)+Vector3.UP*2.56
			plank(sign_pos,2.54,["LA RIBERA","CANTINA","CERRADO"][i],TEAL if i<2 else RED)
			for x in [-.9,.9]:
				beam(sign_pos+Vector3.RIGHT*x,sign_pos+Vector3(x,.96,0),.027,BLACK)


func exchange() -> void:
	for side in [-1,1]:
		var at := point(-5+side*8,-2 if side<0 else 24)
		canopy(at,"MIRELES   /   REMEDIOS" if side<0 else "HARKINS   /   SALVAGE",TEAL if side<0 else RED)
		bottles(at+Vector3(-1.29,.919,.81),7)
		for i in 4:
			crate(at+Vector3(2.4*side,0,i*.86-1.22),WOOD if i%2 else RED)
		crate(at+Vector3(2.4*side,.614,.5),TEAL)
	for x in [-13,3]:
		post(point(x,31),.153,5.44,IRON)
		barrel(point(x+.72,31),RED)
	garland(point(-13,31)+Vector3.UP*5.4,point(3,31)+Vector3.UP*5.4,1.13,["ffb64a","ffdec3"])
	var auction := point(-13,22)
	canopy(auction,"NAVARRO   /   LOT  22",GOLD)
	for j in 3:
		var slot := auction+Vector3(-1+j,1.22,.92)
		box(slot,Vector3(.77,.57,.18),BLACK)
		kit.labels.append([slot+Vector3.BACK*.11,.007,58,Color(WHITE),str([0,4,7][j])])


func fallout() -> void:
	var tower := point(90,-24)
	for i in 8:
		var axis := Basis(Vector3.UP,i*PI/4.)
		for y in [-3.,1.,5.]:
			box(tower+axis*Vector3(0,y,9.52),Vector3(5.34,.31,.51),IRON,axis)
		for x in [-1.93,1.93]:
			box(tower+axis*Vector3(x,-.9,9.62),Vector3(.29,20,.41),OAK,axis)
		for j in 6:
			box(tower+axis*Vector3(0,1.88+.37*j,9.56),Vector3(3.42,.17,.18),BLACK,axis)
	for side in [-1,1]:
		for i in 28:
			var at:=point(90+side*rng.randf_range(3.7,9.4),rng.randf_range(-13.,1.))
			var s:=rng.randf_range(.09,.42)
			box(at,Vector3(s*1.45,s,s*1.9),[IRON,OAK,"796751"][i%3],Basis(Vector3.UP,2.*s)*Basis(Vector3.RIGHT,s*1.6))
	for side in [-1,1]:
		var p := point(90+side*5,-8)
		post(p,.41,4.12,IRON)
		for j in 7:
			post(p+Vector3.UP*(.28+j*.43),.43,.17,GOLD)
		for j in 3:
			var at := p+Vector3.UP*(3.14+j*.36)
			kit.place("lamp",at+Vector3.BACK*.226,Vector3(.33,.19,.16),"d6fc63")
		plank(p+Vector3(0,2.42,.24),2.9,"RADS  /  500+" if side<0 else "NO  RETURN",RED)
		kit.boxes.append([p+Vector3.UP*2,Vector3(.42,4,.42)])
		for i in 5:
			var b := point(90+side*(6.3+i*.94),-8.2+rng.randf())
			barrel(b,GOLD if i%2 else RED)
			post(b+Vector3.UP*.37,.626,.19,BLACK)
			kit.place("lamp",b+Vector3(0,.462,.315),Vector3(.12,.09,.026),"aeff54")
	garland(point(85,-8)+Vector3.UP*4.1,point(95,-8)+Vector3.UP*4.1,.53,["ff5635","fff486"])


func avenue() -> void:
	# Follow the diagonal from the Mission gate to the eastern bank.
	var along := Vector3(-146,0,-135).normalized()
	var right := along.cross(Vector3.UP)
	var axis := Basis.looking_at(along)
	for i in range(4,17):
		var center := Vector3(54,0,-19)+along*i*10.
		var side := 1 if i%2 else -1
		var p := center+right*side*6.
		var site_point := point(p.x,p.z)
		if i%3==1:
			var skew := axis.rotated(Vector3.UP,.14*side)
			box(site_point+Vector3.UP*.51,Vector3(1.9,.71,4.6),RUST_CAR,skew)
			box(site_point+Vector3.UP*1.04,Vector3(1.55,.56,2.06),BLACK,skew)
			for x in [-.89,.89]:
				for z in [-1.38,1.38]:
					kit.place("drum",site_point+skew*Vector3(x,.34,z),Vector3(.68,.25,.68),BLACK,skew*Basis(Vector3.BACK,PI*.5))
		else:
			var width := rng.randf_range(4.,7.)
			var tint: String = [RED,TEAL,WHITE,OAK][i%4]
			box(site_point+Vector3.UP*3,Vector3(width,6.4,.42),tint,axis)
			for j in 3:
				box(site_point+axis*Vector3((j-1)*1.4,4.5,.27),Vector3(.88,1.6,.15),BLACK,axis)
			box(site_point+axis*Vector3(0,2.8,.54),Vector3(width,.14,1.2),IRON,axis)

const RUST_CAR := "874327"
