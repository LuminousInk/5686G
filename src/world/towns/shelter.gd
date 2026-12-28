extends "res://world/towns/fittings.gd"

const TYPES := ["cave_entrance","shelter_lintel","vault_bunk"]


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"cave_entrance": bluff()
		"shelter_lintel": tunnel()
		"vault_bunk": bunk()


func bluff() -> void:
	var side := 1 if number else -1
	# Leave a walking aisle along both sides of the occupied bunks.
	box(0,3.24,0.,11.92,11.38,27.8,"695749")
	for j in 8:
		var z := -13.+j*3.93
		var h := rng.randf_range(8.,11.3)+3.3*sin(j*.48)
		box(rng.randf_range(-.23,.53)*side,-.87,z,5.84,h,4.76,"efe3bb","outcrop"+str((j+2*number)%4),Basis(Vector3.UP,rng.randf_range(-.18,.18)))
		box(-5.38*side,.51,z,1.01,h*.59,4.4,"c7c5a3","outcrop2")
		if number==0 or j%3:
			box(5.4*side,-1.9,z-1.,2.5,h*.68,4.52,BONE,"outcrop0")
		if number==0:
			box(8.95*side,-1.2,z+2.,4.15,h*.48,5.52,SAND,"outcrop1")
	for i in 8:
		var taper := .35+sin(i*PI/9.)*.52
		var x := -4.45+i*1.57
		box(x,2.6,13.4,1.9,4.2+4.3*taper,1.8,"f1e2b4","outcrop"+str(i%3))
		for j in 6:
			var a := rng.randf_range(.21,1.49)
			box(x+rng.randf_range(-.6,.6),-.16,15.+rng.randf_range(.1,5.)-j*.18,a,a*rng.randf_range(.52,1.38),a*.78,"cebd95","scree"+str(j%4))
	# Staggered shuttered guard booth on the west shoulder.
	if number==0:
		box(-1.,.92,19.68,4.1,4.6,2.7,"975d3b","brick")
		box(-1.,2.12,21.08,3.84,1.62,.17,GLASS)
		box(-1.,1.17,21.24,4.42,.16,.56,BONE)
		for i in 7:
			box(-2.81+.61*i,2.14,21.2,.058,1.68,.1,IRON,"steel")
		box(-1.,3.37,20.2,5.59,.28,4.3,BLUE,"steel",Basis(Vector3.RIGHT,-.071))
		k.boxes.append([Vector3(-1.,.92,19.68),Vector3(4.1,4.6,2.7)])
		for x in [-3.,1.]:
			box(x,1.05,22.21,.12,4.7,.14,STEEL,"steel")
		box(-1.,3.92,22.43,4.6,.72,.17,"925032")
		label(Vector3(-1.,3.92,22.59),.52,"TICKETS")
		beam(Vector3(-6.87,-2.,16.),Vector3(-6.63,7.57,16.),.21,RUST)
		wire(Vector3(-6.63,7.46,16.),Vector3(6.7,6.,15.),1.44,.035,true)


func tunnel() -> void:
	# The sector already lifts the lintel five metres. All other local
	# heights here are relative to that opening, including the light string.
	box(0,1.28,-12.,8.44,1.84,29.13,"514337")
	k.boxes.append([Vector3(0,1.28,-12.),Vector3(8.44,1.84,29.13)])
	for j in 8:
		box(.57*sin(j),3.25,1.19-3.58*j,6.21,1.75,4.2,BONE,"scree"+str(j%4))
		for side: int in [-1,1]:
			var p := Vector3(side*3.73,-5.7,1.2-j*3.83)
			beam(p,p+Vector3.UP*5.96,.29,"835437")
			beam(p+Vector3.UP*4.,p+Vector3(-1.63*side,5.61,0),.24,"9a6e48")
			for y in [.64,4.21,5.36]:
				k.place("steel",p+Vector3.UP*y,Vector3(.37,.19,.37),IRON)
			var a := rng.randf_range(.25,.58)
			box(side*2.32,.41,1.-3.7*j,a,rng.randf_range(.78,1.84),.81,"928775","bough",Basis(Vector3.RIGHT,PI))
		box(0,.09,1.2-j*3.83,7.9,.33,.34,"b18558","steel")
	for i in 5:
		box((i-2)*1.84,2.9,.74,2.65,rng.randf_range(1.03,2.3),2.77,BONE,"scree"+str(i%3))
	box(0,1.14,4.12,9.62,1.66,.26,"255652","steel",Basis(Vector3.BACK,-.031))
	label(Vector3(0,1.16,4.49),.83,"INNER SPACE")
	box(0,.073,4.04,6.9,.69,.49,"8a4226")
	label(Vector3(0,.082,4.34),.41,"SHELTER   •   LOWER LEVEL")
	for i in 4:
		var a := Vector3(1.46,-.19,1.7-6.5*i)
		wire(a,a-Vector3.BACK*6.5,.51,.035)
		k.place("steel",a+Vector3.DOWN*.17,Vector3(.7,.24,.7),IRON)
		k.place("lamp",a+Vector3.DOWN*.33,Vector3(.52,.09,.52),LAMP)
	for side: int in [-1,1]:
		box(side*3.94,-.08,3.91,.48,1.4,.51,STEEL,"steel")
		box(side*3.94,.32,4.31,.22,.32,.24,LAMP,"beacon")
		box(side*3.91,-2.66,3.91,.23,5.2,.23,GOLD,"steel")
		beam(Vector3(side*3.94,1.39,4.09),Vector3(side*3.94,.27,1.54),.17,IRON)
		beam(Vector3(side*3.27,-.65,-25.86),Vector3(side*3.27,-.65,1.63),.15,IRON,"patinated")
	# Silt piles conceal the bright triangle beneath the back cut. Leave
	# the existing secondary route at the rear of the shelter passable.
	for j in 5:
		box(-3.03+.42*j,-4.5,-25.7-j*.45,1.17,4.83,2.1,SAND,"outcrop1")


func bunk() -> void:
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			box(side*(s.x*.5-.06),.72,end*(s.z*.5-.05),.068,1.54,.068,STEEL,"steel")
	for y: float in [.22,1.09]:
		box(0,y,0,s.x,.101,s.z,IRON,"steel")
		box(0,y+.117,0,s.x*.93,.16,s.z*.94,"857456")
		box(0,y+.24,-s.z*.31,s.x*.72,.14,.42,"d5be92","round")
		box(.02,y+.21,.46,s.x*.97,.051,.81,"45635f")
		box(s.x*.5,y+.06,.48,.066,.37,.84,"425953")
	for j in 4:
		box(0,.33+j*.29,s.z*.48,s.x,.051,.052,IRON,"steel")
