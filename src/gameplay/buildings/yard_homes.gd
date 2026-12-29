extends RefCounted

# The Boneyard's bunkhouse and the plant everything else runs from.

static func bunkhouse(k: BuildWorks, t: int) -> void:
	# A boxcar off its wheels, set on sleepers.
	for x: float in [-3.9,-1.4,1.1]:
		for n in 3:
			k.box("tie",x,n*.17,-2.2,.26 if n%2 else 2.4,.16,2.5 if n%2 else .26)
	k.push(-1.4,.5,-2.2)
	k.box("rust",0,0,0,6.4,.16,2.5)
	k.solid(0,-.5,0,6.4,.66,2.5)
	k.push(0,.16,0)
	k.room("boards","oxide",6.2,2.4,2.5,[[-.85,0,.85,2.15],[-2.6,1.0,-1.8,1.7],[1.8,1.0,2.6,1.7]],[],[],"main")
	k.window(-2.2,1.0,.8,.7,"trim_wood",2,1.22,true)
	k.window(2.2,1.0,.8,.7,"trim_wood",2,1.22,true)
	# The sliding door, run back on its track.
	k.box("iron",.6,2.2,1.32,3.6,.08,.07)
	k.box("main_wood",1.35,.0,1.3,.9,2.15,.05)
	k.beam("trim_wood",Vector3(.95,.1,1.34),Vector3(1.75,2.05,1.34),.09,.02)
	k.vault("oldzinc",6.4,2.6,2.5,.32,4)
	for x: float in [-3.05,3.05]:
		for y: float in [.4,.8,1.2,1.6]:
			k.tube("iron",Vector3(x*1.015,y,1.0),Vector3(x*1.015,y,1.2),.015,-1,5)
	k.bunk(-2.1,-.65)
	k.bunk(2.1,-.65)
	k.rod("iron",.6,0,-.7,.23,.7)
	k.solid(.6,0,-.7,.45,.8,.45)
	if t==1:
		k.stack_pipe(.6,.7,-.7,.07,2.9,"iron",false)
	k.lamp(-.3,2.1,0,"glow",1.4,6)
	k.pop()
	k.pop()
	# Porch.
	for i in 30:
		k.box("grey",-4.45+i*.21,.55,-.1,.2,.05,1.7)
	k.box("tie",-1.4,.4,.68,6.3,.15,.12)
	k.solid(-1.4,0,-.1,6.3,.6,1.7)
	for x: float in [-4.4,-2.4,-.4,1.6]:
		k.box("wood",x,0,.65,.12,2.75,.12)
		k.solid(x,.6,.65,.13,2.1,.13)
	if t==1:
		k.push(-1.4,0,-.05)
		k.slope("oldzinc",6.5,1.9,2.75,.45,"rust","wood",false)
		k.pop()
	k.railing(Vector3(-4.4,.6,.65),Vector3(-2.4,.6,.65),"wood",.8)
	k.railing(Vector3(-.4,.6,.65),Vector3(1.6,.6,.65),"wood",.8)
	for i in 2:
		k.box("wood",-1.4,0,.92+i*.32,1.7,.4-i*.2,.34)
		k.solid(-1.4,0,.92+i*.32,1.7,.4-i*.2,.34)
	k.seat(-3.4,.0,1.2,0)
	k.barrel(2.3,-.3,"teal")
	if t<3:
		k.sign_board(-1.4,2.35,.75,1.9,.5,"BUNKS",true)
	if k.since(2):
		# A storey of sawn board over the car.
		k.push(-1.4,3.42,-2.2)
		k.box("wood",0,-.1,.75,6.4,.12,4.3)
		k.solid(0,-.1,.75,6.4,.12,4.3)
		k.room("lying","trim_wood" if t<3 else "pale",6.0,2.6,2.4,[[-2.4,.85,-1.5,1.9],[-.45,0,.45,2.05],[1.5,.85,2.4,1.9]],[[-.5,.9,.5,1.8]],[],"wood")
		k.window(-1.95,.85,.9,1.05,"main_wood",2,1.32,true)
		k.window(1.95,.85,.9,1.05,"main_wood",2,1.32,true)
		k.door(0,.85,2.0,"main_wood",55,1.32)
		k.gable("oldzinc",6.0,2.6,2.4,1.0,"pale","wood","rust",.3)
		if t==2:
			k.railing(Vector3(-3.1,.0,2.85),Vector3(3.1,.0,2.85),"wood",.9)
		k.stack_pipe(.6,2.4,-.7,.08,1.7,"iron",false)
		k.lamp(-1.0,2.0,0,"glow",1.1,5)
		k.pop()
		k.push(4.75,0,-.35,180)
		k.stairs(2.9,3.38,.9,"wood")
		k.pop()
		k.wire(Vector3(2.4,2.4,1.6),Vector3(4.4,2.4,3.1),.1,.008,"canvas")
		k.rod("wood",2.4,0,1.6,.05,2.5)
		k.rod("wood",4.4,0,3.1,.05,2.5)
		for i in 4:
			k.push(2.75+i*.42,1.65,1.86+i*.32,-37)
			k.box(["canvas","burlap","trim_cloth","canvas"][i],0,0,0,.38,.7,.015)
			k.pop()
	if k.since(3):
		# The false front that makes it a hotel.
		k.push(-1.4,3.42,.78)
		for x: float in [-3.1,-1.05,1.05,3.1]:
			k.box("trim_wood",x,0,-.13,.13,2.5,.13)
		for i in 27:
			k.box("trim_wood",-3.12+i*.24,.05,0,.06,.8,.05)
		k.box("trim_wood",0,.85,0,6.6,.09,.12)
		k.box("main_wood",0,-.16,0,6.7,.22,.1)
		k.pop()
		k.push(-1.4,5.85,.66)
		k.boards("main_wood",6.8,1.15,[],true)
		k.box("trim_wood",0,1.12,.05,7.0,.12,.24)
		k.push(0,1.24,0)
		k.boards("main_wood",3.4,.65,[],true)
		k.box("trim_wood",0,.62,.05,3.6,.1,.22)
		k.pop()
		k.words("trim","RAIL HOTEL",.6,.58,.05,.62)
		k.mark(-2.55,.58,.045,1.15)
		k.push(0,-.05,-.9)
		k.slope("oldzinc",6.6,1.7,.0,.1,"rust","wood",false)
		k.pop()
		k.pop()
		for x: float in [-3.4,.6]:
			k.lamp(x,3.05,.55,"glow",.9 if x<0 else 0.0,5)
		k.box("clay",-4.4,.6,.35,.35,.35,.35)
		k.plant(-4.4,.95,.35,.5,"leaf",7)


static func powerhouse(k: BuildWorks, t: int) -> void:
	# Seven metres by eight. Sets under a tin roof first.
	k.pad(2.7,5.6,.12,-2.0,-1.0)
	k.push(-2.0,.12,-1.0)
	for x: float in [-1.2,1.2]:
		for z: float in [-2.6,0,2.6]:
			k.box("trim",x,0,z,.13,2.7,.13)
			k.solid(x,0,z,.14,2.7,.14)
	k.push(0,0,-2.66)
	k.tin("oldzinc",2.5,2.9,[],"rust")
	k.pop()
	k.slope("oldzinc",3.0,5.9,2.72,.4,"zinc","iron")
	k.genset(0,-1.5,"ochre",0,2.1)
	k.genset(0,.4,"teal",0,2.1)
	k.stack_pipe(-1.0,1.0,-1.5,.07,3.0,"rust",false)
	k.stack_pipe(-1.0,1.0,.4,.07,3.0,"rust",false)
	k.lamp(0,2.3,1.0,"glow",1.4,6)
	k.pop()
	# Switchboard at the front.
	k.push(-2.0,.12,2.0)
	k.box("main",0,0,0,1.5,1.7,.35)
	k.solid(0,0,0,1.5,1.7,.35)
	for i in 3:
		k.tube("white",Vector3(-.45+i*.45,1.35,.17),Vector3(-.45+i*.45,1.35,.2),.13,-1,12)
		k.box("ember" if i==1 else "screen",-.45+i*.45,1.1,.18,.05,.05,.02)
		k.box("trim",-.45+i*.45,.65,.2,.06,.28,.07)
	k.pop()
	k.sign_board(-2.0,2.3,2.02,2.5,.5,"POWERHOUSE",false)
	k.barrel(-3.05,3.0,"red")
	k.barrel(-2.4,3.1,"red")
	if t==1:
		k.sign_board(1.2,.8,.5,1.4,.93,"",true)
		k.box("tie",1.2,0,.45,.1,.9,.1)
		for i in 3:
			k.push(1.2+i*.05,i*.0,-2.0+i*1.0,k.roll(-20,20))
			k.box("tie",0,0,0,1.8,.2,.26)
			k.pop()
	if k.since(2):
		# Boiler hall in brick, tall windows, buttresses.
		k.pad(4.1,5.0,.12,1.4,-1.35,"brick")
		k.push(1.4,.12,-1.35)
		k.room("masonry","brick",3.4,4.3,4.2,[[-.85,0,.85,2.9],[-.7,3.3,.7,3.9]],[[-1.4,1.2,-.6,3.2],[.6,1.2,1.4,3.2]])
		for s: float in [-1.0,1.0]:
			k.push(s*1.7,0,0,90*s)
			for x: float in [-1.0,1.0]:
				k.window(x,1.2,.8,2.0,"iron",2,.02,true)
			k.pop()
		for x: float in [-1.75,1.75]:
			k.box("brick",x,0,2.2,.4,4.3,.4)
			k.solid(x,0,2.2,.4,4.3,.4)
		k.box("slab",0,4.2,0,4.0,.12,4.9)
		k.push(0,0,0,90)
		k.gable("oldzinc",4.5,3.5,4.3,1.15,"main","iron","rust",.2)
		k.pop()
		# The boiler, seen through the door.
		k.tube("iron",Vector3(0,1.25,-1.7),Vector3(0,1.25,.6),1.0,-1,20)
		k.tube("rust",Vector3(0,1.25,.6),Vector3(0,1.25,.72),1.06,-1,20)
		k.tube("dark",Vector3(0,.85,.7),Vector3(0,.85,.8),.36,-1,14)
		k.box("ember",0,.72,.81,.36,.2,.02)
		k.tube("white",Vector3(.5,1.75,.7),Vector3(.5,1.75,.78),.13,-1,12)
		k.solid(0,0,-.5,2,2.3,2.4)
		k.light(0,1.2,1.4,"ff8a45",1.8,6)
		k.heap(-1.05,1.45,.9,.5,.8,4,["coal"],"coal")
		k.mark(0,4.95,2.2,1.05)
		k.pop()
		k.chimney(-.05 if t==2 else .15,-3.45,.85,8.6,"brick")
	if k.since(3):
		k.chimney(2.75,-3.45,.85,9.4,"brick")
		# Switchyard behind a fence of rail and mesh.
		k.push(2.75,0,2.45,90)
		for x: float in [-1.0,1.0]:
			k.push(x,0,0)
			k.tower(.55,.55,4.6,"steel",.07,.92)
			k.pop()
		k.beam("steel",Vector3(-1.4,4.65,0),Vector3(1.4,4.65,0),.12)
		for x: float in [-.7,0,.7]:
			for n in 3:
				k.rod("clay",x,4.2+n*.12,0,.1,.07,-1,10)
			k.wire(Vector3(x,4.2,0),Vector3(x*.8,2.3,.1),.0,.015,"copper")
			k.wire(Vector3(x,4.2,0),Vector3(x*.8-.2,4.2,-1.7),.2,.015,"copper")
		# Transformer with its fins.
		k.box("green",0,.1,.0,1.15,1.35,.7)
		for i in 9:
			k.box("green",-.5+i*.125,.2,.42,.03,1.05,.16)
		for x: float in [-.35,0,.35]:
			k.rod("clay",x,1.45,.05,.07,.45,.05,10)
		k.words("trim","KEEP OFF",0,.9,.52,.15)
		k.solid(0,0,0,1.3,1.6,.9)
		k.pop()
