extends "res://world/towns/fittings.gd"

# Sister Luz holds the west bank and the south bridge, even before the
# player clears the east bank. Both ways around the sluice stay open.
const OX := "82282a"
const COAL := "302921"
const TARNISH := "616454"
const INK := "301f1b"
const SIGN := "dbbc82"
const ROPE := "785139"


func build(kit,index: int) -> void:
	start(kit,Vector3.ONE)
	match index:
		0: gate(-1)
		1:
			bracket(Vector3(8.18,10.78,2.7),-1.22,3.09,1)
			boom(-1,-4.78,true)
		2:
			boom(1,3.4,false)
			heap(-1,3.85)
		3:
			bracket(Vector3(-8.12,13.18,-1.86),1.08,3.66,-1)
			boom(-1,-4.75,false)
		4: post()
		5:
			gate(1)
			store()


func gate(end: int) -> void:
	var front := end>0
	var high := 11.47 if front else 10.62
	var dx := 6.36 if front else 6.68
	var z := 6.42 if front else -6.38
	var angle := 0. if front else PI
	# A dismantled gantry hangs from the restaurant walls. One half
	# still carries a shortwave aerial and the old gear block.
	for i: int in [-1,1]:
		var p := Vector3(i*dx,high,z)
		var yaw := -.14*i if front else PI
		var across := Basis(Vector3.UP,yaw).x
		var hinge := Vector3(4.18*i,8.22,z)
		var pin := Vector3(i*10.41,high-2.64,z-end*1.02)
		beam(p-across*1.93,p+across*1.93,.155,COAL,"patinated")
		beam(hinge,hinge+Vector3.UP*(high-8.),.175,ROPE,"steel")
		beam(hinge+Vector3.UP*(high-8.22),p,.125)
		beam(pin,p+across*1.62*i*end,.219,ROPE,"timber")
		beam(pin,p+Vector3.UP*.11,.144,IRON)
		var endcap := p+across*1.74*i*end
		beam(endcap,Vector3(i*10.43,high-1.,z-end*.38),.101,TARNISH)
		for j in range(-3,4):
			beam(p+across*.438*j+Vector3.DOWN*.105,p+across*.438*j+Vector3.UP*.15,.075,BONE)
		if i==end:
			aerial(Vector3(4.18*i,high,z),4.23)
		wire(Vector3(10.4*i,high-.61,z-end*3.7),hinge,1.47,.044)
		wire(pin-Vector3.UP*.44,hinge,1.88,.038)
		for j in 4:
			var pos := Vector3(i*(3.51+j*.229),5.86,z)
			beam(pos,pos+Vector3(i*rng.randf_range(.2,1.14),rng.randf_range(2.33,3.23),-.4*end),.085,COAL)
		var x := (3.36 if front else 3.18)*i
		sacks(Vector3(x,.04,z+end*1.63),4,3)
	if front:
		beam(Vector3(-4.18,10.06,z),Vector3(4.18,9.08,z),.133,STEEL)
		cross(Vector3(.12,10.04,z),1.21)
		wire(Vector3(-4.18,10.71,z),Vector3(4.18,10.87,z),1.51,.046)
	else:
		beam(Vector3(-4.18,9.31,z),Vector3(4.18,9.31,z),.27,ROPE,"timber")
		board(Vector3(0,9.98,z-.14),7.21,1.13,"ASHEN ROSE",angle)
		wire(Vector3(-4.18,9.37,z),Vector3(4.18,9.51,z),.61,.056)
		cross(Vector3(-3.61,11.48,z),.98)


func cross(p: Vector3,scale_by: float) -> void:
	beam(p-Vector3.UP*1.45*scale_by,p+Vector3.UP*1.19*scale_by,.28*scale_by,COAL,"timber")
	beam(p+Vector3(-.83,.47,0)*scale_by,p+Vector3(.83,.47,0)*scale_by,.29*scale_by,COAL,"timber")
	for i in [-1.,1.]:
		var q: Vector3 = p+Vector3.BACK*i*.157*scale_by
		beam(q-Vector3.UP*1.39*scale_by,q+Vector3.UP*1.14*scale_by,.094,SIGN)
		beam(q+Vector3(-.74,.47,0)*scale_by,q+Vector3(.74,.47,0)*scale_by,.088,SIGN)
		k.place("patinated",q+Vector3.UP*.47*scale_by,Vector3(.39,.135,.39)*scale_by,OX,Basis(Vector3.RIGHT,PI*.5))


func aerial(p: Vector3,h: float) -> void:
	beam(p,p+Vector3(.24,h,.18),.075)
	for i in 6:
		var b := p+Vector3(.24,h,.18)*(1.-.38*i/h)
		beam(b+Vector3(-1.163,0,-.22),b+Vector3(.72,0,.16),.052,TARNISH)
	wire(p+Vector3(.21,h-.23,.172),p+Vector3(-p.x,-2.2,0),.92)


func board(p: Vector3,w: float,h: float,word: String,yaw: float) -> void:
	var face := Basis(Vector3.UP,yaw)
	k.place("steel",p,Vector3(w,h,.142),OX,face)
	for j in [-1.,1.]:
		k.place("steel",p+face*Vector3(0,j*(h*.5-.045),.09),Vector3(w+.14,.091,.08),ROPE,face)
		k.place("timber",p+face*Vector3((w*.5-.182)*j,0,.09),Vector3(.181,h+.18,.12),COAL,face)
		for v in [-1.,1.]:
			k.place("round",p+face*Vector3((w*.5-.175)*j,.35*v*h,.17),Vector3.ONE*.074,STEEL)
	label(p+face.z*.104,h*.714,word,"ffe2ad",yaw)


func bracket(p: Vector3,yaw: float,w: float,side: int) -> void:
	var dx := Basis(Vector3.UP,yaw).x
	beam(p-dx*(w*.5+.29),p+dx*(w*.5+.29),.139,COAL)
	for i in [-1.,1.]:
		var q: Vector3 = p+i*dx*w*.5
		var wall := Vector3(10.51*side,p.y,q.z)
		beam(q,wall,.155,ROPE,"timber")
		beam(q,wall-Vector3.UP*2.04,.13,COAL)
		wire(q,wall+Vector3.UP*1.42,.21,.05)


func post() -> void:
	# Unlike the road barriers, the checkpoint sits on top of a
	# crossing four metres above the pool. Keep the two-metre gap.
	for side: int in [-1,1]:
		stair(side)
		var x := 5.43*side
		var mark := Vector3(x,10.61,1.82)
		var across := Basis(Vector3.UP,.09 if side<0 else -.126).x
		beam(mark-across*1.5,mark+across*1.5,.156,IRON)
		for z in [-1.38,1.41]:
			for i in [-1.,1.]:
				var p := Vector3(x+i*1.147,4.81,z)
				beam(p,p+Vector3.UP*6.05,.164,ROPE,"timber")
				if z>0:
					beam(p,p+Vector3(-i*2.294,2.57,0),.105,TARNISH)
				beam(p+Vector3.UP*5.72,mark+across*i*1.15,.133,COAL)
			box(x,7.43,z,2.65,.221,.21,COAL,"timber")
			box(x,9.96,z,2.56,.181,.19,COAL,"timber")
		for j in 13:
			box(x,7.62,-1.44+.24*j,2.72,.18,.232,"654634","timber")
		for j in 9:
			box(x+side*1.31,8.2,-1.3+.32*j,.115,1.21,.306,COAL if j%3 else ROPE,"steel")
			box(x-1.47+j*.37,10.21,.11,.375,.103,3.93,IRON if j%4 else RUST,"steel",Basis(Vector3.RIGHT,.123))
		sacks(Vector3(side*2.92,5.01,1.26),4,4)
		sacks(Vector3(side*2.69,5.01,-1.18),3,3)
		beam(Vector3(side*4.28,5.,1.08),Vector3(side*4.28,9.53,1.08),.19,COAL)
		beam(Vector3(side*4.54,5.,1.08),Vector3(side*2.4,8.36,1.08),.15,ROPE,"timber")
		beam(mark,Vector3(10.44*side,6.78,-1.6),.094)
		wire(mark,Vector3(10.44*side,7.15,-2.),.88)
		k.place("beacon",Vector3(side*3.74,7.05,1.23),Vector3(.26,.43,.26),LAMP)
		box(side*3.74,7.49,1.23,.091,.677,.102,COAL,"steel")
		box(side*3.74,7.29,1.23,.41,.051,.39,IRON,"steel")
		var p := Vector3(side*3.43,5.58,.81)
		k.boxes.append([p,Vector3(2.,1.06,.59)])
	gantry(Vector3(-4.27,8.17,1.08),Vector3(4.27,8.17,1.08),1.29,14,.133,RUST)
	board(Vector3(0,8.805,1.28),7.93,1.62,"ASHEN ROSE",0.)
	board(Vector3(0,8.811,.83),7.93,1.54,"SOUTH WATCH",PI)
	aerial(Vector3(-6.55,10.18,-1.15),5.2)
	wire(Vector3(-6.55,12.88,-1.15),Vector3(4.22,10.58,1.6),2.67,.06)
	wire(Vector3(-5.4,10.84,1.48),Vector3(5.4,10.84,1.48),1.43,.042,true)
	cross(Vector3(1.08,10.56,1.01),1.12)
	# Ladder inside the east hut, behind the returning patrol.
	for z in [-.16,.54]:
		beam(Vector3(6.45,5.,z),Vector3(6.45,8.41,z),.068,ROPE)
	for j in 10:
		box(6.45,5.27+.351*j,.19,.084,.082,.82,STEEL,"timber")
	for z in [-1.36,1.34]:
		var span := 8.5 if z<0 else 14.78
		k.boxes.append([Vector3(0,5.57,z),Vector3(span,1.08,.161)])
	# Debris left by the crew next to the booth.
	for j in 4:
		var x := -3.79+.385*j
		box(x,5.11,.93,.36,.21,.31,IRON,"steel")
		box(x,5.24,.93,.37,.066,.32,ROPE,"timber")


func stair(side: int) -> void:
	# Recover the old service stair on each bank. One flush ramp under
	# the individual treads keeps the feet clear of each riser.
	var foot := Vector3(5.692*side,.386,-11.39)
	var top := Vector3(5.692*side,5.018,-1.44)
	var delta := top-foot
	var b := Basis(Vector3.RIGHT,-atan2(delta.y,delta.z))
	var mid := (foot+top)*.5
	k.boxes.append([mid-b.y*.098,Vector3(1.792,.202,delta.length()+.055),b])
	for j in 24:
		var p := foot.lerp(top,(j+.5)/24.)
		k.place("timber",p-Vector3.UP*.047,Vector3(1.85,.148,.44),ROPE if j%4 else COAL)
		box(p.x,p.y-.163,p.z-.181,1.71,.184,.068,IRON,"steel")
		if j%5==0:
			box(p.x,p.y+.031,p.z-.157,1.815,.025,.094,"bb7433","steel")
	for i in [-1.,1.]:
		var outer: Vector3 = Vector3.RIGHT*.859*i
		beam(foot+outer-Vector3.UP*.28,top+outer-Vector3.UP*.28,.194,COAL,"timber")
		beam(foot+outer+Vector3.UP*1.05,top+outer+Vector3.UP*1.05,.094,IRON)
		k.boxes.append([mid+outer+Vector3.UP*.51,Vector3(.077,.987,delta.length()),b])
		for j in 7:
			var at := foot.lerp(top,j/6.)+outer
			beam(Vector3(at.x,.33,at.z),at+Vector3.UP*1.06,.114,COAL,"timber")
			if j==6: continue
			var next := foot.lerp(top,(j+1)/6.)+outer
			beam(at+Vector3.UP*.47,next+Vector3.UP*.47,.061,ROPE)
			if j>0:
				beam(Vector3(at.x,.43,at.z),next-Vector3.UP*.16,.106,COAL,"timber")


func sacks(p: Vector3,n: int,count: int) -> void:
	for j in count:
		var shift := j%2
		for i in n-shift:
			var at := p+Vector3((i+.5*(1.+shift-n))*.73,.114+.185*j,rng.randf_range(-.044,.044))
			var b := Basis(Vector3.UP,rng.randf_range(-.103,.103))
			var tone: String = ["826f49","887551","a48b62","756340","61583c"][(i+j*2)%5]
			k.place("round",at,Vector3(.931,.302,.684),tone,b)
			k.place("round",at+b.x*.381,Vector3(.19,.125,.375),tone,b)


func store() -> void:
	# Supply casement faces south. Refugees pass between the wall
	# counter and the quay rail on the west side of the intake.
	var at := Vector3(-9.41,.38,2.56)
	box(at.x,1.046,at.z,1.48,1.34,3.32,COAL,"timber")
	k.boxes.append([at+Vector3.UP*.643,Vector3(1.48,1.286,3.32)])
	for i in 11:
		box(-8.64,1.01,1.04+i*.31,.11,1.23,.284,ROPE if i%4 else RUST,"timber")
	board(Vector3(-8.54,1.18,2.58),2.84,.501,"WATER  5",PI*.5)
	box(-9.37,1.78,2.58,1.75,.159,3.63,IRON,"timber")
	heap(-1,4.81)
	for i in 3:
		var x := -9.48+i*.32
		k.place("patinated",Vector3(x,2.076,3.52),Vector3(.309,.472,.309),TARNISH)
		k.place("drum",Vector3(x,2.364,3.52),Vector3(.097,.145,.097),ROPE)
		box(x,2.09,3.68,.18,.18,.031,SIGN)


func heap(side: int,z: float) -> void:
	for i in 5:
		var x := side*(9.71-.87*(i%2))
		var level := i/2
		var at := Vector3(x,.782+.819*level,z-.216*level)
		var b := Basis(Vector3.UP,rng.randf_range(-.12,.12))
		k.place("timber",at,Vector3(.83,.778,.921),ROPE,b)
		for edge in [-1.,1.]:
			k.place("steel",at+b.x*.28*edge,Vector3(.04,.786,.928),COAL,b)
			k.place("timber",at+b.y*edge*.34,Vector3(.84,.088,.946),COAL,b)


func boom(side: int,z: float,ragged: bool) -> void:
	var p := Vector3(side*4.82,1.06,z)
	var q := Vector3(-side*4.88,.67,z-.83)
	wire(p,q,.28,.087)
	for i in 9:
		var f := (i+.5)/9.
		if ragged and i in [1,2,3]: continue
		var at := p.lerp(q,f)-Vector3.UP*.28
		var b := Basis(Vector3.BACK,PI*.5+.16*sin(i*4.))
		k.place("patinated",at,Vector3(.409,.785,.409),OX if i%2 else ROPE,b)
		for ends in [-1.,1.]:
			k.place("patinated",at+b.y*.241*ends,Vector3(.435,.085,.435),SIGN,b)
