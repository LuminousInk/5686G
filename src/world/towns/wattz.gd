extends "res://world/towns/fittings.gd"

const TYPES := ["chip_fab","executive_dome","loading_bay","wattz_billboard"]
const GLACIER := "e2d7b8"
const DEEP := "274c50"
const AQUA := "438986"
const TUBE := "98edda"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	match kind:
		"chip_fab": plant()
		"executive_dome": office()
		"loading_bay": receiver()
		"wattz_billboard": board()


func plant() -> void:
	# Broad horizontal bands wrap the full plant. The four dock slots
	# remain independent, with an unbroken public approach on the south.
	box(0,7.9,0,75.96,22.2,32.,DEEP)
	for y: float in [1.1,8.3,12.3,16.4,18.8]:
		box(0,y,0,76.83,1.31,32.92,GLACIER)
		box(0,y-.68,0,77.04,.19,33.28,AQUA,"steel")
	for side: int in [-1,1]:
		for j in 19:
			var x := (j-9)*3.96
			box(x,4.61,16.27*side,3.74,6.02,.64,BONE if j%4==2 else GLACIER)
			if j%3!=0:
				for i in 5:
					box(x,3.23+.38*i,side*16.61,2.66,.21,.18,DEEP,"steel")
			for y: float in [10.32,14.37]:
				var glass := GLASS if (j+1)%5 else "385458"
				box(x,y,16.13*side,3.73,2.77,.33,glass)
				box(x,y,16.33*side,.11,2.71,.13,STEEL,"steel")
				box(x,y+.43,16.39*side,3.76,.11,.14,AQUA,"steel")
			box(x+1.96,12.54,16.51*side,.25,9.34,.47,GLACIER)
		for j in 8:
			var z := -14.+j*4.
			box(38.19*side,5.4,z,.52,15.94,3.66,GLACIER)
			box(38.49*side,11.,z,.29,4.89,3.3,AQUA,"steel")
			for i in 8:
				box(side*38.81,9.06+.52*i,z,.42,.23,3.23,IRON,"steel",Basis(Vector3.BACK,side*.43))
		var x := side*33.96
		box(x,9.82,16.76,5.11,23.8,1.48,AQUA,"steel")
		for i in [-1,0,1]:
			box(x+i*1.49,10.71,17.56,.51,21.73,.68,GLACIER)
			box(x+i*1.49,18.75,17.96,.08,5.57,.09,TUBE,"lamp")
		for j in 4:
			var p := Vector3(side*(9.78+j*6.47),19.53,1.13)
			cooler(p+Vector3.FORWARD*8.,2.3)
			cooler(p+Vector3.BACK*6.8,1.65)
			var inlet := p+Vector3(0,1.44,-3.51)
			beam(inlet,inlet+Vector3.BACK*8.46,.71,AQUA,"patinated")
	box(0,19.56,0,75.67,.24,31.63,STEEL,"steel")
	box(0,16.31,17.03,35.9,6.13,1.29,DEEP,"steel")
	box(0,16.62,17.72,34.12,4.82,.18,"203e42")
	label(Vector3(0,16.76,17.88),4.52,"W A T T Z",TUBE)
	label(Vector3(0,12.91,17.82),1.05,"TAYLOR     •     MICROELECTRONICS")
	for y in [13.37,19.33]:
		box(0,y,17.73,35.43,.14,.19,TUBE,"lamp")
	for side: int in [-1,1]:
		guard(Vector3(-37.,19.76,side*15.74),Vector3(37.,19.76,side*15.74),28,STEEL)
		for j in 3:
			var x := side*(25.2+2.03*j)
			var h := 7.4 if j==1 else 5.69
			box(x,19.4+h*.5,-4.,1.52,h,1.52,GLACIER,"patinated")
			for dy in [.19,.73]:
				box(x,19.4+h-dy,-4.,1.61,.22,1.61,RED,"patinated")
			box(x,19.42+h,-4.,1.2,.07,1.2,BLACK,"drum")
	ladder(30.,17.27,.85,19.88)
	for j in 3:
		var d := j*.41
		wire(Vector3(-34.,21.+d,17.74),Vector3(0.,19.49,17.33),1.69+d,.067)


func receiver() -> void:
	var id := str(number-1).pad_zeros(2)
	box(0,2.74,0.,11.97,8.47,7.99,GLACIER)
	box(0,6.87,.25,12.54,.64,9.11,AQUA,"steel")
	shutter(Vector3(0,.19,4.03),7.83,4.53,AQUA,1.21 if number==4 else .18)
	box(0,5.87,4.22,9.44,.99,.32,DEEP)
	label(Vector3(0,5.89,4.46),.73,"RECEIVING   /   "+id,TUBE)
	for side: int in [-1,1]:
		var x := side*5.
		box(x,2.34,4.13,.9,4.73,.46,IRON,"steel")
		for i in 6:
			box(x,.52+i*.58,4.42,.97,.256,.11,GOLD,"steel",Basis(Vector3.BACK,side*.42))
		box(x,4.85,4.52,.34,.39,.35,TUBE if number!=4 else RED,"beacon")
		k.place("round",Vector3(x,6.32,4.51),Vector3(.7,.7,.77),STEEL)
	for j in 3:
		var x := (j-1)*2.42
		beam(Vector3(x,7.46,3.),Vector3(x,7.46,-4.88),.23,IRON,"patinated")


func office() -> void:
	box(0,5.,0,15.6,14.,15.6,GLACIER,"drum")
	for i in 3:
		box(0,12.3+1.19*i,0,16.+1.67*i,1.16,16.+1.67*i,AQUA if i%2 else BONE,"patinated")
	box(0,16.21,0,17.84,3.11,17.84,GLASS,"drum")
	box(0,18.,0,19.41,.5,19.41,GLACIER,"drum")
	box(0,18.2,0,17.2,7.44,17.2,"486b6b","calotte")
	for i in 20:
		var turn := Basis(Vector3.UP,i*TAU/20.)
		var v := turn.z
		k.place("steel",v*8.97+Vector3.UP*16.36,Vector3(.18,3.24,.23),GLACIER,turn)
		k.place("stone",v*7.72+Vector3.UP*4.96,Vector3(.43,13.41,.43),AQUA,turn)
		var a := v*8.66+Vector3.UP*18.
		for j in range(1,7):
			var theta := j*PI/12.
			var b := Vector3.UP*(18.21+7.54*sin(theta))+v*8.7*cos(theta)
			beam(a,b,.127,GLACIER)
			a = b
	box(0,25.93,0,3.34,.86,3.34,AQUA,"patinated")
	box(0,29.31,0,.16,7.48,.16,STEEL,"patinated")
	box(0,33.14,0,.37,.52,.37,RED,"beacon")
	for i in 3:
		box(0,26.66+i*.47,0,2.1-.45*i,.14,2.1-.45*i,TUBE,"drum")
	# A weathered access bridge from the executive drum to the factory.
	gantry(Vector3(-5.3,10.61,-4.93),Vector3(-14.,10.61,-11.43),2.74,7,.23,AQUA)
	beam(Vector3(-5.3,10.33,-4.93),Vector3(-14.,10.33,-11.43),.39,STEEL,"steel",3.42)


func board() -> void:
	box(0,4.18,0,16.,5.41,.77,DEEP,"steel")
	box(0,4.29,.46,15.41,4.71,.14,"163639")
	for side: int in [-1,1]:
		box(5.6*side,1.,0,.56,7.44,.66,STEEL,"steel")
		box(7.79*side,4.19,.42,.23,5.56,.24,GLACIER)
	for y in [1.76,6.56]:
		box(0,y,.59,15.77,.13,.14,TUBE,"lamp")
	label(Vector3(0,4.69,.62),2.52,"W A T T Z",TUBE)
	label(Vector3(0,2.83,.63),.73,"FACTORY     /     RETURNS",BONE)
	for i in 8:
		var x := -7.+i*2.
		beam(Vector3(x,1.85,0.),Vector3(x,1.46,1.53),.075,STEEL)
		box(x,1.6,1.63,.52,.26,.27,BLACK,"steel")
