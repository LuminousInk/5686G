extends "res://interiors/plant_batch.gd"

# Pure CPU data, generated on a worker once for each distinct fallback.
const STEEL := Color("453f38")
const RUST := Color("93492b")
const VERMILION := Color("b32b1e")
const CREAM := Color("e1ccb0")
const AQUA := Color("51958e")
const GLASS := Color("26383b")

func prepare() -> void:
	for bay in 5:
		var height: float = [18.,15.,19.,13.,10.][bay]
		building(bay,height)
		if bay==0:
			water_tower(height)
		elif bay==1:
			surge_tanks(height)
		else:
			stack(height,24+bay*2,1.7)
		save("refinery_tower_%02d" % (bay*2), Vector3(15.9,height+3,11.6),-3)
	for index in range(11,14):
		stack(-1.,43+4*(index%3),2.15)
		save("flare_stack_%02d" % index)
	gantry()
	save("catwalk")
	tank()
	save("oil_tank",Vector3(5.65,6.2,5.65),-.9)
	pump()
	save("pumpjack_rusted")
	beam()
	save("pump_beam")


func building(bay: int,h: float) -> void:
	piece("Masonry",Vector3(0,h*.5-1.5,0),Vector3(15.9,h+3,11.6),Color(1.28,.89,.76))
	block(0,h,0,16.2,.58,11.95,STEEL)
	for y in [3.6,8.3,13.,17.7]:
		if y+1.2>h:
			break
		for i in 7:
			var x := (i-3)*2.1
			block(x,y,5.84,1.6,2.33,.1,GLASS if (i+bay)%6 else Color("bb7642"))
			block(x,y-.18,5.93,1.66,.1,.14,STEEL)
			block(x,y,5.94,.1,2.3,.14,STEEL)
		block(0,y-1.23,5.96,15.9,.2,.4,CREAM)
		for side in [-1,1]:
			for i in 4:
				block(side*8.,y,(i-1.5)*2.45,.16,2.33,1.84,GLASS)
	for x in [-7.7,7.7]:
		block(x,h*.5,5.96,.34,h,.37,RUST)
	block(0,1.61,5.88,3.3,3.2,.2,STEEL)
	if bay==0:
		for i in 3:
			var z := -3.5+i*3.46
			var r := 1.18
			drum(9.45,h*.5,z,.62,h+4.,AQUA)
			for y in [1.,5.,11.,16.]:
				drum(9.45,y,z,.74,.24,STEEL)
			var last := Vector3(9.45,h+2,z)
			for j in range(1,7):
				var angle := j*PI/12.
				var p := Vector3(9.45-r+r*cos(angle),h+2+r*sin(angle),z)
				span(last,p,1.25,AQUA,"Pipe")
				last = p
			span(last,Vector3(3.,h+2+r,z),1.25,AQUA,"Pipe")


func water_tower(h: float) -> void:
	var y := h+12.
	drum(0,y+4.2,0,5.,8.,Color("796c56"))
	piece("Dome",Vector3(0,y+8.1,0),Vector3(10.3,3.2,10.3),STEEL)
	drum(0,y+1.5,0,6.45,.35,STEEL)
	for belt in [0.,2.2,4.2,6.2,8.]:
		drum(0,y+belt,0,5.15,.22,RUST)
	for i in 8:
		var ax := Vector3.BACK.rotated(Vector3.UP,TAU*i/8.)
		var bx := Vector3.BACK.rotated(Vector3.UP,TAU*(i+1)/8.)
		var base := ax*5.1+Vector3.UP*h
		var top := ax*4.35+Vector3.UP*y
		var next := bx*4.35+Vector3.UP*y
		var other := bx*5.1+Vector3.UP*h
		span(base,top,.39,STEEL)
		span(base,next,.23,RUST)
		span(top,other,.23,RUST)
		span(top,next,.55,STEEL)
		span(base.lerp(top,.5),other.lerp(next,.5),.25,STEEL)
	for i in 24:
		var a := Vector3.BACK.rotated(Vector3.UP,TAU*i/24.)*6.34+Vector3.UP*(y+2.7)
		var b := Vector3.BACK.rotated(Vector3.UP,TAU*(i+1)/24.)*6.34+Vector3.UP*(y+2.7)
		span(a,a-Vector3.UP*1.1,.1,VERMILION)
		span(a,b,.12,VERMILION)
	for yaw in [.48,PI+.48]:
		var axes := Basis(Vector3.UP,yaw)
		var at := Vector3.UP*(y+3.66)+axes.z*6.45
		signs.append(Transform3D(axes,at+axes.z*.15))
		piece("Beam",at,Vector3(14.6,3.05,.2),STEEL,axes)


func stack(base: float,h: float,r: float) -> void:
	drum(0,base+h*.25,0,r,h*.5,RUST)
	for i in 7:
		var y := base+h*.5+h*(i+.5)/14.
		drum(0,y,0,r*.88,h/14.,VERMILION if i%2==0 else CREAM)
	for ratio in [.14,.47,.94]:
		drum(0,base+h*ratio,0,r*1.37,.3,STEEL)
	drum(0,base+h,0,r*.91,.38,STEEL)
	block(r,base+h*.5,0,.25,h,.41,STEEL)


func surge_tanks(y: float) -> void:
	for x in [-3.7,3.7]:
		drum(x,y+1.,0,2.2,2.,STEEL)
		piece("Dome",Vector3(x,y+4,0),Vector3.ONE*6.65,VERMILION)
		drum(x,y+4.,0,3.37,.25,RUST)
		drum(x,y+7.4,0,.64,.7,STEEL)


func gantry() -> void:
	block(0,.5,0,73.,1.,4.,STEEL)
	for side in [-1,1]:
		var z: float = side*1.8
		for x in range(-36,37,6):
			block(x,2.58,z,.25,3.15,.25,VERMILION)
			if x<36:
				span(Vector3(x,1,z),Vector3(x+3,4,z),.18,VERMILION)
				span(Vector3(x+3,4,z),Vector3(x+6,1,z),.18,VERMILION)
			if x%12==0:
				block(x,-5.5,z,.34,12.,.34,STEEL)
		for y in [1.,4.]:
			block(0,y,z,73.,.3,.3,VERMILION)
	for z in [-1.,0.,1.]:
		span(Vector3(-36,4.6,z),Vector3(36,4.6,z),.8,AQUA,"Pipe")


func tank() -> void:
	drum(0,2.2,0,3.,6.4,Color("938568"))
	for y in [.05,2.5,5.37]:
		drum(0,y,0,3.08,.18,STEEL)
	piece("Dome",Vector3(0,5.4,0),Vector3(6.,2.7,6.),RUST)
	drum(0,6.85,0,.53,.47,STEEL)


func pump() -> void:
	for side in [-1,1]:
		span(Vector3(side*1.95,-1.,0),Vector3(0,6.4,0),.38,STEEL)
	block(0,2.,0,2.3,.31,.41,RUST)
	block(0,.4,0,4.8,.65,2.1,STEEL)


func beam() -> void:
	block(0,.5,0,10.,.65,.88,RUST)
	block(-4.9,-.4,0,1.35,2.9,1.25,VERMILION)
	block(4.45,.2,0,1.9,1.7,1.5,STEEL)
	drum(-4.92,-4.,0,.105,6.7,STEEL)
