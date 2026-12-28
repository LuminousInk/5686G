extends "res://world/towns/fittings.gd"

const TYPES := ["wooden_hall","dance_floor"]
const HONEY := "af8858"
const CEDAR := "805e44"
const LIME := "e8d9b9"
const OXBLOOD := "7d3329"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	if kind=="wooden_hall":
		pavilion()
	else:
		dance_floor()


func pavilion() -> void:
	box(0,2.81,0,25.92,10.12,14.93,BLACK)
	for side: int in [-1,1]:
		for i in 53:
			var x := (i-26)*.49
			var top := 12.42-absf(x)*.34
			var wood: String = [HONEY,"b9946b","b89d78","ad8858","b98b5a"][rng.randi()%5]
			box(x,top*.5-.73,side*7.55,.477,top+1.46,.19,wood,"timber")
		for i in 32:
			box(side*13.,3.3,(i-15.5)*.47,.16,9.44,.46,HONEY,"timber")
		var slope := Basis(Vector3.BACK,-.33*side)
		for j in 14:
			if side==1 and j in [4,5,6]:
				continue
			var center := Vector3(side*6.79,10.29,(j-6.5)*1.27)
			k.place("steel",center,Vector3(14.54,.26,1.26),RUST if j%4==0 else STEEL,slope)
			k.place("steel",center+Vector3(0,.21,.56),Vector3(14.45,.11,.083),IRON,slope)
		for j in 8:
			var z := j*2.22-7.66
			beam(Vector3(0,12.25,z),Vector3(side*13.53,7.64,z),.24,CEDAR,"timber")
		for i in 5:
			var z := i*2.82-5.7
			box(side*13.16,4.03,z,.16,3.72,2.23,GLASS)
			for j in 4:
				box(side*13.24,2.53+j, z,.09,.092,2.3,LIME,"timber")
		beam(Vector3(0,12.5,8.71),Vector3(side*13.51,7.92,8.71),.29,LIME,"timber")
		box(side*12.7,3.16,7.74,.37,9.78,.43,LIME,"timber")
		for i in 3:
			window(side*(4.84+i*3.1))
	box(0,12.68,0,.41,.24,18.26,RUST,"steel")
	box(0,9.34,7.74,13.52,2.11,.48,LIME,"timber")
	for y in [8.4,10.28]:
		box(0,y,8.03,13.54,.11,.11,OXBLOOD,"timber")
	label(Vector3(0,9.34,8.11),1.59,"GRUENE HALL","4e3023")
	label(Vector3(.12,11.03,7.87),.58,"1878","492f20")
	# The existing hall is solid. Its shuttered double doors face the stage.
	for side: int in [-1,1]:
		var x := 1.18*side
		box(x,2.17,7.72,2.29,4.29,.33,OXBLOOD,"timber")
		for j in 5:
			box(x-.92+.46*j,2.14,7.94,.43,4.16,.12,"73372a","timber")
		for j in 2:
			box(x,1.46+j*1.63,8.,1.85,1.36,.09,BLACK)
		box(side*.32,1.84,8.14,.13,.5,.23,BONE,"steel")
	box(0,5.87,9.74,26.74,.19,5.52,STEEL,"steel",Basis(Vector3.RIGHT,.17))
	for j in 7:
		var x := (j-3)*4.13
		if j!=3:
			box(x,2.32,12.,.34,6.57,.38,CEDAR,"timber")
			beam(Vector3(x,4.1,12.),Vector3(x,5.68,10.),.22,HONEY,"timber")
			for side: int in [-1,1]:
				beam(Vector3(x,3.91,12.),Vector3(x+1.42*side,5.34,12.),.18,HONEY,"timber")
		box(x,5.67,9.74,.13,.23,5.51,HONEY,"timber",Basis(Vector3.RIGHT,.17))
	box(0,5.33,12.,26.61,.34,.34,LIME,"timber")
	for y in [5.12,4.94]:
		wire(Vector3(-12.41,y,12.31),Vector3(-.1,y-.24,12.31),.69,.031,true)
		wire(Vector3(-.1,y-.24,12.31),Vector3(12.41,y,12.31),.61,.031,y>5.)
	box(0,4.93,12.2,.07,.94,.13,BLACK,"steel")
	for j in 5:
		box((j-2)*4.6,.13,9.44,4.56,.33,3.82,HONEY,"timber")
	k.boxes.append([Vector3(0,.13,9.44),Vector3(23.,.33,3.82)])


func window(x: float) -> void:
	box(x,3.16,7.71,2.18,3.46,.19,GLASS)
	for i in 5:
		box(x,1.51+i*.82,7.91,2.31,.091,.16,LIME,"timber")
	for i in [-1,0,1]:
		box(x+1.06*i,3.15,7.92,.087,3.44,.16,BONE,"timber")
	if x<0 and x>-8:
		box(x,3.23,8.11,2.55,.31,.16,CEDAR,"timber",Basis(Vector3.BACK,.37))
		box(x,2.62,8.16,2.45,.38,.16,CEDAR,"timber",Basis(Vector3.BACK,-.31))


func dance_floor() -> void:
	box(0,-.38,0,25.,.86,15.,CEDAR,"timber")
	for i in 45:
		var z := -7.3+i*.332
		var join := -5.+float((i*11)%10)
		var tint: String = [HONEY,CEDAR,"a7815a","a48961"][rng.randi()%4]
		box((join-12.5)*.5,.136,z,12.46+join,.17,.319,tint,"timber")
		box((join+12.5)*.5,.136,z,12.46-join,.17,.319,tint,"timber")
	for side: int in [-1,1]:
		for i in 4:
			var p := Vector3(11.9*side,4.54,-6.81+i*4.57)
			beam(p-Vector3.UP*5.88,p,.17,STEEL)
			if side==1:
				wire(p,Vector3(-11.9,p.y,p.z),.84+.17*sin(i),.029,true)
			if i<3:
				guard(p-Vector3.UP*4.39,p+Vector3(0,-4.39,4.57),3,CEDAR)
		# Old cabinets and the rotted cones of the house PA.
		for j in 2:
			var x := side*(8.73+j*1.08)
			box(x,1.39,-6.84,1.04,2.31,.88,BLACK,"timber")
			for y in [.91,1.91]:
				box(x,y,-6.36,.76,.17,.76,IRON,"drum",Basis(Vector3.RIGHT,PI*.5))
				box(x,y,-6.264,.53,.072,.53,BLACK,"drum",Basis(Vector3.RIGHT,PI*.5))
				box(x,y,-6.19,.17,.1,.17,BONE,"drum",Basis(Vector3.RIGHT,PI*.5))
	for j in 5:
		var z := 7.65+j*.32
		box(0,.073-.16*j,z,6.14,.27,.36,HONEY,"timber")
