extends RefCounted

# The Boneyard's own: railway sleepers, brown paint, amber gear, red engine-shed brick.

static func salvage_yard(k: BuildWorks, t: int) -> void:
	# Pen of sleepers and pallets, three sorts of junk in it.
	for row in [[-1.6,-3.6,0,6.2],[-4.7,-1.9,90,3.4]]:
		k.push(row[0],0,row[1],row[2])
		for i in roundi(row[3]/1.55)+1:
			k.box("tie",-row[3]*.5+i*1.55*row[3]/(roundi(row[3]/1.55)*1.55),0,-.12,.2,1.5,.2)
		for n in 5:
			k.box("grey" if n%2 else "wood",0,.08+n*.26,0,row[3],.2,.05,0,0,k.roll(-.5,.5))
		k.solid(0,0,0,row[3],1.4,.2)
		k.pop()
	for x: float in [-2.65,-.6]:
		k.push(x,0,-2.6,90)
		k.boards("grey",1.8,.9,[],true)
		k.pop()
	k.heap(-3.7,-2.4,1.7,.95,2.0,26,["rust","dark","oldzinc","iron"])
	k.heap(-1.6,-2.5,1.6,.6,1.7,24,["wood","grey","tie","pale"],"tie")
	k.heap(.45,-2.6,1.5,.7,1.6,20,["rubber","red","teal","zinc"],"rust")
	k.push(-2.0,1.2,-3.42)
	k.sign_board(0,.35,0,3.2,.7,"SALVAGE",true)
	k.pop()
	k.barrel(-4.4,.3,"trim")
	k.barrel(-3.75,.5)
	# A barrow, left where the last load ended.
	k.push(-1.6,0,.3,25)
	k.box("trim",0,.35,0,.6,.3,.9,0,6)
	k.tyre(0,.0,.68,.2,false,90)
	for s: float in [-.24,.24]:
		k.beam("wood",Vector3(s,.4,.4),Vector3(s,.55,-1.0),.045)
		k.beam("iron",Vector3(s,.4,-.2),Vector3(s,0,-.35),.04)
	k.pop()
	if t==1:
		for i in 4:
			k.pallet(2.6,-1.6,i*.13,k.roll(-6,6))
		k.pallet(4.0,-1.4,0,12)
		for i in 9:
			k.beam("tie",Vector3(2.0+(i%3)*.27,.1+(i/3)*.2,.0),Vector3(2.05+(i%3)*.27,.1+(i/3)*.2,2.4),.24,.18)
		k.solid(2.3,0,1.2,.9,.6,2.4)
	if k.since(2):
		# Saw shed.
		k.pad(3.6,4.0,.08,3.1,-1.9,"slab")
		for x: float in [1.45,4.75]:
			k.box("tie",x,0,.0,.2,3.0,.2)
			k.box("tie",x,0,-3.7,.2,2.5,.2)
			k.solid(x,0,0,.2,3,.2)
			k.beam("tie",Vector3(x,2.4,0),Vector3(x+(.6 if x<3 else -.6),2.95,0),.1)
		k.push(3.1,0,-1.85,180)
		k.slope("oldzinc",3.9,4.4,2.45,.6,"rust","tie",false)
		k.pop()
		k.push(3.1,0,-3.78)
		k.tin("oldzinc",3.4,2.45,[],"main")
		k.pop()
		k.table(3.1,-1.7,2.6,.95,"iron",0,.88)
		k.tube("zinc",Vector3(3.1,.95,-1.72),Vector3(3.1,.95,-1.7),.38,-1,24)
		k.box("trim",3.1,1.1,-1.71,.7,.28,.08)
		k.beam("pale",Vector3(1.9,.98,-1.5),Vector3(4.1,.98,-1.5),.12,.3)
		k.ball("straw",Vector3(3.1,.05,-1.0),Vector3(1.4,.5,.9),.1,6,11)
		k.lamp(3.1,2.4,-1.4,"glow",1.4,6)
		k.sign_board(3.1,2.45,.14,2.2,.46,"SAW SHED")
		# Hand crane.
		k.push(.6,0,.7,-35)
		k.box("slab",0,0,0,.9,.25,.9)
		k.box("trim",0,.25,0,.24,3.3,.24)
		k.beam("trim",Vector3(0,3.4,0),Vector3(0,3.4,2.0),.17)
		k.beam("trim",Vector3(0,1.6,0),Vector3(0,3.35,1.5),.12)
		k.tube("iron",Vector3(0,3.35,1.9),Vector3(0,1.4,1.9),.018,-1,5,false)
		k.beam("tie",Vector3(-.9,1.3,1.9),Vector3(.9,1.3,1.9),.22)
		k.tube("iron",Vector3(-.3,1.0,.0),Vector3(.3,1.0,0),.14,-1,10)
		k.solid(0,0,0,.5,3.3,.5)
		k.pop()
	if k.since(3):
		# Two containers with a belt running from one into the other.
		k.push(-3.3,0,2.3)
		k.container("ochre",2.9,[[-1.1,.25,1.1,1.9]],2.3,0,false)
		k.heap(0,0,2.0,.8,1.6,16,["rust","zinc","dark"],"rust")
		k.pop()
		k.push(3.2,0,2.25)
		k.container("main",2.6,[[-.9,.2,.9,1.6]],2.2,0)
		k.heap(0,0,1.8,.7,1.5,14,["zinc","copper","teal"],"rust")
		k.pop()
		k.conveyor(Vector3(-1.5,.7,2.3),Vector3(1.95,2.45,2.3),.75)
		for i in 6:
			var u := i/6.0+.07
			k.push(lerpf(-1.5,1.95,u),lerpf(.7,2.45,u)+.05,2.3,k.roll(0,90),0,0)
			k.box(["rust","zinc","wood","teal"][i%4],0,0,0,k.roll(.2,.45),k.roll(.1,.25),k.roll(.2,.4))
			k.pop()
		k.box("main",2.0,2.2,2.25,.9,1.0,1.2)
		k.box("trim",2.0,3.2,2.25,1.0,.08,1.3)
		k.sign_board(-3.3,2.3,3.4,2.1,.6,"IN",true)
		k.sign_board(3.2,2.2,3.4,1.9,.5,"OUT",true)


static func repair_shop(k: BuildWorks, t: int) -> void:
	# Tool shed.
	k.pad(3.8,4.0,.1,-3.0,-1.9)
	k.push(-3.0,.1,-1.9)
	k.room("boards","main_wood",3.4,3.6,2.5,[[-.6,0,.6,2.1]],[[-.5,1.1,.5,1.8]],[],"tie")
	k.door(0,1.15,2.05,"trim_wood",100,1.82)
	k.slope("oldzinc",3.9,4.2,2.55,.55,"rust","tie")
	k.shelves(-.6,-1.55,1.9,0,4,"wood",0,["iron","trim","rust","dark"])
	k.table(1.05,.2,1.0,1.9,"tie")
	k.box("iron",1.0,.87,-.3,.3,.24,.22)
	k.lamp(0,2.1,0,"glow",1.3,5)
	k.pop()
	k.sign_board(-3.0,2.35,.02,2.9,.52,"ENGINE REPAIRS",false)
	# Welding cart.
	k.push(-.55,0,.7,-20)
	k.box("trim",0,.18,0,.6,.06,.5)
	k.bottle(-.15,0,"red",.24)
	k.bottle(.15,0,"teal",.24)
	for s: float in [-.34,.34]:
		k.tyre(s,.0,-.2,.19,false,90)
	k.beam("trim",Vector3(0,.3,-.28),Vector3(0,1.25,-.42),.05)
	k.wire(Vector3(-.15,1.45,0),Vector3(.7,.05,.5),.25,.02,"rubber")
	k.solid(0,0,0,.6,1.3,.5)
	k.pop()
	k.push(-4.3,0,1.2,90)
	k.box("rust",0,.05,0,.9,.14,.14)
	k.pop()
	if t==1:
		k.sign_board(1.0,.7,-1.0,1.3,.87,"",true)
		k.box("tie",1.0,0,-1.05,.1,.8,.1)
		wheels(k,2.9,-1.4,10)
		k.barrel(1.0,-2.4)
	if k.since(2):
		# Smithy in engine-shed brick.
		k.pad(5.4,4.2,.1,2.1,-1.8,"brick")
		k.push(1.75,.1,-2.1)
		k.room("masonry","brick",4.4,3.2,2.9,[[-1.7,0,1.1,2.35]],[[-.5,1.2,.5,2.0]])
		k.push(0,0,.15)
		k.slope("oldzinc",5.0,3.9,2.95,.7,"zinc","tie")
		k.pop()
		# Forge under its hood.
		k.box("brick",1.35,0,-.8,1.3,.8,1.1)
		k.box("ember",1.35,.8,-.8,.7,.06,.6)
		k.rod("iron",1.35,1.55,-.8,.75,.7,.25,4)
		k.rod("iron",1.35,2.2,-.8,.22,1.2)
		k.solid(1.35,0,-.8,1.3,.9,1.1)
		k.light(1.0,1.3,.0,"ff7a35",2.2,6)
		# Anvil.
		k.rod("tie",-.2,0,.3,.24,.55)
		k.box("iron",-.2,.55,.3,.2,.14,.2)
		k.box("iron",-.2,.69,.3,.55,.13,.18)
		k.tube("iron",Vector3(.05,.76,.3),Vector3(.32,.78,.3),.07,.015,8)
		k.solid(-.2,0,.3,.5,.8,.4)
		k.shelves(-1.2,-1.35,1.4,0,3,"iron",0,["iron","rust","steel"])
		k.pop()
		k.chimney(4.25,-3.25,.8,6.0,"brick")
		k.sign_board(1.45,2.5,-.32,2.1,.5,"SMITHY",true)
	if k.since(3):
		# Erecting bay: travelling gantry with half a boiler under it.
		for z: float in [.35,3.3]:
			for x: float in [.1,4.0] if z>1 else [.1,4.6]:
				k.box("trim",x,0,z,.24,4.7,.24)
				k.box("slab",x,0,z,.55,.16,.55)
				k.solid(x,0,z,.26,4.7,.26)
			for i in 6:
				k.beam("trim",Vector3(.1+i*.7,4.05 if i%2 else 4.65,z),Vector3(.8+i*.7,4.65 if i%2 else 4.05,z),.07)
			for y: float in [4.0,4.62]:
				k.beam("trim",Vector3(-.2,y,z),Vector3(4.75,y,z),.13)
		k.beam("trim",Vector3(2.4,4.85,.1),Vector3(2.4,4.85,3.5),.22,.26)
		k.box("dark",2.4,4.4,1.9,.6,.35,.6)
		for x: float in [1.6,3.2]:
			k.tube("iron",Vector3(2.4,4.4,1.9),Vector3(x,1.95,1.9),.02,-1,5,false)
		# The boiler: lagged half, bare half, tubes showing.
		for x: float in [1.0,3.6]:
			k.box("tie",x,.0,1.9,.3,.5,1.5)
		k.tube("main",Vector3(.6,1.2,1.9),Vector3(2.4,1.2,1.9),.75,-1,22)
		k.tube("rust",Vector3(2.4,1.2,1.9),Vector3(4.0,1.2,1.9),.68,-1,22)
		for i in 5:
			k.tube("trim",Vector3(.7+i*.42,1.2,1.9),Vector3(.76+i*.42,1.2,1.9),.77,-1,22)
		for i in 19:
			var a := i*2.4
			var r := .13*sqrt(i)
			k.tube("soot",Vector3(3.99,1.2+sin(a)*r,1.9+cos(a)*r),Vector3(4.02,1.2+sin(a)*r,1.9+cos(a)*r),.05,-1,8)
		k.rod("rust",1.5,1.9,1.9,.25,.4)
		k.solid(2.3,0,1.9,3.4,1.9,1.45)
		wheels(k,-3.4,2.7,80)
		k.mark(2.4,4.33,3.39,1.1)
	elif t==2:
		wheels(k,1.2,1.9,5)
		wheels(k,3.0,2.1,-8)


# A pair of engine wheels on their axle.
static func wheels(k: BuildWorks, x: float, z: float, yaw: float) -> void:
	k.push(x,0,z,yaw)
	for s: float in [-.72,.72]:
		var face := Vector3(s,.52,0)
		k.tube("rust",face-Vector3(.05,0,0),face+Vector3(.05,0,0),.17,-1,12)
		for i in 16:
			var a := TAU*i/16
			var b := TAU*(i+1)/16
			k.tube("iron",face+Vector3(0,sin(a),cos(a))*.46,face+Vector3(0,sin(b),cos(b))*.46,.065,-1,6,false)
			if i%2:
				k.beam("rust",face,face+Vector3(0,sin(a),cos(a))*.44,.06)
	k.tube("steel",Vector3(-.95,.52,0),Vector3(.95,.52,0),.075,-1,10)
	k.solid(0,0,0,1.6,1.05,1.0)
	k.pop()
