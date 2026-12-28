extends "res://world/towns/fittings.gd"

const TYPES := ["wooden_hall","dance_floor"]
const HONEY := "856448"
const CEDAR := "6d4d3d"
const LIME := "b59d7c"
const OXBLOOD := "672e22"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	if kind=="wooden_hall":
		pavilion()
		preload("res://world/towns/old_hall.gd").new().build(k,s)
	else:
		dance_floor()


func pavilion() -> void:
	box(0,2.81,0,25.92,10.12,14.93,BLACK)
	for side: int in [-1,1]:
		for i in 53:
			var x := (i-26)*.49
			var top := 12.42-absf(x)*.34
			var wood: String = [HONEY,"a47a59","87654d","895f40","997557","6b5241"][rng.randi()%6]
			if x>6.74 and side>0:
				wood = ["453532","53392f","614436"][i%3]
			var end := top-rng.randf_range(.143,.66) if i in [4,8,9,10,39,41,45,46,48] else top
			box(x,end*.5-.73,side*7.55,.474,end+1.46,.184+.036*sin(i*1.67),wood,"timber")
		for i in 32:
			box(side*13.,3.3,(i-15.5)*.47,.16,9.44,.46,HONEY,"timber")
		for i in 5:
			var z := i*2.82-5.7
			box(side*13.16,4.03,z,.16,3.72,2.23,GLASS)
			for j in 4:
				box(side*13.24,2.53+j, z,.09,.092,2.3,LIME,"timber")
		beam(Vector3(0,12.5,8.71),Vector3(side*13.51,7.92,8.71),.29,LIME,"timber")
		box(side*12.7,3.16,7.74,.37,9.78,.43,LIME,"timber")
		for i in 3:
			window(side*(4.84+i*3.1))
	box(0,9.34,7.74,13.52,2.11,.48,LIME,"timber")
	for y in [8.4,10.28]:
		box(0,y,8.03,13.54,.11,.11,OXBLOOD,"timber")
	label(Vector3(0,9.34,8.11),1.59,"GRUENE HALL","311f19")
	label(Vector3(.12,11.03,7.87),.58,"1878","2e2420")
	# The existing hall is solid. Its shuttered double doors face the stage.
	for side: int in [-1,1]:
		var x := 1.18*side
		box(x,2.17,7.72,2.29,4.29,.33,OXBLOOD,"timber")
		for j in 5:
			box(x-.92+.46*j,2.14,7.94,.43,4.16,.12,"73372a","timber")
		for j in 2:
			box(x,1.46+j*1.63,8.,1.85,1.36,.09,BLACK)
		box(side*.32,1.84,8.14,.13,.5,.23,BONE,"steel")
	for j in 7:
		var x := (j-3)*4.13
		if j!=3:
			if j==5:
				beam(Vector3(x+.491,-.55,11.86),Vector3(x,5.54,12.),.363,CEDAR,"timber")
			else:
				box(x,2.32,12.,.34,6.57,.38,CEDAR,"timber")
			beam(Vector3(x,4.1,12.),Vector3(x,5.68,10.),.22,HONEY,"timber")
			for side: int in [-1,1]:
				beam(Vector3(x,3.91,12.),Vector3(x+1.42*side,5.34,12.),.18,HONEY,"timber")
		box(x,5.67,9.74,.13,.23,5.51,HONEY,"timber",Basis(Vector3.RIGHT,.17))
	box(-3.21,5.33,12.,20.21,.34,.34,LIME,"timber")
	beam(Vector3(6.53,5.345,12.),Vector3(8.12,4.977,11.991),.188,OXBLOOD,"timber")
	beam(Vector3(8.18,4.934,12.),Vector3(13.14,5.284,12.),.291,CEDAR,"timber")
	for y in [5.12,4.94]:
		wire(Vector3(-12.41,y,12.31),Vector3(-.1,y-.24,12.31),.69,.031,y>5.)
		wire(Vector3(-.1,y-.24,12.31),Vector3(12.41,y-.291,12.31),.97 if y>5. else 1.29,.031,y>5.)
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
	var woods := ["61483a","694a3c","755547","74523c","846348","69493b","745842"]
	for i in 45:
		var z := -7.3+i*.332
		var left := -12.5
		var a := rng.randf_range(-9.26,-2.64)
		var b := rng.randf_range(1.44,9.721)
		for edge: float in [a,b,12.5]:
			var middle := (left+edge)*.5
			var length := edge-left
			var tint: String = woods[rng.randi()%7]
			var y := .137+rng.randf_range(-.012,.0)
			var warp := .0
			if left< -12. or edge>12.:
				if i%7 in [0,4]:
					tint = "574b44"
					warp = rng.randf_range(-.014,.014)
				if i==14 and edge>12. or i==36 and left< -12.:
					left = edge
					continue
			var plank := Basis(Vector3.BACK,warp)
			var p := Vector3(middle,y,z)
			k.place("timber",p,Vector3(length-.032,.17,.315),tint,plank)
			for sign_x: int in [-1,1]:
				var pin := p+plank*Vector3((length*.5-.094)*sign_x,.083,.0)
				k.place("steel",pin,Vector3(.051,.017,.064),IRON,plank)
			if i%3==0 and absf(middle)>4.:
				var patch := p+plank*Vector3(.168,.089,-.024)
				k.place("flaking",patch,Vector3(.67,.008,.141),"614734",plank)
			left = edge
	for side: int in [-1,1]:
		for i in 4:
			var p := Vector3(11.9*side,4.54,-6.81+i*4.57)
			beam(p-Vector3.UP*5.88,p,.17,STEEL)
			if side==1:
				var end := Vector3(-11.9,p.y,p.z)
				if i==1:
					# The failed cable trails down the east support.
					wire(p,p+Vector3(-1.314,-2.592,.52),.694,.041)
				else:
					wire(p,end,.841+.341*sin(i),.037,i!=2)
			box(p.x,1.384,p.z,.216,.724,.217,CEDAR,"timber")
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
		box(0,.073-.16*j,z,6.14,.27,.36,CEDAR,"timber")
		for x: float in [-2.694,-1.351,1.351,2.694]:
			box(x,.214-.16*j,z,.158,.023,.256,IRON,"steel")
