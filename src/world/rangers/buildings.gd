extends RefCounted

# All cabins have an open door and a real floor. The low side stands on
# cedar piers so the surrounding dry wash can run under the building.
const IRON := "473c39"
const LIME := "d7ba80"
const WOOD := "89664b"
const SHALE := "594439"
const ZINC := "79776b"
const OXIDE := "95432d"
const PINE := "31514f"
var lot
var origin := Vector3.ZERO
var bearing := Basis.IDENTITY
var paint: String


func _init(site) -> void:
	lot = site


func local(x: float,y: float,z: float) -> Vector3:
	return origin+bearing*Vector3(x,y,z)


func foot(x: float,z: float) -> Vector3:
	var p := local(x,0,z)
	return lot.at(p.x,p.z)


func block(x: float,y: float,z: float,w: float,h: float,d: float,color: String,
		style := "board",solid := false,tilt := Basis.IDENTITY) -> void:
	lot.part(style,local(x,y,z),Vector3(w,h,d),color,bearing*tilt,solid)


func deck(x: float,z: float,w: float,d: float,rise: float) -> void:
	origin = lot.at(x,z)
	var low := origin.y
	var high := origin.y
	for a: float in [-w,0.,w]:
		for b: float in [-d,0.,d]:
			var ground := foot(a,b)
			low = minf(low,ground.y)
			high = maxf(high,ground.y)
	origin.y = high+rise
	for a: float in [-w+.21,0.,w-.21]:
		for b: float in [-d+.21,d-.21]:
			var base := foot(a,b)
			var level := local(a,-.08,b)
			lot.beam(base-Vector3.UP*.32,level,.29,SHALE,"board")
			if high-low>.64 and a!=0.:
				lot.beam(base,local(a*.4,-.046,b),.14,WOOD,"board")
	for end: float in [-d,d]:
		block(0,-.227,end,2.*w,.36,.16,SHALE)
	block(0,-.108,0,2.*w,.216,2.*d,WOOD,"board",true)
	# A small set of protruding planks carries the boards up to the door.
	for i in 17:
		var h := -.17*(i+1)
		var offset := d+.12+i*.33
		if foot(0,offset).y>=origin.y+h+.058:
			break
		block(0,h-.091,offset,2.23,.182,.37,WOOD,"board",true)
		for side in [-1,1]:
			var ground := foot(side*.83,offset)
			var tip := local(side*.83,h-.08,offset)
			lot.beam(ground-Vector3.UP*.16,tip,.121,SHALE,"board")


func roof(w: float,d: float,head: float,slope: float) -> void:
	var pitch := atan(slope/w)
	var half := Vector2(w,slope).length()+.48
	var depth := d*2.+.91
	block(0,head+slope,0,.26,.24,depth+.11,IRON,"steel")
	for s: float in [-1.,1.]:
		var tilt := Basis(Vector3.BACK,-s*pitch)
		var cover := Vector3(s*(w*.5+.16),head+slope*.5,0)
		block(cover.x,cover.y,0,half,.105,depth,paint,"steel",true,tilt)
		# Half-round bolt seams run down the pitch, with a separate ridge cap.
		var runs := ceili(depth/.385)
		for k in runs+1:
			var p := cover+Vector3(0,.079,(float(k)/runs-.5)*depth)
			block(p.x,p.y,p.z,half,.075,.047,ZINC if k%7 else IRON,"steel",false,tilt)
		for z in [-d-.28,0.,d+.28]:
			block(cover.x,cover.y-.14,z,half,.19,.16,SHALE,"board",false,tilt)
			var tie := local(s*(w-.09),head-.3,z)
			lot.beam(tie,local(0,head+slope-.13,z),.137,WOOD,"board")
		block(w*s,head-.32,0,.183,.273,depth,WOOD)
		block((w+.41)*s,head-.137,0,.14,.215,depth+.21,IRON,"steel")
	for z in [-d,d]:
		block(0,head-.32,z,2.*w,.25,.21,SHALE)
		block(0,head+slope*.5-.19,z,.15,slope+.17,.16,SHALE)


func siding(w: float,d: float,head: float) -> void:
	for side: float in [-1.,1.]:
		for direction: float in [-1.,1.]:
			block(side*(w-.097),head*.5,direction*(d-.081),.189,head+.24,.194,SHALE)
			block(side*w,1.45,direction*(d*.5+.49),.17,2.9,d-.98,paint,"board",true)
		# A recessed side window with a slatted shutter and an open top.
		block(side*w,.504,0,.186,1.008,1.98,paint,"board",true)
		block(side*w,2.55,0,.18,.78,1.98,paint,"board",true)
		block(side*w,1.02,0,.34,.13,2.27,WOOD)
		block(side*w,1.605,0,.16,1.21,.083,IRON)
		for i in range(1,5):
			var at_z := (i-2.5)*d*.43
			block(side*(w+.104),1.484,at_z,.12,2.94,.117,WOOD)
		# The door opening is 2.14 m wide and the porch remains clear.
		block(side*(w+1.07)*.5,1.445,d,w-1.07,2.89,.2,paint,"board",true)
		block(side*1.094,1.34,d+.076,.19,2.68,.18,WOOD)
		block(side*(w-.21),1.441,d+1.48,.187,3.165,.18,SHALE,"board",true)
		var start := local(side*(w-.21),2.15,d+1.48)
		lot.beam(start,start-bearing.z*.97+Vector3.UP*.77,.106,WOOD,"board")
		block(side*(w-.21),1.21,d+.745,.14,.143,1.63,LIME)
		block(side*(w-.19),.61,d+.745,.114,.107,1.63,WOOD)
		for j in 7:
			var y := .192+j*.398
			block(side*(w+1.07)*.5,y,d+.103,w-1.07,.043,.049,SHALE)
	block(0,1.48,-d,w*2.,2.96,.175,paint,"board",true)
	block(0,2.677,d,2.33,.41,.217,WOOD,"board",true)
	block(0,2.965,d+.844,w*2.+.65,.112,2.11,ZINC,"steel",false,Basis(Vector3.RIGHT,.123))
	for i in ceili(w*5.):
		block(-w+i*.4,3.043,d+.846,.047,.045,2.135,IRON,"steel",false,Basis(Vector3.RIGHT,.123))


func cabin(x: float,z: float,yaw: float,tint: String,label: String,w := 3.72,d := 2.74) -> Vector3:
	paint = tint
	bearing = Basis(Vector3.UP,yaw)
	deck(x,z,w,d+.88,.235)
	origin -= bearing.z*.88
	siding(w,d,3.2)
	roof(w,d,3.15,w*.38)
	var chimney := local(.63*w,3.97,-d*.63)
	lot.part("drum",chimney,Vector3(.21,3.13,.21),IRON)
	lot.part("drum",chimney+Vector3.UP*1.478,Vector3(.418,.15,.418),OXIDE)
	lot.lamp(local(.0,2.77,d+.445))
	if label!="":
		lot.plank_sign(local(0,3.421,d+.141),label,minf(w*1.41,5.7),PINE,yaw,.82)
		block(0,.53,-d+.87,w*1.4,.88,.86,WOOD,"board",true)
		for j in 5:
			block((j-2)*.55,1.19,-d+.92,.38,.44,.52,OXIDE if j==2 else ZINC,"steel")
	else:
		for side in [-1,1]:
			block(side*(w-1.02),.25,-.44,1.24,.41,2.4,SHALE,"board",true)
			block(side*(w-1.02),.57,-.41,1.18,.23,2.18,"62694c")
			block(side*(w-1.02),.77,-1.26,.82,.19,.39,"c6b597")
	return local(0,0,d+.69)


func lookout(x: float,z: float,yaw: float,h: float) -> Vector3:
	bearing = Basis(Vector3.UP,yaw)
	paint = ZINC
	deck(x,z,1.93,1.93,h)
	for a: float in [-1.81,1.81]:
		for b: float in [-1.81,1.81]:
			block(a,1.34,b,.196,2.93,.18,WOOD)
			block(a,.58,0,.1,.9,3.68,OXIDE,"steel")
			var low := foot(a,b)
			lot.beam(low,local(a,-.25,-b),.187,IRON,"steel")
			lot.beam(low,local(-a,-.25,b),.125,WOOD,"board")
		block(0,.55,a,3.76,.928,.09,PINE,"steel")
		block(0,1.16,a,3.81,.098,.163,WOOD)
	var distance := local(0,.0,-2.085).y-foot(0,-2.085).y
	for s in [-1,1]:
		block(.42*s,-distance*.5,-2.085,.08,distance+.95,.08,IRON,"steel")
	for j in ceili(distance/.33):
		block(0,-j*.33,-2.085,.955,.085,.08,ZINC,"steel")
	roof(1.97,1.97,2.65,1.156)
	lot.poster(local(-.32,1.055,1.985),1.,.76,yaw)
	return local(.185,0,.25)
