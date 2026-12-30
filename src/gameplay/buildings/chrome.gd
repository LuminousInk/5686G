extends RefCounted

# Asphalt Comanches: tyres, chain, tarp and orange over black. Everything here has been on a road.

static func war_rig_garage(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.08,0,-.1,"slab")
	# The parts store: a container with its side cut open.
	k.push(-2.35,.08,-2.35)
	k.container("main",6.06,[[-2.3,.0,-.5,2.1],[.2,.95,2.3,2.0]])
	k.shelves(-1.4,-.8,1.7,0,3,"iron",.17)
	k.shelves(1.2,-.8,1.8,0,3,"iron",.17,["rust","trim","dark","steel"])
	k.box("trim",1.25,.9,1.3,2.2,.05,.5)
	k.mark(-.12,1.3,1.27,.62)
	k.lamp(-1.4,2.1,.4,"glow",1.1,5)
	k.pop()
	# The bay beside it: stacked tyres for walls, a tarp stretched over poles.
	for z: float in [-.55,.35,1.25,2.15]:
		k.tyres(-4.95,z,7 if z<1 else 5,.43)
	for x: float in [-4.6,.35]:
		k.rod("rust",x,.08,2.95,.055,2.95)
		k.solid(x,0,2.95,.14,2.9,.14)
		k.tube("dark",Vector3(x,2.95,2.95),Vector3(x*1.1+.1,.1,3.35),.01,-1,4,false)
	for i in 6:
		var a := -4.6+i*.825
		for row in [[Vector2(-1.1,2.75),Vector2(.95,2.5)],[Vector2(.95,2.5),Vector2(2.95,2.98)]]:
			var sag := .16*sin(PI*i/6.0)
			var next := .16*sin(PI*(i+1)/6.0)
			k.leaf("trim_cloth" if i%3 else "main_cloth",[Vector3(a,row[1].y-sag,row[1].x),Vector3(a+.825,row[1].y-next,row[1].x),Vector3(a+.825,row[0].y-next,row[0].x),Vector3(a,row[0].y-sag,row[0].x)])
	k.table(-1.0,-.62,1.7,.6,"rust",0,.9)
	k.box("iron",-1.5,.95,-.6,.3,.22,.2)
	k.box("red",-.7,.95,-.62,.42,.2,.24)
	k.bottle(.1,-.75,"trim")
	k.bottle(.38,-.7,"dark")
	k.barrel(-3.9,-.6,"trim")
	# An engine on the hook, waiting for a truck.
	k.tube("iron",Vector3(-2.5,2.6,1.2),Vector3(-2.5,1.45,1.2),.02,-1,5,false)
	k.box("iron",-2.5,.85,1.2,.5,.5,.72)
	k.box("rust",-2.5,1.3,1.2,.3,.16,.6)
	for i in 4:
		k.tube("rust",Vector3(-2.24,1.15,.94+i*.17),Vector3(-2.0,1.0,.94+i*.17),.035,-1,6)
	# The shop board is a road sign that lost an argument.
	k.push(-2.3,2.95,-1.12,0,-6,-3)
	k.sign_board(0,0,0,3.4,.85,"WAR RIGS",true,"main","trim")
	k.pop()
	if k.since(2):
		k.push(3.1,.08,.25)
		for x: float in [-1.95,2.1]:
			for z: float in [-2.9,0,2.7]:
				k.box("trim" if z>2 else "dark",x,0,z,.16,3.35,.16)
				k.solid(x,0,z,.18,3.3,.18)
			k.beam("dark",Vector3(x,3.3,-2.9),Vector3(x,3.3,2.7),.14)
		k.push(.08,0,-.1)
		k.slope("oldzinc",4.7,6.4,3.4,.35,"zinc","dark")
		k.pop()
		k.push(.08,0,-2.95)
		k.tin("oldzinc",4.2,3.6,[],"rust")
		k.pop()
		# Hoist rail down the bay.
		k.beam("trim",Vector3(.1,3.2,-2.8),Vector3(.1,3.2,2.9),.16,.12)
		k.box("dark",.1,2.8,.9,.34,.34,.4)
		k.tube("iron",Vector3(.1,2.8,.9),Vector3(.1,1.5,.9),.022,-1,5,false)
		# Exhaust pipes stood on end make the side fence.
		for i in 13:
			k.rod("rust" if i%3 else "zinc",2.12,0,-2.6+i*.41,.055,k.roll(1.4,2.2),-1,7)
		k.beam("dark",Vector3(2.12,.7,-2.8),Vector3(2.12,.7,2.6),.05)
		k.solid(2.12,0,-.1,.12,1.5,5.4)
		for i in 7:
			k.box("trim" if i%2 else "main",-1.5+i*.5,.0,2.95,.49,.05,.7,0,8)
		k.shelves(-.9,-2.6,1.8,0,4,"iron")
		k.tyres(1.35,-2.3,4,.5)
		k.lamp(.1,2.9,-1.2,"glow",1.3,6)
		k.pop()
	if k.since(3):
		# The office rides on the container: a cab-over with its nose out over the bay.
		k.push(-3.0,2.67,-2.35)
		k.room("tin","main",4.4,2.3,2.2,[[-1.9,.8,-.1,1.75],[.7,.05,1.6,2.0]],[[-.6,.9,.6,1.7]],[],"dark","iron")
		k.window(-1.0,.8,1.8,.95,"trim",3,1.15,true)
		k.door(1.15,.85,1.95,"trim",15,1.15)
		k.push(0,0,.05)
		k.slope("oldzinc",4.8,2.9,2.2,.25,"","iron",false)
		k.pop()
		k.pop()
		k.push(.25,2.67,-2.35)
		for i in 5:
			k.box("rust",.05,-.02,-.95+i*.45,1.3,.05,.42)
		k.railing(Vector3(.7,0,-1.1),Vector3(.7,0,.0),"trim")
		k.pop()
		k.ladder(.62,.1,-1.05,3.3,0,"trim")
		# Flame stacks.
		for x: float in [-5.0,-.95]:
			k.stack_pipe(x,2.67,-3.35,.13,2.75,"rust",false)
			k.ball("ember",Vector3(x,5.55,-3.35),Vector3(.24,.5,.24),.1,6,8)
		# A truck's face over the second bay.
		k.push(3.2,2.72,3.05)
		k.box("trim",0,.05,-.12,2.5,.98,.5)
		k.box("trim",0,1.03,-.3,2.2,.55,.12,0,-14)
		k.leaf("glass",[Vector3(-1,1.05,-.2),Vector3(1,1.05,-.2),Vector3(.9,1.5,-.33),Vector3(-.9,1.5,-.33)])
		k.box("dark",0,.2,.14,1.3,.7,.04)
		for i in 9:
			k.box("zinc",-.56+i*.14,.2,.17,.035,.7,.03)
		for x: float in [-.92,.92]:
			k.tube("zinc",Vector3(x,.55,.1),Vector3(x,.55,.22),.21,-1,14)
			k.tube("glow",Vector3(x,.55,.2),Vector3(x,.55,.235),.17,-1,14)
		k.box("zinc",0,-.12,.2,2.7,.2,.16)
		for i in 5:
			k.tube("bone",Vector3(-.9+i*.45,-.02,.26),Vector3(-.95+i*.47,.02,.55),.05,.008,6)
		k.pop()
		k.wire(Vector3(-4.9,4.8,-1.1),Vector3(5.1,3.5,2.8),.5,.012,"dark","glow")


static func scrap_shelter(k: BuildWorks, t: int) -> void:
	# Lean-to against the back, open to the yard.
	k.pad(6.4,3.6,.07,-1.2,-1.9,"slab")
	for x: float in [-4.3,-2.25,-.2,1.85]:
		k.box("trim",x,0,-.15,.13,2.95,.13)
		k.box("rust",x,0,-3.55,.13,2.45,.13)
		k.solid(x,0,-.15,.15,2.9,.15)
	k.push(-1.22,0,-3.6)
	k.tin("oldzinc",6.4,2.45,[],"rust")
	k.pop()
	k.push(-1.22,0,-1.7,180)
	k.slope("oldzinc",6.8,4.3,2.5,.55,"zinc","iron",false)
	k.pop()
	for x: float in [-3.2,-1.2,.85]:
		k.push(x+1.0,0,-2.3,90)
		k.boards("tie",2.4,1.15,[],true)
		k.pop()
	k.heap(-3.35,-2.1,1.7,.9,2.0,26,["rust","oldzinc","dark","trim"])
	k.heap(-1.25,-2.1,1.6,.75,2.0,24,["copper","brass","rust"],"rust")
	k.heap(.8,-2.1,1.5,.8,1.9,24,["zinc","steel","white"],"iron")
	k.words("trim","IRON",-3.3,1.45,-3.48,.26)
	k.words("trim","COPPER",-1.2,1.45,-3.48,.26)
	k.words("trim","TIN",.8,1.45,-3.48,.26)
	k.tyres(2.45,.75,4)
	k.barrel(2.6,-.4,"trim")
	k.push(-1.2,2.92,-.02,0,-8)
	k.sign_board(0,0,0,3.0,.62,"SCRAP BOUGHT",false,"main","trim")
	k.pop()
	if not k.since(2):
		k.push(3.5,0,-2.2)
		k.sign_board(0,.9,0,1.3,.87,"",true)
		for x: float in [-.5,.5]:
			k.box("tie",x,0,-.05,.09,1.8,.09)
		k.pop()
		return
	# The hall: shut in, with a hatch where loads are weighed.
	k.pad(3.4,4.2,.08,3.0,-1.7,"slab")
	k.push(3.0,.08,-1.7)
	k.room("tin","main",3.2,3.9,2.9,[[-1.2,0,-.2,2.15],[.3,1.0,1.3,1.9]],[[-.5,1.4,.6,2.1]],[],"rust","iron")
	k.door(-.7,.95,2.1,"trim",100,1.95)
	k.box("trim",.8,.94,2.15,1.2,.05,.45)
	k.slope("oldzinc",3.7,4.5,2.95,.5,"zinc","iron")
	k.sign_board(.75,2.1,2.03,1.35,.4,"WEIGH IN")
	k.shelves(-.3,-1.6,2.2,0,3,"iron")
	k.table(.7,1.35,1.2,.6,"rust")
	k.lamp(0,2.35,0,"glow",1.3,6)
	k.pop()
	# Platform scale.
	k.box("iron",3.6,0,1.1,1.3,.13,1.1)
	k.rod("steel",4.2,.1,.75,.04,1.25)
	k.tube("white",Vector3(4.2,1.4,.72),Vector3(4.2,1.4,.82),.2,-1,14)
	# The crane that everybody steers by.
	k.box("slab",-4.2,0,1.7,1.3,.4,1.3)
	k.solid(-4.2,0,1.7,1.2,1.6,1.2)
	k.rod("iron",-4.2,.4,1.7,.42,.25,-1,16)
	k.box("trim",-4.2,.65,1.65,1.05,1.15,1.15,24)
	k.push(-4.2,.65,1.7,24)
	k.box("dark",.05,.45,.6,.8,.55,.03)
	k.box("rust",-.05,.1,-.85,.9,.8,.55)
	for s: float in [-.3,.3]:
		k.beam("trim",Vector3(s,1.0,.1),Vector3(s*.35,5.0,2.0),.11)
	for i in 8:
		var a := i/8.0
		var b := (i+1)/8.0
		k.beam("trim",Vector3(-.3*(1-a*.65),1.0+4*a,.1+1.9*a),Vector3(.3*(1-b*.65),1.0+4*b,.1+1.9*b),.05)
	k.tube("dark",Vector3(0,1.6,-.5),Vector3(0,5.0,2.0),.018,-1,4,false)
	k.tube("dark",Vector3(0,5.0,2.0),Vector3(0,2.15,2.0),.018,-1,4,false)
	k.rod("iron",0,1.85,2.0,.5,.2,.46,18)
	k.rod("trim",0,2.05,2.0,.2,.16,-1,12)
	for i in 7:
		k.box("rust" if i%2 else "zinc",k.roll(-.35,.35),1.66,2.0+k.roll(-.35,.35),k.roll(.2,.5),.18,.09,k.roll(0,180),k.roll(-25,25))
	k.pop()
	if t==2:
		k.sign_board(1.35,1.2,3.05,1.4,.93,"",true)
		k.box("tie",1.35,0,3.0,.1,1.25,.1)
	if not k.since(3):
		return
	# Shredder tower, its chute, and the bales it lives on.
	k.push(.3,0,.95)
	k.tower(1.7,1.5,2.5,"trim",.13,2.5)
	k.box("main",0,2.5,0,1.8,1.5,1.6)
	k.solid(0,2.5,0,1.8,1.5,1.6)
	for i in 5:
		k.box("trim",-.72+i*.36,2.5,.82,.08,1.5,.05)
	for row in [[0,.95,0],[0,-.95,180],[1.05,0,90],[-1.05,0,-90]]:
		k.box("rust",row[0],3.95,row[1],2.1,.75,.05,row[2],24)
	k.tube("iron",Vector3(-.95,3.1,0),Vector3(-1.25,3.1,0),.42,-1,16)
	k.mark(0,3.25,.86,1.35)
	k.push(0,1.75,.75,0,38)
	k.box("rust",0,0,.75,.9,.05,1.7)
	for s: float in [-.45,.45]:
		k.box("rust",s,0,.75,.05,.35,1.7)
	k.pop()
	k.pop()
	k.ladder(-.45,0,.12,4.0,180,"trim")
	for row in [[-.1,0,3.1,4],[1.0,0,3.25,-6],[.4,.72,3.2,9],[-1.6,0,3.3,-3],[-1.5,.72,3.25,5],[2.1,0,3.3,2]]:
		k.push(row[0],row[1],row[2],row[3])
		k.box(["rust","zinc","oldzinc"][int(row[1]*3+row[0]+9)%3],0,0,0,.95,.7,.8)
		for x: float in [-.25,.25]:
			k.box("dark",x,-.01,0,.03,.72,.82)
		for i in 9:
			k.box("rust" if i%2 else "oldzinc",k.roll(-.4,.4),k.roll(.05,.5),k.roll(-.06,.06)+.4*(i%2*2-1),k.roll(.1,.35),k.roll(.05,.14),.06,k.roll(-12,12))
		k.solid(0,0,0,.95,.7,.8)
		k.pop()
