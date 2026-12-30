extends "res://archive/forecourts/site.gd"

# The farm co-op sells viable seed to the shift crews. The ironworker's
# greenhouse is deep enough for a second crop under the centre truss.
const SOIL := "473324"
const RUST := "9a4028"
const TAN := "eddeaa"
const PINE := "3a5647"
const Y := -16.92


func schedule() -> void:
	position = Vector3(80,Y-get_parent().position.y,102)
	rotation_degrees.y = -90
	stream.steps.append(house)
	stream.steps.append(rows)
	stream.steps.append(harvest)
	stream.steps.append(turnoff)


func house() -> void:
	dust(Vector3(0,2.35,0),Vector3(16.4,5.6,22.5),.026)
	# The centre uprights extend 1.25 m below the wall sills. Bury just the
	# footings in a bearing slab, keeping all four original doors operable.
	slab(Vector3(0,-.68,0),Vector3(16.3,1.36,22.8),"8f8168")
	item("glasshouse",0,-1.25,0)
	for x in [-5.,5.]:
		ramp(x,0,11.4,2.65,3.6,.56)
		trim(Vector3(x,.008,9.33),Vector3(1.33,.012,.16),TAN)
	# The louvred fascia sits above the check-in window, between the doors.
	for x in [-2.92,2.92]:
		slab(Vector3(x,1.98,10.46),Vector3(.14,3.96,.16),PINE,true,"enamel")
	trim(Vector3(0,3.2,10.49),Vector3(6.48,1.48,.18),RUST)
	for h in [2.54,3.87]:
		trim(Vector3(0,h,10.61),Vector3(6.47,.055,.08),TAN)
	lettering("B L A C K L A N D",Vector3(0,3.43,10.607),.51,TAN)
	lettering("S E E D    E X C H A N G E",Vector3(0,2.91,10.607),.233,TAN)
	slab(Vector3(0,1.05,10.91),Vector3(4.25,.14,.89),PINE,true,"enamel")
	for x in [-1.91,1.91]:
		slab(Vector3(x,.51,11.21),Vector3(.099,1.02,.09),PINE,true,"enamel")
	item("box",1.35,1.12,10.95,-3,false)
	item("papers",-.19,1.122,10.89,8,false)
	item("mug",-.89,1.12,10.91,40,false)


func planter(x: float, z: float, width: float, length: float) -> void:
	slab(Vector3(x,.16,z),Vector3(width,.32,length),SOIL)
	for side in [-1.,1.]:
		slab(Vector3(x+side*width*.5,.21,z),Vector3(.086,.42,length+.18),"936748")
		slab(Vector3(x,.21,z+side*length*.5),Vector3(width,.42,.089),"a57950")


func rows() -> void:
	# Keep two long through paths at x = +/-5, plus a cross aisle under the ridge.
	for z in [-4.7,4.7]:
		for x in [-1.81,1.81]:
			planter(x,z,2.,6.62)
	for i in 6:
		var z := 2.05+i*1.06
		item("tato",-2.21,.29,z,i*41,false)
		item("trellis",-1.37,.29,z+.24,i*83,false)
	for z in [2.98,6.42]:
		item("orchard",1.82,.29,z,8*z,false)
	for i in 3:
		item("grain",-1.8,.306,-2.53-i*2.06,14*i,false)
		item("gourd",1.73,.292,-2.42-i*2.07,32*i,false)
	for x in [-1.81,1.81]:
		for z in [-1.35,1.35]:
			var dir := signf(z)
			var crop := ("GRAIN" if x<0 else "GOURD") if z<0 else ("TATO" if x<0 else "FRUIT")
			trim(Vector3(x,.565,z+.07*dir),Vector3(.11,.58,.12),PINE,"enamel")
			trim(Vector3(x,.77,z),Vector3(1.13,.39,.11),PINE)
			lettering(crop,Vector3(x,.77,z-dir*.074),.183,TAN,180 if dir>0 else 0)
	# Crates mark the harvest that made it as far as dispatch.
	for i in 3:
		item("feed",-7.01+i*.5,0,9.37,11-i*11)
	item("case",-6.73,0,7.77)
	item("loose",6.77,0,-8.14,9)
	item("station",6.76,0,-3.99,-90)
	item("spade",6.74,.872,-4.36,88,false)
	item("feed",6.78,.872,-2.96,-72,false)
	item("box",6.82,0,-1.67,17)
	item("grain",-6.65,-.035,-6.83,13,false)
	item("grain",-6.65,-.035,-4.89,-12,false)
	for z in [-5.,5.]:
		trim(Vector3(0,3.52,z),Vector3(.075,2.38,.075),PINE,"enamel")
		fixture(Vector3(0,2.33,z),"ffe2a5")


func harvest() -> void:
	# Park the farm implements on the service strip south of the glass.
	slab(Vector3(11.34,-.56,0),Vector3(6.38,1.12,18.22),"94795a")
	item("tractor",11.44,0,5.61,6)
	item("tiller",11.13,0,2.84,6)
	item("grain",10.13,-.04,-6.89,45,false)
	item("orchard",12.44,-.02,-6.33,-13)
	for j in 9:
		item("wire",14.32,0,-7.93+j*1.732,90)
	item("splitrail",12.05,0,-8.62,4)
	item("feed",8.75,0,7.98,-21)
	item("feed",9.26,0,8.08,7)
	item("tractor2",11.48,0,-2.36,-164)


func turnoff() -> void:
	var lane = preload("res://archive/forecourts/pavement.gd").new(self,"wattz")
	lane.paint([[35.2,107.3],[48,104],[54,99],[55,91],[68.6,91],[68.6,113],
		[52,113],[37.5,117.2]],"948063")
	for z in [93.,97.,101.,105.,109.]:
		lane.rect(59.9,z,5.01,.102,"cfb571")
	lane.publish()
	# Northbound drivers see the faded seed board before reaching the turn.
	var foot: Vector3 = to_local(stream.location("wattz",[40.,0,105.6]))
	for z in [-1.62,1.62]:
		slab(foot+Vector3(0,1.38,z),Vector3(.14,3.84,.14),PINE,true,"enamel")
	trim(foot+Vector3(0,2.34,0),Vector3(.22,1.61,4.05),RUST)
	lettering("S E E D",foot+Vector3(.13,2.56,0),.57,TAN,90)
	lettering("BLACKLAND   /   40 M",foot+Vector3(.13,1.96,0),.201,TAN,90)
	for at in [[53,98],[55,90],[62,90],[67,93],[76,93],[83,92.9],[92,98],
			[88,111],[79,117],[75,117],[68,115],[58,113.5],[48,115]]:
		brush("wattz",at[0],at[1],.75)
