extends "res://world/towns/fittings.gd"

# The empty skiff and two salvaged restaurant doors come from the
# boatman's letter. Everything here stays on the canal side of the rail.
const HULL := "865635"
const STRIPE := "32696a"
const GUM := "4d3724"

class Mount:
	var target
	var pivot: Transform3D

	func place(style: String,p: Vector3,dims: Vector3,tone: String,basis := Basis.IDENTITY) -> void:
		target.place(style,pivot*p,dims,tone,pivot.basis*basis)


func build(kit,index: int) -> void:
	start(kit,Vector3.ONE)
	match index:
		0:
			cart(-3.65,-2.82,.31,1.13)
			cart(2.98,-5.41,-.54,.47)
		1:
			fender(1,-3.88)
			fender(1,3.79)
			skiff(3.02,0.,.06,false)
		2:
			cart(-3.68,-3.93,-.35,.24)
			cart(-3.88,-5.09,1.74,1.47)
			nest(-1)
		3:
			fender(1,3.25)
			fender(1,6.33)
			doors()
		4:
			skiff(2.82,.45,-.11,true)
			fender(1,-3.12)
			fender(1,3.63)
		5:
			nest(-1)
			cart(3.78,5.23,1.92,.31)
			cart(3.39,4.41,.27,1.03)
			cart(-3.55,4.54,1.06,.67)
	for j in 16:
		var p := Vector3((-1 if j%2 else 1)*rng.randf_range(3.82,4.87),.214,rng.randf_range(-6.8,6.8))
		kit.place("stone",p,Vector3(.13,.02,rng.randf_range(.1,.37)),BONE if j%4 else RUST,Basis(Vector3.UP,rng.randf_range(0,TAU)))


func mounted(point: Vector3,yaw: float,list: float) -> Mount:
	var holder := Mount.new()
	holder.target = k
	holder.pivot = Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,list),point)
	return holder


func cart(x: float,z: float,yaw: float,list: float) -> void:
	var trolley := preload("res://world/towns/round_rock.gd").new()
	trolley.k = mounted(Vector3(x,.05,z),yaw,list)
	trolley.trolley()


func nest(side: int) -> void:
	for i in 13:
		var p := Vector3(side*rng.randf_range(3.34,4.88),.24+i*.022,4.21+rng.randf_range(-1.43,1.65))
		k.place("timber" if i%3 else "steel",p,Vector3(.21,.10,rng.randf_range(1.21,2.56)),[GUM,STEEL,RUST,HULL][i%4],
			Basis(Vector3.UP,rng.randf_range(-1.,1.))*Basis(Vector3.RIGHT,rng.randf_range(-.38,.38)))
	for i in 6:
		var p := Vector3(side*rng.randf_range(3.74,4.6),.48,3.59+rng.randf_range(-.96,1.97))
		k.place("patinated",p,Vector3(.34,.62,.34),IRON,Basis(Vector3.BACK,1.74*i))


func fender(side: int,z: float) -> void:
	var c := Vector3(4.86*side,.36,z)
	for i in 12:
		var b := Basis(Vector3.RIGHT,i*TAU/12.)
		k.place("stone",c+b*Vector3.UP*.32,Vector3(.26,.18,.216),"282622",b)
	beam(c+Vector3.UP*.31,c+Vector3(side*.27,.4,0.),.052,HULL,"timber")


func doors() -> void:
	# The fourth bridge passes above the lashed doors. Keep the dispatch crate free.
	for side: int in [-1,1]:
		var x := 3.58+side*.46
		var z := 4.48+side*.16
		box(x,.31,z,.9,.14,2.17,STRIPE,"timber")
		for v in [-.47,.47]:
			box(x,.39,z+v,.66,.057,.76,HULL,"timber")
		k.place("round",Vector3(x-.33,.47,z+.16),Vector3.ONE*.116,GOLD)
	for end in [-.8,.8]:
		box(3.56,.421,4.48+end,2.09,.095,.12,GUM,"timber")
	for i in 3:
		k.place("round",Vector3(3.47,.52+i*.18,4.47),Vector3(1.15,.44,.99),SAND,Basis(Vector3.UP,i*.67))
	wire(Vector3(4.43,.41,5.31),Vector3(5.12,1.31,5.83),.11)


func skiff(x: float,z: float,yaw: float,mail: bool) -> void:
	var saved = k
	var frame := mounted(Vector3(x,.21,z),yaw,.025 if mail else -.116)
	k = frame
	var tone := STRIPE if mail else RUST
	# Curved sheer and tapered bow assembled from individual planks.
	for i in 10:
		var t := (i-4.5)/4.5
		var width := 1.98-.75*pow(maxf(-t,0.),2)-.25*t*t
		var y := .049+.14*t*t
		var pos := t*3.34
		box(0,y,pos,width,.135,.75,HULL,"timber")
		for side: int in [-1,1]:
			var turn := Basis(Vector3.UP,-side*t*(.246 if t<0. else .056))
			for j in 4:
				var color: String = [GUM,tone,BONE,tone][j]
				box(side*(width*.49+.035*j),y+.078+j*.161,pos,.132,.165,.81,color,"timber",turn)
			box(side*(width*.49+.139),y+.683,pos,.213,.088,.84,GUM,"timber",turn)
		if i in [1,3,5,8]:
			box(0,y+.41,pos,width,.126,.4,SAND,"timber")
	for end in [-1.,1.]:
		box(0,.54,3.67*end,1.14 if end<0 else 1.96,.66,.156,tone,"timber")
	box(0,.71,3.89,.54,.73,.49,IRON,"patinated")
	box(0,1.17,3.93,.69,.31,.58,STEEL,"steel")
	box(0,1.19,4.24,.71,.127,.076,RUST)
	if mail:
		for side in [-1.,1.]:
			for offset in [-1.82,1.95]:
				beam(Vector3(side, .71,offset),Vector3(.87*side,2.3,offset),.064)
			beam(Vector3(.87*side,2.27,-1.86),Vector3(.87*side,2.27,1.97),.075)
		for i in 11:
			if i==9: continue
			box(0,2.33,-1.87+.38*i,2.07,.08,.38,BONE if i%3 else STRIPE)
		box(0,1.01,2.11,1.28,.34,.15,STRIPE,"timber")
		for i in 4:
			box(.21,.52+i*.119,-1.05,.67,.124,.51,SAND if i%2 else RUST,"timber",Basis(Vector3.UP,.29*i))
	k = saved
	if mail:
		label(frame.pivot*Vector3(0,1.03,2.21),.238,"NIGHT MAIL",BONE,yaw)
	for j: int in [-1,1]:
		wire(frame.pivot*Vector3(.83,.71,j*2.92),Vector3(5.12,1.28,j*4.38),.28,.044)
