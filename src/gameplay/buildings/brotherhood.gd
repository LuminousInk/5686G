extends RefCounted

# Texas Brotherhood: poured concrete, bolted steel, everything square, numbered and lit cold.

static func power_armour_works(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.1,0,-.1)
	k.push(0,.1,-1.4)
	# The bunker. Battered buttresses, a wide work opening, a slab roof.
	k.room("masonry","slab",7.6,4.2,3.1,[[-1.7,0,1.7,2.6],[-3.3,1.5,-2.3,2.0],[2.3,1.5,3.3,2.0]],[[-.5,1.7,.5,2.1]])
	k.box("slab",0,3.1,0,8.2,.28,4.8)
	k.solid(0,3.1,0,8.2,.28,4.8)
	k.box("main",0,2.72,2.3,8.2,.36,.12)
	for x: float in [-3.75,-2.0,2.0,3.75]:
		k.box("slab",x,0,2.35,.42,3.1,.4,0,-5)
		k.solid(x,0,2.35,.42,3.1,.4)
	k.words("trim","POWER ARMOUR",0,2.9,2.38,.27)
	k.box("cold",0,2.5,2.05,2.8,.05,.09)
	# Riveted door cheeks.
	for x: float in [-1.7,1.7]:
		k.box("main",x,0,2.16,.22,2.62,.12)
		for i in 9:
			k.tube("zinc",Vector3(x,.2+i*.28,2.21),Vector3(x,.2+i*.28,2.25),.028,-1,6)
	# One gantry, with a frame in it.
	bay(k,-.0,-.55)
	k.shelves(-2.9,-1.75,1.5,0,4,"steel",0,["trim","main","dark","steel"])
	k.table(2.7,-1.4,1.7,.8,"steel",0,.9)
	k.box("dark",2.4,.94,-1.4,.45,.35,.3)
	k.box("screen",2.4,1.02,-1.24,.36,.22,.02)
	k.suit(2.9,.94,-1.4,"trim",1) if t==1 else k.box("trim",3.1,.94,-1.4,.4,.18,.3)
	k.lamp(-2.2,2.65,0,"cold",1.5,6)
	k.lamp(2.2,2.65,0,"cold",1.5,6)
	k.box("cold",0,2.9,-.2,3.2,.06,.14)
	k.pop()
	k.crate(-4.8,1.7,.8,.1,6,"main")
	k.crate(-4.75,1.65,.55,.9,20,"steel")
	if t==1:
		k.sign_board(4.55,.1,1.6,.9,1.3,"",true)
	if k.since(2):
		# A second gantry stands outside, under the overhead rail.
		k.push(0,.1,0)
		k.gantry(0,1.75,8.6,3.55,"steel",1.25)
		bay(k,3.0,1.9)
		k.vessel(-4.65,-.3,.55,2.3,"main",0,"trim")
		k.pipe([Vector3(-4.65,2.5,-.3),Vector3(-4.65,2.9,-.3),Vector3(-4.65,2.9,-1.6),Vector3(-3.6,2.9,-1.6)],.06,"steel")
		k.pipe([Vector3(-4.3,.35,.2),Vector3(-4.0,.35,.9),Vector3(-1.8,.2,1.4)],.045,"rubber")
		k.words("trim","COOLANT",-4.65,1.2,.28,.13)
		k.box("steel",-2.9,0,1.7,1.5,.75,.7)
		k.solid(-2.9,0,1.7,1.5,.8,.7)
		k.box("dark",-2.9,.75,1.7,1.55,.06,.75)
		k.box("trim",-3.1,.81,1.7,.38,.32,.42)
		k.box("steel",-2.4,.81,1.7,.18,.24,.18)
		k.pop()
	if k.since(3):
		k.push(0,.1,-1.4)
		# Upper works and the exhausts.
		k.push(0,3.38,-.3)
		k.room("masonry","slab",5.2,3.0,1.45,[[-1.9,.55,-.9,.95],[.9,.55,1.9,.95]],[])
		k.box("main",0,1.45,0,5.7,.22,3.5)
		for x: float in [-1.4,1.4]:
			k.box("cold",x,.6,1.4,1.0,.3,.03)
		k.pop()
		for x: float in [-3.35,3.35]:
			k.stack_pipe(x,3.38,-1.3,.3,1.75,"steel",false)
			k.box("main",x,3.38,-1.3,.85,.3,.85)
		k.star(0,4.2,1.42,.62)
		# Blast doors, half a hand thick, run back on their rail.
		k.box("dark",0,2.62,2.62,7.2,.14,.12)
		for s: float in [-1.0,1.0]:
			k.push(s*2.62,.04,2.62)
			k.box("main",0,0,0,1.78,2.55,.2)
			for i in 4:
				k.box("trim",0,.1+i*.74,.12,1.7,.1,.05)
			for x: float in [-.8,.8]:
				k.box("trim",x,0,.12,.1,2.55,.05)
			k.beam("yellow",Vector3(-.7,.3,.125),Vector3(.7,2.2,.125),.1,.02)
			k.solid(0,0,0,1.78,2.55,.22)
			k.pop()
		k.mark(-2.62,1.45,2.77,1.05)
		k.words("trim","02",2.62,1.5,2.76,.5)
		k.pop()


# A maintenance frame with a suit hanging in it.
static func bay(k: BuildWorks, x: float, z: float) -> void:
	k.push(x,0,z)
	k.box("dark",0,0,0,1.5,.1,1.2)
	for s: float in [-.68,.68]:
		k.box("yellow",s,.1,-.35,.11,2.3,.14)
		k.beam("yellow",Vector3(s,1.45,-.3),Vector3(s*.65,1.45,.1),.07)
		k.solid(s,0,-.35,.14,2.4,.2)
	k.box("yellow",0,2.3,-.35,1.5,.13,.18)
	k.tube("iron",Vector3(0,2.3,-.3),Vector3(0,1.95,0),.025,-1,5)
	k.suit(0,.1,0,"trim",3)
	k.solid(0,0,0,.9,2,.6)
	k.box("cold",0,2.24,-.24,1.1,.03,.05)
	k.pop()


static func knights_barracks(k: BuildWorks, t: int) -> void:
	# A Quonset hut, end on to the plaza.
	k.pad(4.7,6.2,.1,-2.3,-.75)
	k.push(-2.3,.1,-.75,90)
	k.vault("zinc",5.8,4.4,0,2.75,12,"steel")
	k.pop()
	k.push(-2.3,.1,2.05)
	k.arch_wall("main",4.3,2.7,[[-.55,0,.55,2.05],[-1.6,1.0,-.9,1.6],[.9,1.0,1.6,1.6]])
	k.door(0,1.0,2.0,"steel",85,.03)
	k.window(-1.25,1.0,.7,.6,"steel",2,.03,true)
	k.window(1.25,1.0,.7,.6,"steel",2,.03,true)
	k.sign_board(0,2.13,.08,.72,.48,"",true)
	k.pop()
	k.push(-2.3,.1,-3.6,180)
	k.arch_wall("main",4.3,2.7)
	k.pop()
	for z: float in [-2.7,-.6]:
		k.push(0,.1,0)
		k.bunk(-3.35,z,90)
		k.bunk(-1.25,z,90)
		k.pop()
	k.box("dark",-3.3,.1,1.1,.5,1.7,.5)
	k.solid(-3.3,.1,1.1,.5,1.7,.5)
	k.lamp(-2.3,2.45,-.6,"cold",1.4,6)
	k.bags(-4.0,3.05,1.75,5)
	k.bags(-.75,3.05,1.75,5)
	k.words("trim","KNIGHTS   4TH TEXAS",-2.3,3.1,2.09,.2)
	if t==1:
		k.crate(1.2,-1.0,.8,0,8,"main")
		k.crate(1.3,-1.0,.6,.8,30,"steel")
	if k.since(2):
		# Second wing in block, flat roofed.
		k.pad(4.3,5.2,.1,2.65,-1.2)
		k.push(2.65,.1,-1.2)
		k.room("masonry","slab",4.0,4.8,2.8,[[-1.4,0,-.4,2.1],[.2,1.1,1.6,1.9]],[[-1.4,1.3,-.4,1.8],[.4,1.3,1.4,1.8]])
		k.door(-.9,.95,2.05,"main",80,2.4)
		k.window(.9,1.1,1.4,.8,"steel",3,2.4,true)
		k.box("slab",0,2.8,0,4.5,.22,5.3)
		k.solid(0,2.8,0,4.5,.22,5.3)
		k.box("main",0,2.45,2.56,4.1,.28,.05)
		k.words("trim","ARMOURY",0,2.6,2.58,.2)
		k.bunk(1.35,-1.4,90)
		k.bunk(-1.35,-1.4,90)
		k.shelves(.2,-2.1,1.4,0,4,"steel",0,["main","trim","dark"])
		k.lamp(0,2.35,0,"cold",1.3,6)
		k.pop()
		# Rifles racked by the door.
		k.push(3.7,.1,1.75)
		k.box("main",0,.0,0,1.3,.12,.35)
		k.box("main",0,.85,-.05,1.3,.07,.12)
		for i in 5:
			k.beam("dark",Vector3(-.5+i*.25,.12,.08),Vector3(-.5+i*.25,1.22,-.08),.045)
			k.box("wood",-.5+i*.25,.12,.08,.05,.35,.1)
		k.solid(0,0,0,1.3,1.1,.35)
		k.pop()
	if k.since(3):
		k.push(2.65,3.12,-1.7)
		k.room("tin","main",3.0,3.0,2.1,[[-1.2,1.0,1.2,1.7]],[[-1.1,1.0,1.1,1.7]],[],"","steel")
		k.box("slab",0,2.1,0,3.6,.16,3.6)
		k.solid(0,2.1,0,3.6,.16,3.6)
		k.box("glow",0,1.05,1.3,2.2,.5,.02)
		# Shutters propped out on stays.
		for row in [[0,1.55,0],[1.55,0,90],[-1.55,0,-90]]:
			k.push(row[0],1.75,row[1],row[2],-52)
			k.box("trim",0,-.75,0,2.5,.72,.06)
			for i in 3:
				k.box("main",-.8+i*.8,-.74,.04,.08,.7,.03)
			k.pop()
		k.dish(1.1,2.26,-1.0,.5,30)
		k.stack_pipe(-1.2,2.26,-1.1,.03,2.4,"steel")
		k.pop()
		k.railing(Vector3(.6,3.12,1.35),Vector3(4.75,3.12,1.35),"steel")
		k.railing(Vector3(4.75,3.12,1.35),Vector3(4.75,3.12,-.1),"steel")
		k.ladder(4.95,.1,-2.6,4.0,90,"steel")
		k.star(2.65,4.95,-.1,.28)
