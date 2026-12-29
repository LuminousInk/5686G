extends RefCounted

# Texas Rangers: sawn timber, limestone footings, blue tin. A courthouse that fits on a wagon.

static func ranger_station(k: BuildWorks, t: int) -> void:
	# Stone piers, a boarded house and a deep porch.
	k.push(-1.6,0,-1.5)
	for x: float in [-2.7,0,2.7]:
		for z: float in [-1.7,1.6,3.1]:
			k.box("stone",x,0,z,.5,.32,.5)
	k.box("grey",0,.28,.7,6.1,.08,5.3)
	k.solid(0,0,.7,6.1,.36,5.3)
	for i in 28:
		k.box("grey",-2.92+i*.216,.35,2.65,.205,.035,1.4)
	k.push(0,.36,0)
	k.room("lying","white",5.6,3.6,2.6,[[-.5,0,.5,2.1],[-2.3,.9,-1.2,2.0],[1.2,.9,2.3,2.0]],[[-.5,.9,.5,2.0]],[],"grey")
	k.door(0,.95,2.05,"main_wood",75,1.8)
	k.window(-1.75,.9,1.1,1.1,"main_wood",2,1.82)
	k.window(1.75,.9,1.1,1.1,"main_wood",2,1.82)
	for s: float in [-1.0,1.0]:
		k.push(s*2.82,0,0,90*s)
		k.window(0,.9,1.0,1.1,"main_wood")
		k.pop()
	k.gable("main",5.6,3.6,2.6,1.5,"white","wood","",.3)
	k.push(0,0,2.65)
	k.slope("main",6.2,1.75,2.2,.35,"","wood")
	for x: float in [-2.85,-.95,.95,2.85]:
		k.box("wood",x,0,.7,.13,2.15,.13)
		k.beam("wood",Vector3(x,1.75,.7),Vector3(x+(.4 if x<0 else -.4),2.12,.7),.07)
		k.solid(x,0,.7,.15,2.2,.15)
	k.railing(Vector3(-2.85,0,.7),Vector3(-.95,0,.7),"wood",.85)
	k.railing(Vector3(.95,0,.7),Vector3(2.85,0,.7),"wood",.85)
	k.pop()
	# Inside: desk, stove, gun rack.
	k.table(-1.4,-.7,1.7,.8,"wood")
	k.box("canvas",-1.4,.87,-.7,.5,.02,.35,12)
	k.box("wood",-1.4,0,-1.35,.5,.9,.1)
	k.rod("iron",1.9,.1,-1.0,.27,.8)
	k.rod("iron",1.9,.9,-1.0,.08,3.6)
	k.solid(1.9,0,-1,.5,1,.5)
	for i in 5:
		k.beam("dark",Vector3(.2+i*.22,.35,-1.6),Vector3(.2+i*.22,1.5,-1.7),.045)
	k.box("wood",.65,.9,-1.7,1.3,.09,.08)
	k.lamp(0,2.3,0,"glow",1.5,6)
	k.pop()
	k.sign_board(0,2.92,3.62,3.2,.6,"TEXAS RANGERS",true,"main","trim")
	for i in 2:
		k.box("stone",0,0,3.55+i*.3,1.5,.24-i*.12,.32)
		k.solid(0,0,3.55+i*.3,1.5,.24-i*.12,.32)
	k.pop()
	# Notices nobody reads.
	k.push(2.4,0,1.9,-12)
	for x: float in [-.55,.55]:
		k.box("wood",x,0,0,.09,1.9,.09)
	k.box("wood",0,.85,.05,1.3,.95,.04)
	for i in 5:
		k.box("canvas",-.45+(i%3)*.42,1.0+(i/3)*.38+k.roll(-.05,.05),.08,.26,.32,.01,0,0,k.roll(-7,7))
	k.slope("main",1.6,.5,1.9,.12,"","wood",false)
	k.pop()
	if t==1:
		k.star(-1.6,4.15,.82,.42,"trim")
	if k.since(2):
		# Cell block in limestone.
		k.push(3.1,0,-2.0)
		k.pad(3.4,3.5,.2)
		k.push(0,.2,0)
		k.room("masonry","stone",3.0,3.0,2.7,[[-1.1,0,-.1,2.1],[.4,1.3,1.1,1.9]],[[-.5,1.4,.5,1.9]])
		k.box("trim",0,2.7,0,3.5,.16,3.5)
		k.solid(0,2.7,0,3.5,.16,3.5)
		k.push(-.6,0,1.52)
		k.bars(1.0,2.1,.14)
		k.pop()
		k.push(.75,1.3,1.5)
		k.bars(.7,.6,.12)
		k.pop()
		k.push(.35,0,-.1,90)
		k.bars(2.7,2.6,.15)
		k.pop()
		k.bunk(.95,-.6,90,"burlap",1)
		k.words("main","CELLS",0,2.45,1.66,.2)
		k.lamp(-.6,2.2,0,"glow",.9,4)
		k.pop()
		if t==2:
			k.stack_pipe(1.2,2.86,-1.2,.035,4.6,"steel")
			for i in 3:
				k.box("steel",1.2,5.4+i*.7,-1.2,1.4-i*.3,.03,.03,30)
		k.pop()
		k.star(-1.6,4.15,.82,.42,"trim")
		k.bags(2.2,.4,1.6,3)
	if k.since(3):
		# Lookout.
		k.push(3.1,3.06,-2.0)
		k.tower(2.3,2.3,3.1,"wood",.17,3.1)
		k.push(0,3.1,0)
		k.box("grey",0,0,0,3.1,.1,3.1)
		k.solid(0,0,0,3.1,.1,3.1)
		for row in [[0,1.5,0],[0,-1.5,180],[1.5,0,90],[-1.5,0,-90]]:
			k.push(row[0],.1,row[1],row[2])
			k.boards("main_wood",3.0,.95,[],true)
			k.box("wood",0,.95,0,3.1,.06,.16)
			k.pop()
		for x: float in [-1.4,1.4]:
			for z: float in [-1.4,1.4]:
				k.box("wood",x,.1,z,.12,2.05,.12)
		for turn in 4:
			k.push(0,2.1,0,turn*90)
			k.leaf("main",[Vector3(-1.95,0,1.95),Vector3(1.95,0,1.95),Vector3(0,1.35,0)])
			k.beam("wood",Vector3(1.95,.0,1.95),Vector3(0,1.36,0),.08)
			k.box("wood",0,-.05,1.93,3.9,.1,.05)
			k.pop()
		k.rod("trim",0,3.4,0,.03,.9)
		k.star(0,4.4,0,.28,"trim")
		k.mark(0,.62,1.58,1.05)
		# Searchlight.
		k.rod("iron",.8,1.05,1.3,.04,.35)
		k.tube("main",Vector3(.8,1.55,1.15),Vector3(.8,1.45,1.6),.17,.22,14)
		k.tube("glow",Vector3(.8,1.45,1.59),Vector3(.8,1.447,1.62),.19,-1,14)
		k.pop()
		k.ladder(-1.3,0,1.3,3.9,0,"wood")
		k.pop()


static func mess_hall(k: BuildWorks, t: int) -> void:
	# Dry store on staddles, with a loading step.
	k.push(-3.0,0,-1.8)
	for x: float in [-1.5,1.5]:
		for z: float in [-1.7,0,1.7]:
			k.rod("stone",x,0,z,.2,.45,.14,10)
			k.rod("stone",x,.45,z,.32,.1,.28,10)
	k.box("wood",0,.53,.25,3.5,.1,4.5)
	k.solid(0,0,.25,3.5,.63,4.5)
	k.push(0,.63,0)
	k.room("boards","wood",3.3,3.8,2.4,[[-.7,0,.7,2.05]],[[-.4,1.4,.4,1.9]],[],"grey")
	k.door(0,1.3,2.0,"main_wood",105,1.92)
	k.push(0,0,0,90)
	k.gable("main",3.8,3.3,2.4,1.25,"wood","wood","",.32)
	k.pop()
	k.shelves(-.6,-1.6,1.9,0,4,"wood",0,["canvas","green","red","zinc","wood"])
	for i in 7:
		k.sack(1.1,.0+(i/3)*.18,-1.0+(i%3)*.48,90)
	k.lamp(0,2.1,.3,"glow",1.2,5)
	k.pop()
	# Hoist beam in the gable.
	k.beam("tie",Vector3(0,3.75,1.7),Vector3(0,3.75,2.85),.13)
	k.tube("canvas",Vector3(0,3.7,2.75),Vector3(0,1.6,2.75),.014,-1,5,false)
	k.sack(0,1.4,2.75,20)
	for i in 2:
		k.box("wood",0,0,2.72+i*.32,1.6,.42-i*.2,.34)
		k.solid(0,0,2.72+i*.32,1.6,.42-i*.2,.34)
	k.pop()
	k.crate(-4.4,1.6,.75,0,8)
	k.sign_board(-3.0,2.75 if t==1 else 2.78,.17,1.7,.44,"DRY STORE",false,"main","trim")
	if t==1:
		k.sign_board(.6,.75,-.5,1.2,.8,"",true)
		k.box("tie",.6,0,-.55,.09,.85,.09)
	if k.since(2):
		# The long room.
		k.pad(6.3,4.6,.16,1.85,-1.7,"stone")
		k.push(1.85,.16,-1.7)
		k.room("lying","wood",6.0,4.1,2.5,[[-2.6,0,-1.5,2.1],[-.9,.95,.5,1.95],[1.2,.95,2.6,1.95]],[],[],"grey")
		k.door(-2.05,1.0,2.05,"main_wood",80,2.05)
		k.window(-.2,.95,1.4,1.0,"main_wood",3,2.07)
		k.window(1.9,.95,1.4,1.0,"main_wood",3,2.07)
		k.gable("main",6.0,4.1,2.5,1.45,"wood","wood","",.35)
		k.table(-.4,-.3,3.6,.8,"wood")
		k.seat(-.4,.35,3.4)
		k.seat(-.4,-.95,3.4)
		k.box("iron",2.35,0,-1.2,.9,.85,1.1)
		k.box("ember",1.89,.25,-1.2,.03,.25,.5)
		k.solid(2.35,0,-1.2,.9,.9,1.1)
		k.lamp(-1.2,2.2,0,"glow",1.4,6)
		k.lamp(1.4,2.2,0,"glow",0)
		k.sign_board(.8,2.02,2.2,2.9,.5,"MESS HALL",true,"main","trim")
		k.pop()
		k.chimney(4.3,-3.35,.75,5.6,"brick")
		# Tables outside, and the triangle that empties the yard.
		k.push(0,0,2.4)
		k.table(1.4,.1,2.2,.8,"grey",4)
		k.seat(1.4,.75,2.1,4)
		k.seat(1.4,-.55,2.1,4)
		for i in 4:
			k.rod("zinc",.6+i*.5,.865,.1+k.roll(-.2,.2),.11,.025,-1,10)
		k.pop()
		k.beam("tie",Vector3(-1.05,0,1.75),Vector3(-1.05,2.0,1.75),.1)
		k.beam("tie",Vector3(-1.05,1.95,1.75),Vector3(-.4,1.95,1.75),.08)
		for row in [[-.75,1.2,-.25,1.2],[-.25,1.2,-.5,1.7],[-.5,1.7,-.72,1.27]]:
			k.tube("iron",Vector3(row[0],row[1],1.75),Vector3(row[2],row[3],1.75),.018,-1,6)
	if k.since(3):
		# Silo and a cold room.
		k.push(-4.0,0,2.9)
		k.rod("slab",0,0,0,.95,.2,-1,20)
		for i in 5:
			k.rod("zinc",0,.2+i*.82,0,.82,.8,-1,20)
			k.rod("steel",0,.98+i*.82,0,.85,.05,-1,20)
		k.rod("main",0,4.3,0,.93,.75,.12,20)
		k.solid(0,0,0,1.5,4.4,1.5)
		k.ladder(0,.2,.88,4.0,0,"steel")
		k.pop()
		k.mark(-4.0,2.65,3.76,.95)
		k.push(3.95,0,1.75)
		k.box("white",0,0,0,1.7,2.15,1.7)
		k.solid(0,0,0,1.7,2.15,1.7)
		for y: float in [.0,2.05]:
			k.box("zinc",0,y,0,1.78,.1,1.78)
		k.box("zinc",0,.12,.87,1.0,1.85,.06)
		k.box("steel",.36,.95,.92,.07,.3,.06)
		k.box("zinc",.1,2.15,-.2,.9,.42,.7)
		k.tube("dark",Vector3(.1,2.57,-.2),Vector3(.1,2.6,-.2),.28,-1,14)
		k.words("main","COLD ROOM",0,1.6,.91,.15)
		k.pop()
