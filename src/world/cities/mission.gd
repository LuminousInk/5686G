extends RefCounted

# The portal and lantern follow San José's surviving baroque front. The later
# repairs use galvanized patches, a fire-watch access ladder and rose banners.
const LIME := "c8a677"
const CHALK := "f0d3a4"
const UMBER := "775038"
const ASH := "171817"
const RED := "911d20"
const COPPER := "53867a"
const IRON := "423731"
const OAK := "582c1a"
var k


func build(kit, kind: String, size: Vector3) -> void:
	k = kit
	match kind:
		"mission_facade": chapel()
		"cloister": arcade(size)
		"bell_tower": belfry()
		"tower_americas": observation()


func box(x: float, y: float, z: float, w: float, h: float, d: float, color: String, angle := 0.) -> void:
	k.place("stone", Vector3(x,y,z), Vector3(w,h,d), color, Basis(Vector3.BACK,angle))


func roundel(p: Vector3, width: float, depth: float, color: String, axis := Basis.IDENTITY) -> void:
	k.place("drum",p,Vector3(width,depth,width),color,axis)


func dome(p: Vector3, diameter: float, height: float, color: String) -> void:
	k.place("calotte",p,Vector3(diameter,height,diameter),color)


func cross(p: Vector3, s: float) -> void:
	k.place("stone",p,Vector3(.18,2.55,.18)*s,IRON)
	k.place("stone",p+Vector3.UP*.42*s,Vector3(1.55,.18,.18)*s,IRON)
	roundel(p+Vector3.UP*.42*s,.78*s,.14*s,UMBER,Basis(Vector3.RIGHT,PI*.5))


func rose(p: Vector3, axis: Basis, s: float) -> void:
	for j in 7:
		var turn := axis*Basis(Vector3.BACK,j*TAU/7.)
		roundel(p+turn*Vector3.UP*.32*s,.41*s,.04,CHALK,turn*Basis(Vector3.RIGHT,PI*.5))
	roundel(p+axis*Vector3.BACK*.035,.51*s,.052,UMBER,axis*Basis(Vector3.RIGHT,PI*.5))
	roundel(p+axis*Vector3.BACK*.066,.24*s,.033,CHALK,axis*Basis(Vector3.RIGHT,PI*.5))


func voussoirs(base: Vector3, radius: float, axis: Basis, depth: float, count: int) -> void:
	for i in count:
		var turn := axis*Basis(Vector3.BACK,PI*((i+.5)/count-.5))
		var key := i==count/2
		var dims := Vector3((radius+.07)*PI/count,.47 if key else .28,depth+(.13 if key else 0.))
		k.place("stone",base+turn*Vector3.UP*radius,dims,CHALK if key or i%4 else LIME,turn)


func solid(p: Vector3, size: Vector3) -> void:
	k.boxes.append([p,size])


func chapel() -> void:
	# Extend to meet the independently anchored campanile at x=11.
	box(0,4.55,0,8,14.9,10,LIME)
	box(6,3.9,-.8,4,13.8,8.3,UMBER)
	solid(Vector3(6,4,-.8),Vector3(4,13.6,8.3))
	for s in [-1,1]:
		box(3.73*s,4.66,4.55,.89,15,1.62,UMBER)
		for y in [.52,6.43,11.61,12.07]:
			box(3.73*s,y,4.55,1.21,.33,1.88,CHALK)
		roundel(Vector3(3.73*s,12.57,4.55),.54,.95,LIME)
		roundel(Vector3(3.73*s,13.05,4.55),.78,.22,UMBER)
	for y in [5.45,5.74,11.65,12.]:
		box(0,y,5.1,5.96,.23,.95,CHALK if y>5.5 else UMBER)
	box(0,12.3,4.63,3.36,.74,1.54,LIME)
	box(0,12.79,4.63,3.63,.25,1.73,CHALK)
	cross(Vector3(0,14.,4.61),1.)
	# Dome set behind the ornate portal.
	roundel(Vector3(0,12.91,-1.25),7.72,2.22,UMBER)
	for i in 12:
		var a := Basis(Vector3.UP,i*TAU/12.)
		k.place("stone",Vector3(0,12.95,-1.25)+a*Vector3.BACK*3.82,Vector3(.59,1.34,.15),ASH,a)
	roundel(Vector3(0,14.05,-1.25),8.23,.36,CHALK)
	dome(Vector3(0,14.19,-1.25),7.94,3.97,LIME)
	roundel(Vector3(0,18.52,-1.25),1.26,1.4,UMBER)
	roundel(Vector3(0,19.26,-1.25),1.63,.35,CHALK)
	cross(Vector3(0,20.05,-1.25),.64)
	# Sculpted limestone surround, foliated columns and recessed paneled doors.
	for y in [3.2,8.21]:
		var r := 1.49 if y<4 else 1.03
		roundel(Vector3(0,y,5.04),2*r,.16,ASH,Basis(Vector3.RIGHT,PI*.5))
		box(0,y-1.72,5.06,r*2,3.44,.14,ASH)
		voussoirs(Vector3(0,y,5.22),r,Basis.IDENTITY,.48,15)
		for s in [-1,1]:
			var x: float = s*(r+.45)
			roundel(Vector3(x,y-1.6,5.24),.55,4.1,CHALK)
			for t in [-3.04,-2.7,-1.,.12,.45]:
				roundel(Vector3(x,y+t,5.24),.82,.2,UMBER if t==.12 else LIME)
			box(x,y+1.25,5.22,.32,1.37,.45,CHALK,s*.43)
			box(x*.77,y+1.86,5.23,.29,.92,.47,LIME,s*1.06)
	for s in [-1,1]:
		box(s*.68,1.68,5.17,1.31,3.29,.1,OAK)
		for j in 4:
			box(s*.68,.42+j*.79,5.25,1.07,.64,.084,UMBER)
			box(s*.68,.42+j*.79,5.31,.88,.48,.062,OAK)
		box(s*.27,1.16,5.42,.12,.49,.18,IRON)
	for j in range(-2,3):
		box(j*.34,7.54,5.18,.068,2.61,.1,LIME)
	for y in [6.65,7.55,8.45]:
		box(0,y,5.22,1.9,.08,.12,CHALK)
	rose(Vector3(0,10.42,5.35),Basis.IDENTITY,1.62)
	for s in [-1,1]:
		box(s*2.93,6.35,5.51,.96,6.91,.1,RED)
		box(s*2.93,9.85,5.28,1.42,.11,.74,IRON)
		rose(Vector3(s*2.93,8.55,5.62),Basis.IDENTITY,.75)
		for i in 4:
			box(s*2.93+(i-1.5)*.24,2.89,5.51,.23,.24+(i%3)*.43,.094,RED)
	# Exposed patches on the connecting wall.
	for j in 7:
		for i in range(j%3,4):
			box(4.48+i*.91,7.18+j*.46,3.36,.88,.44,.12,CHALK if (i+j)%3 else LIME)
	box(6.1,10.78,-.74,4.12,.35,8.59,LIME)


func belfry() -> void:
	box(0,5.95,0,6,18.1,6,LIME)
	for y in [.6,1.,12.54,13.96,14.56,14.95,20.47,21.]:
		box(0,y,0,6.63,.35,6.63,CHALK if y>14 else UMBER)
	# Open windswept lantern. Each corner pilaster serves two archways.
	for i in 4:
		var a := Basis(Vector3.UP,i*PI*.5)
		k.place("stone",a*Vector3(2.07,17.74,2.07),Vector3(1.91,5.3,1.91),LIME,a)
		k.place("stone",a*Vector3(2.72,17.64,2.72),Vector3(.94,5.36,.94),CHALK,a)
		k.place("stone",a*Vector3(0,19.92,2.11),Vector3(2.62,1.,1.85),LIME,a)
		voussoirs(a*Vector3(0,18.32,2.32),1.25,a,1.67,9)
		k.place("stone",a*Vector3(2.76,21.53,2.76),Vector3(.64,1.02,.64),UMBER,a)
		roundel(a*Vector3(2.76,22.13,2.76),.88,.39,CHALK)
	dome(Vector3.UP*21.,5.99,2.2,LIME)
	cross(Vector3.UP*24.26,.99)
	box(0,18.79,0,4.33,.39,.36,IRON)
	for r in [[.28,18.25,1.14],[1.21,17.42,1.14],[1.47,16.83,.39],[1.82,16.61,.19],[.23,16.33,.47]]:
		roundel(Vector3.UP*r[1],r[0],r[2],COPPER)
	for i in 2:
		box(1.59+i*.83,9.55,3.16,.09,13,.11,IRON)
	for i in 24:
		if i!=13 and i!=12:
			box(2,3.39+i*.53,3.19,.83,.095,.1,IRON)
	for s in [-1,1]:
		box(s*2.84,6.22,2.83,.74,15.72,.74,UMBER)
		box(s*2.84,13.5,2.83,1.,.35,1.,LIME)
	box(-.53,10.84,3.05,2.08,6.41,.13,RED)
	rose(Vector3(-.53,12.37,3.16),Basis.IDENTITY,1.58)


func arcade(size: Vector3) -> void:
	k.place("stone",Vector3.UP*2.,size+Vector3.UP*3.,UMBER)
	for side in [-1,1]:
		var a := Basis(Vector3.UP,side*PI*.5)
		for j in 7:
			var p := Vector3(3.54*side,3.06,j*5-15)
			roundel(p,3.94,.14,ASH,a*Basis(Vector3.RIGHT,PI*.5))
			k.place("stone",p-Vector3.UP*2.23,Vector3(3.94,4.47,.152),ASH,a)
			voussoirs(p,2.03,a,.68,11)
			if j in [0,3,5]:
				k.place("stone",p-Vector3.UP*.97+a*Vector3.BACK*.14,Vector3(3.86,.28,.14),OAK,a*Basis(Vector3.BACK,.36*side))
			elif j in [1,4]:
				k.place("stone",p+a*Vector3.BACK*.19,Vector3(.91,3.14,.12),RED,a)
				rose(p+a*Vector3.BACK*.29,a,.69)
		for j in 8:
			box(3.57*side,1.09,j*5-17.5,.72,4.96,.81,LIME)
			box(3.57*side,3.,j*5-17.5,.98,.37,1.11,CHALK)
	for y in [5.55,6.97]:
		box(0,y,0,7.75,.33,36.39,LIME)
	for i in 9:
		if i!=3 and i!=4:
			box(0,7.37,i*4-16,7.2,.7,3.94,LIME)


func observation() -> void:
	# Revolving restaurant on a fluted core with a sheared aluminum fascia.
	var lean := Basis(Vector3.BACK,.027)
	roundel(lean*Vector3.UP*26.,8.74,57.,UMBER,lean)
	for i in 24:
		var a := lean*Basis(Vector3.UP,i*TAU/24.)
		k.place("stone",a*Vector3(0,26.,4.22),Vector3(.48,56.,.69),LIME,a)
		if i in [1,2,3,17]: continue
		k.place("stone",a*Vector3(0,57.,9.32),Vector3(2.51,3.84,.55),ASH,a)
		k.place("stone",a*Vector3(0,60.65,9.68),Vector3(2.64,2.29,.96),CHALK,a)
		k.place("stone",a*Vector3(0,57.,9.71),Vector3(.17,4.48,.22),IRON,a)
		if i%5==0:
			k.place("lamp",a*Vector3(.61,57.71,9.62),Vector3(.92,.46,.11),"ffc17a",a)
	roundel(lean*Vector3.UP*56.5,12.7,9.,IRON,lean)
	for y in [53.,54.63,59.4,62.]:
		roundel(lean*Vector3.UP*y,20.84,.54,LIME,lean)
	for i in 8:
		roundel(lean*Vector3.UP*(49.+i*.47),9.+i*1.48,.54,UMBER,lean)
	roundel(lean*Vector3.UP*64.,1.61,4.,IRON,lean)
	roundel(lean*Vector3.UP*69.,.44,10.,RED,lean)
	preload("res://world/cities/river_tower.gd").new().build(k)
