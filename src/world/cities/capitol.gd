extends RefCounted

# The surviving pink granite and copper are muted against the Rangers' recent
# salvaged iron. All trim belongs to its replaceable landmark, including signs.
const STONE := "c68b77"
const LIGHT := "e3b697"
const DARK := "26272a"
const GREEN := "59827b"
const RED := "96381d"
const GOLD := "ffc971"
var art
var number: int


func build(kit, kind: String, _size: Vector3) -> void:
	art = kit
	number = kit.slot.get_slice("_",2).to_int()
	match kind:
		"capitol_dome":
			rotunda()
			portico()
		"capitol_wing":
			wing(-1 if number==1 else 1)
		"capitol_column":
			column()
		"ut_tower":
			tower()


func trim(p: Vector3, size: Vector3, tint := STONE, axis := Basis.IDENTITY) -> void:
	art.place("stone",p,size,tint,axis)


func drum(y: float, diameter: float, h: float, tint: String) -> void:
	art.place("drum",Vector3.UP*y,Vector3(diameter,h,diameter),tint)


func star(at: Vector3, radius: float) -> void:
	# Five-point reclaimed metal relief with a ridge along each point.
	for i in 10:
		var a := Vector3.UP.rotated(Vector3.BACK,i*PI/5.)*radius*(1. if i%2==0 else .43)
		var b := Vector3.UP.rotated(Vector3.BACK,(i+1)*PI/5.)*radius*(.43 if i%2==0 else 1.)
		var center := Vector3.BACK*.3*radius
		for p in [center,b,a]:
			art.star_points.append(p+at)
	art.place("star",Vector3.ZERO,Vector3.ONE,GOLD)


func rotunda() -> void:
	trim(Vector3(0,5,0),Vector3(16,16,16))
	for y in [1,5,10,12.9]:
		trim(Vector3.UP*y,Vector3(16.6,.34,16.6),LIGHT)
	drum(15.2,11.7,5,DARK)
	drum(19.2,10.08,5.3,DARK)
	art.lift = 4.15
	drum(19,10.3,3.4,"593e33")
	for y in [13,13.6,17.2,17.7,18,20.4,20.8]:
		art.lift = 0. if y<17.5 else 4.15
		drum(y,14.4 if y<18 else 11.9,.34,LIGHT if y!=17.7 else GREEN)
	# Iron dome with a handful of sheared ribs above the damaged wing.
	art.place("roof",Vector3.UP*20.8,Vector3.ONE,"dcbfa4")
	for i in 20:
		var face := Basis(Vector3.UP,i*TAU/20)
		var fractured := i in [2,3,4]
		art.lift = 0.
		if i!=3:
			art.place("drum",face*Vector3(0,19.6,5.69),Vector3(.48,4.56,.48),LIGHT)
			trim(face*Vector3(0,21.46,5.69),Vector3(.77,.5,.77),STONE,face)
			art.place("drum",face*Vector3(0,15.43,6.48),Vector3(.52,3.62,.52),LIGHT)
			trim(face*Vector3(0,16.97,6.48),Vector3(.84,.48,.84),STONE,face)
		art.lift = 4.15
		var upright := face*Vector3(0,19.22,5.31)
		trim(upright,Vector3(.56,2.4,.54),LIGHT,face)
		for j in 6:
			if fractured and j in [0,1]:
				continue
			var rib := face*Basis(Vector3.LEFT,(j+.5)*PI/14)
			trim(Vector3.UP*20.8+rib*Vector3.BACK*5.65,Vector3(.13,1.34,.19),GREEN,rib)
	drum(26.4,3,.45,LIGHT)
	drum(27.28,1.88,1.5,DARK)
	for i in 8:
		var face := Basis(Vector3.UP,i*TAU/8)
		trim(face*Vector3(0,27.18,1.05),Vector3(.25,1.5,.26),LIGHT,face)
	drum(28.05,2.85,.33,LIGHT)
	drum(28.37,1.73,.4,GREEN)
	drum(29.25,.27,1.52,DARK)
	art.place("lamp",Vector3.UP*30,Vector3(.28,.32,.28),"ed6239")


func portico() -> void:
	art.lift = 0.
	for side in [-1,1]:
		trim(Vector3(.24*side,1.64,8.58),Vector3(.07,.58,.08),GOLD)
		for y in [1.37,1.92]:
			trim(Vector3(.24*side,y,8.48),Vector3(.11,.11,.23),GOLD)
		for x in [.14,2.84]:
			trim(Vector3(side*x,1.92,8.44),Vector3(.12,3.8,.12),DARK)
		for y in [.24,1.72,3.52]:
			trim(Vector3(side*1.49,y,8.46),Vector3(2.66,.13,.13),DARK)
	# Shadowed tall arched entrance, double doors and fanlight.
	trim(Vector3(0,3.35,8.09),Vector3(7.6,6.7,.29),DARK)
	for i in 17:
		var face := Basis(Vector3.BACK,(i-8)*PI/17.)
		var pivot := Vector3(0,6.63,8.1)
		trim(pivot+face*Vector3.UP*1.9,Vector3(.73,3.85,.2),"343338",face)
		trim(pivot+face*Vector3.UP*3.99,Vector3(.76,.62,.77),LIGHT,face)
		if i%2==0:
			trim(pivot+face*Vector3.UP*1.88+Vector3.BACK*.16,Vector3(.08,3.65,.08),GREEN,face)
	for x in [-4,4]:
		trim(Vector3(x,3,8.22),Vector3(.82,7,.8),LIGHT)
	for x in [-1.5,1.5]:
		trim(Vector3(x,1.8,8.26),Vector3(2.86,4.5,.18),"6a4429")
		for y in [1,2.7]:
			trim(Vector3(x,y,8.38),Vector3(2.2,1.25,.16),"41312b")
	for x in range(-3,4):
		trim(Vector3(x,5.52,8.28),Vector3(.12,2.3,.2),GREEN)
	for y in [4.27,6.61]:
		trim(Vector3(0,y,8.32),Vector3(7.8,.25,.3),STONE)
	trim(Vector3(0,11.6,11.52),Vector3(38,1.3,8.54),"ae765f")
	for y in [11.,12.3]:
		trim(Vector3(0,y,11.54),Vector3(39,.27,9),LIGHT)
	for i in range(-18,19):
		trim(Vector3(i,12.03,15.91),Vector3(.32,.31,.36),LIGHT)
	for i in 14:
		trim(Vector3(0,12.52+.215*i,14.8),Vector3(17.4-i*1.24,.22,2),"915d45")
	for side in [-1,1]:
		trim(Vector3(4.4*side,14.04,15.6),Vector3(9.86,.37,1.58),LIGHT,Basis(Vector3.BACK,-side*.331))
	art.place("drum",Vector3(0,13.65,15.9),Vector3(2.32,.3,2.32),DARK,Basis(Vector3.RIGHT,PI*.5))
	star(Vector3(0,13.65,16.07),1.08)
	art.labels.append([Vector3(0,11.55,15.86),.008,89,Color(GOLD),"T E X A S     R A N G E R S"])


func column() -> void:
	drum(5,1.45,12,LIGHT)
	trim(Vector3.UP*-.7,Vector3(1.95,4,2),"9b6a51")
	for y in [1.24,1.62,10.06,10.48]:
		drum(y,1.94,.32,STONE)
	trim(Vector3.UP*10.8,Vector3(2.16,.39,2.19),LIGHT)
	if number not in [6,10]:
		return
	# A split, hand-sewn pennant nailed to either side of the patrol entrance.
	for i in 6:
		var drop := 4.7-(i%3)*.32
		trim(Vector3((i-2.5)*.34,10.41-drop*.5,.9+sin(2.*i)*.07),Vector3(.35,drop,.16),RED)
	trim(Vector3(0,10.16,1.1),Vector3(2.65,.17,.2),DARK)
	star(Vector3(0,8.97,1.1),.83)


func wing(side: int) -> void:
	# Split limestone lintels, window bays and charred patches from an
	# east-side roof collapse. Keep the collision envelope solid.
	trim(Vector3(-side*.5,5.4,0),Vector3(21,17,18))
	for y in [1.,4.,9.35,13.52,14.]:
		trim(Vector3(-side*.5,y,0),Vector3(21.55,.26,18.67),LIGHT)
	for k in 4:
		var face := Basis(Vector3.UP,k*PI*.5)
		var z := 9.04 if k%2==0 else 10.04
		if (k==1 and side<0) or (k==3 and side>0):
			continue
		for i in range(-3,4):
			var x := 2.59*i
			var charred := side==1 and i>=0 and k==0
			for row in 3:
				var y := [2.52,6.63,11.38][row] as float
				var h := 1.72 if row==0 else (4.0 if row==1 else 2.62)
				var pos := face*Vector3(x,y,z)
				trim(pos,Vector3(1.58,h,.2),DARK if charred or i%3 else "42464a",face)
				if charred and row!=0:
					trim(pos+face*Vector3(0,.2,.2),Vector3(.25,h+.18,.2),"4b3329",face*Basis(Vector3.BACK,.45))
				else:
					trim(pos+face*Vector3.BACK*.13,Vector3(.12,h,.15),"865941",face)
					trim(pos+face*Vector3(0,.34,.13),Vector3(1.6,.12,.14),"946449",face)
				trim(pos+face*Vector3(0,h*.51,.12),Vector3(1.93,.21,.54),STONE if charred else LIGHT,face)
			trim(face*Vector3(x-1.25,6.74,z),Vector3(.39,5,.74),LIGHT,face)
	for i in range(-4,5):
		if side==1 and i>0:
			trim(Vector3(i*2,14.64,0),Vector3(.28,.24,18),DARK,Basis(Vector3.RIGHT,.05*i))
			continue
		trim(Vector3(i*2,14.53,0),Vector3(2,1,17.5),GREEN)
		trim(Vector3(i*2,15,0),Vector3(.12,.25,17.53),DARK)


func tower() -> void:
	trim(Vector3(0,25,0),Vector3(11,56,12),"d8c6a1")
	for y in [3,10,46,47,48,53]:
		trim(Vector3.UP*y,Vector3(11.5,.38,12.5),LIGHT)
	for k in 4:
		var face := Basis(Vector3.UP,k*PI/2)
		var z := 6.05 if k%2==0 else 5.55
		for i in range(-2,3):
			trim(face*Vector3(i*1.55,26,z),Vector3(1,39,.2),"76604a",face)
			for j in 11:
				var p := face*Vector3(i*1.55,8.5+3.46*j,z+.1)
				trim(p,Vector3(.8,2.25,.15),DARK,face)
		var dial := face*Vector3(0,50.6,z+.26)
		art.place("drum",dial,Vector3(4.5,.5,4.5),DARK,face*Basis(Vector3.RIGHT,PI*.5))
		for i in 12:
			var ray := face*Basis(Vector3.BACK,i*TAU/12)
			art.place("lamp",dial+ray*Vector3(0,1.81,.28),Vector3(.14,.44,.1),GOLD,ray)
		for angle in [-.3,1.9]:
			var hand := face*Basis(Vector3.BACK,angle)
			art.place("lamp",dial+hand*Vector3(0,.73,.32),Vector3(.16,1.78,.14),GOLD,hand)
		for i in range(-2,3):
			trim(face*Vector3(i*1.88,56.66,4.48),Vector3(.71,6.63,.81),LIGHT,face)
	trim(Vector3.UP*56.5,Vector3(7.9,7,7.9),DARK)
	for i in 4:
		trim(Vector3.UP*(60+i*.55),Vector3(10-i*2,.6,10-i*2),GREEN)
