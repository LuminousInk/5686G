extends "res://world/towns/fittings.gd"

# The original elevator lobby has become an Ashen Rose river watch.
# Keep the ground level square even though the concrete core leans.
const VERDE := "32625b"
const ROSE := "942826"
const TAN := "bb9b6b"


func build(kit) -> void:
	start(kit,Vector3.ONE)
	for i in 18:
		var a := Basis(Vector3.UP,i*TAU/18.)
		var p := a*Vector3.BACK*5.53
		k.place("brick",p+Vector3.UP*.69,Vector3(1.996,2.03,.53),TAN,a)
		k.place("stone",p+Vector3.UP*2.57,Vector3(1.96,2.19,.4),GLASS if i%5==1 else BLACK,a)
		k.place("steel",p+Vector3.UP*3.76,Vector3(2.1,.52,1.),VERDE,a)
		k.place("steel",p+Vector3.UP*4.01,Vector3(2.33,.18,2.22),BONE,a)
		for x: float in [-.88,0.,.88]:
			beam(p+a*Vector3(x,1.48,.191),p+a*Vector3(x,3.63,.191),.088)
		if i in [1,6,9,14]:
			for j in 4:
				k.place("timber",p+a*Vector3(0,1.85+j*.35,.33),Vector3(1.93,.19,.099),SAND,a*Basis(Vector3.BACK,-.16+j*.084))
	k.boxes.append([Vector3.UP*1.97,Vector3(10.3,3.94,10.3)])
	for end: int in [-1,1]:
		box(0,2.,5.93*end,3.84,3.89,.42,BLACK)
		for edge: int in [-1,1]:
			box(1.63*edge,1.95,6.13*end,.24,4.12,.36,TAN)
			box(.19*edge,1.71,6.18*end,.11,1.38,.22,STEEL,"steel")
		for j in 3:
			box(0,.18*j-.04,(7.24-j*.39)*end,4.18,.24,2.12-j*.34,TAN)
		box(0,3.73,7.45*end,7.11,.38,3.71,VERDE,"steel")
		box(0,4.12,9.16*end,7.21,.99,.27,ROSE,"steel")
		label(Vector3(0,4.11,9.31*end),.582,"RIVER WATCH" if end>0 else "ASHEN ROSE",BONE,0. if end>0 else PI)
		for x in [-3.,3.]:
			beam(Vector3(x,0,8.7*end),Vector3(x,3.88,8.7*end),.201)
			k.place("lamp",Vector3(x,3.49,8.9*end),Vector3(.43,.22,.28),LAMP)
		for j in range(-3,4):
			if abs(j)<2: continue
			for v in 4-j%2:
				box(j*1.24,.28+v*.32,10.*end,1.41,.34,.74,SAND,"round",Basis(Vector3.UP,j*.096))
	# Steel work cradle and stripped elevator cables along the west face.
	for h in [6.2,12.7,21.]:
		box(-5.4,h,0,2.61,.21,5.07,IRON,"steel")
		guard(Vector3(-6.59,h,-2.41),Vector3(-6.59,h,2.41),6)
		for side in [-1.,1.]:
			beam(Vector3(-4.11,h-1.76,side*2.38),Vector3(-6.52,h,side*2.38),.164)
			guard(Vector3(-6.59,h,side*2.41),Vector3(-4.41,h,side*2.41),3)
	for dz in [-1.92,1.92]:
		beam(Vector3(-6.2,6.32,dz),Vector3(-6.4,53.34,dz),.089)
	for end in [-1.,1.]:
		box(-.31,11.84,4.92*end,2.62,8.4,.13,ROSE)
		box(-.31,13.17,5.01*end,.42,3.49,.064,BONE)
		box(-.31,13.17,5.01*end,2.11,.42,.064,BONE)
		for j in 5:
			box(-1.35+j*.51,7.46-rng.randf()*.32,4.91*end,.49,.97,.079,ROSE)
