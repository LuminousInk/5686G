extends RefCounted

# The Paluxy crash site. One nacelle is folded into the wash and the other
# still has a bent shaft. The gameplay object retains its authored yaw.
const RUST := "7e3e28"
const HULL := "66654c"
const MOSS := "555346"
const DARK := "2e2a27"
const ASH := "1f201e"
const GOLD := "d09838"
const ZINC := "968776"
var kit
var twist := Basis(Vector3.FORWARD,.09)*Basis(Vector3.RIGHT,-.085)


func piece(p: Vector3,dims: Vector3,tone: String,style := "steel",turn := Basis.IDENTITY) -> void:
	kit.place(style,twist*p,dims,tone,twist*turn)


func spar(a: Vector3,b: Vector3,w: float,h: float,tone: String) -> void:
	var direction := a.direction_to(b)
	var up := Vector3.RIGHT if absf(direction.y)>.96 else Vector3.UP
	piece((a+b)*.5,Vector3(w,h,a.distance_to(b)),tone,"steel",Basis.looking_at(direction,up))


func build(owner) -> void:
	kit = owner
	# Keel, scorched cargo bay and broken radome.
	piece(Vector3(0,.66,1.61),Vector3(2.79,1.66,8.29),MOSS,"round")
	piece(Vector3(0,1.21,2.31),Vector3(3.39,2.81,5.84),HULL,"round")
	piece(Vector3(0,1.32,4.63),Vector3(2.87,1.93,2.96),DARK,"round")
	piece(Vector3(0,.87,5.39),Vector3(2.31,1.76,1.73),MOSS,"round")
	piece(Vector3(0,2.6,2.24),Vector3(2.31,.25,3.77),HULL)
	piece(Vector3(0,1.17,-.78),Vector3(2.92,1.75,3.91),ASH)
	piece(Vector3(.22,.68,-2.1),Vector3(3.51,.41,1.96),RUST,"steel",Basis(Vector3.RIGHT,.16))
	for side in [-1.,1.]:
		var hinge := Vector3(side*1.21,1.93,.35)
		var nose := Vector3(.27*side,1.41,5.87)
		spar(hinge,Vector3(1.44*side,1.48,4.24),.36,.34,HULL)
		spar(Vector3(1.44*side,1.52,4.28),nose,.23,.22,MOSS)
		spar(nose,Vector3(.19*side,2.53,4.12),.14,.17,ZINC)
		spar(Vector3(1.29*side,1.24,5.18),Vector3(side,2.59,4.16),.17,.21,HULL)
		spar(Vector3(1.72*side,.29,-2.19),Vector3(1.71*side,.6,3.11),.46,.51,HULL)
		for i in 6:
			var p := Vector3(side*1.49,1.31,-2.5+i*.87)
			var tilt := Basis(Vector3.RIGHT,.28*sin(i*3.1+side))
			piece(p,Vector3(.24,1.8,.12),MOSS,"steel",tilt)
			if i in [0,1,4]:
				piece(p+Vector3.UP*.176,Vector3(.29,1.36,.88),HULL,"steel",tilt)
		for i in 8:
			piece(Vector3(1.59*side,1.74,.19+i*.211),Vector3(.34,.094,.14),DARK)
		var shaft := Vector3(3.07*side,1.4+side*.79,-.15)
		spar(hinge,shaft,1.51,.62,HULL)
		spar(hinge+Vector3.FORWARD*1.6,shaft-Vector3.BACK*.41,.22,.26,RUST)
		engine(shaft,side)
		kit.boxes.append([twist*shaft,Vector3(1.51,1.68,3.06)])
	# The tail number panel buckled in the impact.
	spar(Vector3(0,.78,-1.77),Vector3(.95,1.52,-6.61),.95,.83,MOSS)
	spar(Vector3(.95,1.53,-6.18),Vector3(1.39,3.86,-6.97),1.07,.19,HULL)
	spar(Vector3(.39,1.56,-5.64),Vector3(-2.41,2.28,-6.14),.83,.18,HULL)
	for i in 3:
		piece(Vector3(.83+i*.044,2.53+i*.25,-6.47),Vector3(.227,.091,.89),GOLD)
	for i in 4:
		var a := Vector3(-.85+i*.41,2.21,-1.04)
		spar(a,a+Vector3(-.38,1.37-i*.12,-1.56),.051,.056,DARK)


func engine(p: Vector3,side: float) -> void:
	var axis := Basis(Vector3.RIGHT,PI*.5)
	piece(p,Vector3(1.45,3.25,1.45),HULL,"drum",axis)
	for z in [-1.58,-1.,.24,1.13,1.54]:
		piece(p+Vector3.BACK*z,Vector3(1.57,.127,1.57),RUST,"drum",axis)
	piece(p+Vector3.BACK*1.65,Vector3(1.37,.11,1.37),ASH,"drum",axis)
	var hub := p+Vector3.BACK*1.78
	for i in 9:
		spar(hub,hub+Vector3.UP.rotated(Vector3.BACK,TAU*i/9.)*.67,.067,.22,DARK)
	piece(hub+Vector3.BACK*.24,Vector3(.55,.75,.55),ZINC,"drum",axis)
	for i in 3:
		var dir := Vector3.UP.rotated(Vector3.BACK,TAU*i/3.+side*.67)
		var mid := hub+dir*.59+Vector3.BACK*.58
		spar(hub+Vector3.BACK*.46,mid,.151,.214,RUST)
		if i==2 or (i==0 and side<0):
			continue
		var tip := mid+dir*1.59+Vector3.BACK*.42
		spar(mid,tip,.32,.095,DARK)
		spar(tip,tip+dir*.298,.316,.112,GOLD)
