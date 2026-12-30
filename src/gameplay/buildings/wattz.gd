extends RefCounted

# Wattz Consumer Electronics: a showroom that learned to weld. Teal panels, cream lines, yellow lifting gear, glass.

static func robot_works(k: BuildWorks, t: int) -> void:
	k.pad(10.7,7.0,.1,0,-.1)
	k.push(0,.1,0)
	cell(k,-3.1,-1.7,4.2,true)
	machine(k,-3.6,-1.8,.35)
	k.table(-2.0,-2.2,1.2,.6,"steel",0,.9)
	# Line out of the front of the cell, parts riding on it.
	k.conveyor(Vector3(-5.1,.72,.95),Vector3(-.9,.72,.95),.8)
	part_row(k,-4.7,.95,5,.78)
	k.sign_board(-3.1,2.95,.2,3.8,.75,"WATTZ ROBOT WORKS",true)
	k.crate(-.35,-2.6,.8,0,6,"teal")
	k.crate(-.4,-2.65,.55,.8,-9,"steel")
	if k.since(2):
		cell(k,1.4,-1.7,4.2,false)
		machine(k,.7,-1.7,.5)
		machine(k,2.2,-1.9,1.0)
		k.conveyor(Vector3(-.55,.72,.95),Vector3(2.9,.72,.95),.8)
		part_row(k,-.2,.95,4,.78)
		k.gantry(-3.0,2.35,4.2,3.25,"trim",1.3)
		k.push(-2.5,.35,2.35)
		machine(k,0,0,1.0)
		k.pop()
		# Charging row.
		for i in 3:
			k.box("main",.7+i*.8,0,2.75,.55,1.5,.35)
			k.box("trim",.7+i*.8,1.5,2.75,.6,.08,.4)
			k.box("screen",.7+i*.8,1.05,2.94,.3,.18,.02)
			k.wire(Vector3(.7+i*.8,.7,2.95),Vector3(.95+i*.8,.05,3.2),.1,.025,"rubber")
			k.solid(.7+i*.8,0,2.75,.6,1.5,.4)
	if k.since(3):
		# Control booth on its plinth, glass all round.
		k.push(4.55,0,-1.6)
		k.box("white",0,0,0,1.6,1.5,2.6)
		k.box("trim",0,1.2,1.31,1.6,.12,.03)
		k.solid(0,0,0,1.6,3.5,2.6)
		k.box("main",0,1.5,0,1.8,.1,2.9)
		for x: float in [-.8,.8]:
			for z: float in [-1.3,0,1.3]:
				k.box("main",x,1.6,z,.07,1.5,.07)
		k.leaf("glass",[Vector3(-.8,1.6,1.3),Vector3(.8,1.6,1.3),Vector3(.8,3.1,1.3),Vector3(-.8,3.1,1.3)])
		k.leaf("glass",[Vector3(-.8,1.6,-1.3),Vector3(-.8,1.6,1.3),Vector3(-.8,3.1,1.3),Vector3(-.8,3.1,-1.3)])
		k.leaf("glass",[Vector3(.8,1.6,1.3),Vector3(.8,1.6,-1.3),Vector3(.8,3.1,-1.3),Vector3(.8,3.1,1.3)])
		k.box("main",0,3.1,0,2.1,.14,3.2)
		k.box("trim",0,3.24,0,2.1,.05,3.2)
		k.box("steel",0,1.6,.7,1.2,.75,.5)
		k.box("screen",-.25,2.38,.7,.4,.3,.04,0,-15)
		k.box("ember",.3,2.36,.75,.3,.06,.1)
		k.light(0,2.8,0,"ffe9b8",1.1,5)
		k.mark(0,.72,1.32,1.1)
		k.pop()
		# The big crane carries finished machines.
		k.gantry(2.35,1.95,5.0,4.35,"trim",1.55)
		k.push(2.95,1.05,1.95)
		machine(k,0,0,1.0)
		k.pop()
		for i in 8:
			k.box("yellow" if i%2 else "dark",.2+i*.6,.0,3.3,.58,.02,.12)
	k.pop()


# One bright cell: panelled back and sides, a glass front, a strip light.
static func cell(k: BuildWorks, x: float, z: float, w: float, first: bool) -> void:
	k.push(x,0,z)
	for row in [[0,-1.65,180,w],[-w*.5,0,-90,3.3],[w*.5,0,90,3.3]]:
		k.push(row[0],0,row[1],row[2])
		var count := roundi(row[3]/1.05)
		for i in count:
			k.box("main",-row[3]*.5+row[3]*(i+.5)/count,.12,0,row[3]/count-.02,2.1,.06)
			k.box("white",-row[3]*.5+row[3]*(i+.5)/count,2.24,0,row[3]/count-.02,.42,.06)
		k.box("trim",0,2.2,.035,row[3],.05,.03)
		k.box("dark",0,0,0,row[3],.12,.09)
		k.stop(row[3],2.7,[],.1)
		k.pop()
	# Doorway at the right, glass for the rest.
	for px: float in [-w*.5,-w*.17,w*.17,w*.5]:
		k.box("white",px,0,1.65,.08,2.7,.1)
	for i in 2:
		var a := -w*.5+w*.333*i
		k.leaf("glass",[Vector3(a,.5,1.65),Vector3(a+w*.333,.5,1.65),Vector3(a+w*.333,2.35,1.65),Vector3(a,2.35,1.65)])
		k.box("main",a+w*.166,0,1.65,w*.333-.08,.5,.07)
	k.solid(-w*.166,0,1.65,w*.666,2.6,.1)
	k.box("main",0,2.35,1.66,w,.36,.1)
	k.box("trim",0,2.35,1.72,w,.05,.03)
	k.box("steel",0,2.7,.05,w+.35,.1,3.8)
	k.solid(0,2.7,.05,w+.35,.1,3.8)
	k.box("white",0,2.68,1.93,w+.35,.16,.06)
	k.box("cold",0,2.6,.2,w*.7,.05,.14)
	k.light(0,2.2,.3,"e6f2ff",1.6,6)
	k.vent(-w*.3 if first else w*.3,2.8,-.9)
	k.shelves(w*.28,-1.35,1.4,0,4,"steel",0,["main","trim","steel","dark","white"])
	k.pop()


# A service machine in some state of undress: 0 is a frame, 1 is ready to work.
static func machine(k: BuildWorks, x: float, z: float, done: float) -> void:
	k.push(x,0,z)
	k.rod("dark",0,0,0,.34,.14,-1,14)
	for i in 3:
		var a := TAU*i/3
		k.beam("steel",Vector3(cos(a)*.1,.55,sin(a)*.1),Vector3(cos(a)*.38,.1,sin(a)*.38),.07)
	k.rod("steel",0,.45,0,.1,.35)
	if done>.4:
		k.rod("main",0,.75,0,.3,.55,.36,14)
		k.rod("trim",0,1.02,0,.352,.07,-1,14)
	else:
		k.rod("iron",0,.75,0,.08,.55)
		for i in 3:
			k.rod("steel",0,.82+i*.17,0,.25,.03,-1,12)
	for s: float in [-1.0,1.0]:
		k.tube("steel",Vector3(s*.34,1.2,0),Vector3(s*.58,.95,.12),.05,-1,7)
		if done>.4 or s<0:
			k.tube("steel",Vector3(s*.58,.95,.12),Vector3(s*.52,.72,.42),.045,-1,7)
			k.box("trim",s*.52,.66,.46,.13,.12,.16)
	if done>.7:
		k.ball("white",Vector3(0,1.5,0),Vector3(.52,.46,.52),0,8,14)
		k.tube("dark",Vector3(0,1.5,.2),Vector3(0,1.5,.3),.11,-1,12)
		k.ball("glow",Vector3(0,1.5,.29),Vector3(.13,.13,.06),0,5,8)
		k.rod("trim",.14,1.7,0,.012,.3)
	k.solid(0,0,0,.7,1.5,.7)
	k.pop()


static func part_row(k: BuildWorks, x: float, z: float, count: int, y: float) -> void:
	for i in count:
		var at := x+i*.8
		match i%4:
			0: k.ball("white",Vector3(at,y+.2,z),Vector3(.46,.42,.46),0,7,12)
			1: k.rod("main",at,y,z,.24,.42,.29,12)
			2:
				k.box("dark",at,y,z,.4,.12,.3)
				k.tube("steel",Vector3(at-.2,y+.17,z),Vector3(at+.25,y+.17,z),.05,-1,7)
			3: k.box("trim",at,y,z,.3,.24,.3,20)
