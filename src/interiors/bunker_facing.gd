extends RefCounted

# Exterior skins sit just beyond the permanent, baked interior panels. Leave
# the ramp, threshold and inner faces alone, including the walkable opening.
const Kit = preload("res://world/civic.gd")
const INK := "343b38"
const RED := "8d3d28"
const LINEN := "c4b798"
const HAZARD := "d6983f"
var kit := Kit.new()


func box(style: String,at: Vector3,span: Vector3,tone: String,angle := 0.) -> void:
	kit.place(style,at,span,tone,Basis(Vector3.FORWARD,angle))


func pipe(at: Vector3,length: float,width: float,vertical: bool,tone: String) -> void:
	var tilt := Basis.IDENTITY if vertical else Basis(Vector3.FORWARD,PI*.5)
	kit.place("patinated",at,Vector3(width,length,width),tone,tilt)


func install(room: Node3D) -> void:
	var east := String(room.get_parent().name).ends_with("_03")
	var tone := "736e61" if east else "747466"
	# The foot of this raised slab is visible well below the datum at the
	# second bunker. Panel dividers and drip edges follow the original outline.
	for side: int in [-1,1]:
		box("stone",Vector3(side*10.433,2.18,0.),Vector3(.034,12.32,13.87),tone)
		for z in range(-6,7,3):
			box("steel",Vector3(side*10.484,2.12,z),Vector3(.078,12.12,.121),INK)
		for y: float in [-.95,2.84,7.92]:
			box("stone",Vector3(side*10.51,y,0.),Vector3(.17,.23,13.84),LINEN)
		var x := side*6.23
		box("stone",Vector3(x,2.13,6.941),Vector3(8.4,12.26,.053),tone)
		for i in 6:
			var a := side*(2.23+1.58*i)
			box("steel",Vector3(a,2.12,6.982),Vector3(.067,12.12,.065),INK)
			box("stone",Vector3(a+side*.06,2.11,6.979),Vector3(.07,12.07,.057),"8d8676")
			for y: float in [-.56,2.31,4.18,7.52]:
				kit.place("round",Vector3(a,y,7.04),Vector3(.09,.09,.09),INK)
		for y: float in [-1.16,2.83,7.93]:
			box("stone",Vector3(x,y,7.011),Vector3(8.52,.27,.173),LINEN)
		for y: float in [1.13,1.23]:
			box("steel",Vector3(x,y,7.029),Vector3(8.39,.051,.034),HAZARD)
		box("steel",Vector3(x,2.55,7.044),Vector3(8.4,.094,.07),RED)
		vent(side*8.05,5.93)
		vent(side*3.44,1.82)
		riser(side*9.66)
		for j in 4:
			var stem := side*2.19
			box("steel",Vector3(stem,3.4+j*.32,7.225),Vector3(.34,.116,.035),HAZARD,.58*side)
		box("steel",Vector3(side*5.15,5.84,7.038),Vector3(2.4,1.64,.111),INK)
		var id := "04" if east else "02"
		kit.labels.append([Vector3(side*5.15,5.86,7.114),.013,103,Color("e9cd91"),id])
		box("lamp",Vector3(side*5.15,6.63,7.138),Vector3(2.19,.047,.086),"f1cf86")
	box("stone",Vector3(0,2.18,-6.94),Vector3(20.86,12.32,.063),tone)
	box("stone",Vector3(0,7.27,6.946),Vector3(4.03,1.59,.06),tone)
	box("stone",Vector3(0,-.39,6.943),Vector3(4.03,7.,.04),tone)
	box("steel",Vector3(0,8.34,0),Vector3(21.14,.18,14.14),INK)
	box("steel",Vector3(0,7.35,7.05),Vector3(4.84,.98,.15),RED)
	kit.labels.append([Vector3(0,7.35,7.15),.0059,60,Color("ffdf9e"),"MOTOR POOL" if east else "FIELD DEPOT"])
	for y: float in [7.76,7.96]:
		pipe(Vector3(0.,y,7.185),20.39,.112,false,INK)
	kit.publish(room,"wayfinding",Vector3.ONE)


func vent(x: float,y: float) -> void:
	box("steel",Vector3(x,y,7.053),Vector3(2.22,1.03,.096),INK)
	for i in 7:
		var at := Vector3(x,y-.381+.124*i,7.119)
		kit.place("steel",at,Vector3(1.97,.062,.14),"817967",Basis(Vector3.RIGHT,.37))
	for edge: int in [-1,1]:
		box("steel",Vector3(x+edge*1.04,y,7.104),Vector3(.095,1.04,.061),RED)


func riser(x: float) -> void:
	for i in 2:
		var a := x+i*.24
		pipe(Vector3(a,2.09,7.143),11.43,.157,true,RED if i else "5d5551")
		for y: float in [-1.1,.55,3.2,5.8,7.69]:
			pipe(Vector3(a,y,7.143),.108,.22,true,INK)
			box("steel",Vector3(a,y,7.08),Vector3(.24,.075,.18),INK)
