extends RefCounted

# Three of the big shed buildings: the Ordo's foundry, the Syndicate's casino and the Rangers' arsenal.
# Under the shed roof, so nothing here stands much over five metres, and the left front corner is the flag's.

static func cinder_foundry(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.1,0,-.1)
	k.push(0,.1,0)
	# The furnace: a brick shoulder, a hooded mouth, valves down the side.
	k.push(-3.2,0,-1.7)
	k.box("brick",0,0,0,3.3,1.1,3.0)
	k.box("brick",0,1.1,0,2.9,1.5,2.6)
	k.box("brick",0,2.6,0,2.2,.55,2.0)
	k.solid(0,0,0,3.3,3.1,3.0)
	for y: float in [.5,1.55,2.3]:
		k.box("iron",0,y,0,3.36 if y<1 else 2.98,.09,3.06 if y<1 else 2.68)
	k.box("soot",0,.55,1.5,1.5,1.15,.06)
	k.box("ember",0,.62,1.54,1.25,.8,.03)
	for x: float in [-.42,-.14,.14,.42]:
		k.box("iron",x,.6,1.58,.05,.95,.05)
	k.box("main",0,1.75,1.55,2.0,.12,.9,0,18)
	k.light(0,1.1,2.2,"ff8a3c",2.0,7)
	for i in 3:
		valve(k,1.72,.65+i*.72,-.5+i*.25,.24,90)
	k.pop()
	k.chimney(-3.2,-2.0,.85,4.7)
	# Sand floor with today's work cooling in it.
	moulds(k,.9,-.2,3)
	k.crate(-.6,-2.6,.85,0,6,"main")
	k.heap(1.3,-2.6,2.0,.9,1.2,16,["rust","iron","zinc","copper"])
	k.push(-1.0,3.0,-.25)
	k.sign_board(0,0,0,3.2,.7,"CINDER FOUNDRY",true)
	k.pop()
	for x: float in [-2.4,.45]:
		k.box("iron",x,0,-.32,.12,3.7,.12)
		k.solid(x,0,-.32,.14,3.7,.14)
	if k.since(2):
		# The crucible on its beam, tipping into the first mould.
		k.gantry(1.2,.75,7.0,3.6,"iron",1.0)
		k.push(1.95,1.55,.75,0,0,-16)
		k.rod("iron",0,0,0,.42,.85,.55,16)
		k.rod("ember",0,.8,0,.47,.06,-1,16)
		k.rod("brass",0,.55,0,.56,.09,-1,16)
		k.beam("iron",Vector3(-.6,.5,0),Vector3(-.6,1.35,0),.07)
		k.beam("iron",Vector3(.6,.5,0),Vector3(.6,1.35,0),.07)
		k.beam("iron",Vector3(-.6,1.35,0),Vector3(.6,1.35,0),.09)
		k.pop()
		k.tube("ember",Vector3(2.45,2.1,.75),Vector3(2.55,.3,.75),.05,.03,8)
		k.light(2.5,1.4,1.1,"ff8a3c",1.4,6)
		moulds(k,.9,2.1,4)
		# Air for the fire: two tanks and a fat pipe.
		k.vessel(4.4,-2.5,.5,2.0,"main",0,"brass")
		k.vessel(3.2,-2.6,.5,2.0,"main",0,"brass")
		k.pipe([Vector3(3.8,2.3,-2.55),Vector3(3.8,2.9,-2.55),Vector3(-1.2,2.9,-2.75),Vector3(-2.0,2.4,-2.6)],.11,"copper")
	if k.since(3):
		# Organ pipes for flues, tallest in the middle, and the wheel over the fire.
		k.box("main",1.9,3.0,-3.05,5.6,.3,.7)
		for x: float in [-.7,4.5]:
			k.box("iron",x,0,-3.05,.18,3.0,.18)
			k.solid(x,0,-3.05,.2,3.0,.2)
		for i in 11:
			var tall := 1.75-absf(i-5)*.2
			k.rod("brass",-.6+i*.5,3.3,-3.05,.17,tall,-1,12)
			k.rod("soot",-.6+i*.5,3.3+tall,-3.05,.13,.02,-1,10)
			k.box("soot",-.6+i*.5,3.5,-2.89,.16,.09,.03)
		k.words("trim","PSALM 451",1.9,3.15,-2.69,.2)
		k.tube("iron",Vector3(-3.2,3.65,-.32),Vector3(-3.2,3.65,-.18),.16,-1,14)
		valve(k,-3.2,3.95,-.55,.8,0)
		k.ball("ember",Vector3(-3.2,3.95,-.5),Vector3(.45,.6,.25),.1,6,10)
		k.light(-3.2,4.0,.2,"ffab58",1.2,6)
		for i in 5:
			k.box("zinc",4.55,.12*i,1.6,.95,.1,.42,3-i*2)
		k.solid(4.55,0,1.6,.95,.6,.45)
		k.genset(3.9,-1.2,"main",0,2.0)
	k.pop()


static func moulds(k: BuildWorks, x: float, z: float, count: int) -> void:
	k.box("soil",x+(count-1)*.55,0,z,count*1.15+.2,.14,1.35)
	for i in count:
		k.box("iron",x+i*1.12,.1,z,.95,.16,1.05)
		k.box("ember" if i%3<2 else "rust",x+i*1.12,.24,z,.7,.04,.8)
	k.solid(x+(count-1)*.55,0,z,count*1.15,.28,1.2)


# A hand wheel with four spokes, facing +Z before the turn.
static func valve(k: BuildWorks, x: float, y: float, z: float, r: float, yaw: float) -> void:
	k.push(x,y,z,yaw)
	for i in 16:
		var a := TAU*i/16
		var b := TAU*(i+1)/16
		k.tube("brass",Vector3(cos(a)*r,sin(a)*r,.12),Vector3(cos(b)*r,sin(b)*r,.12),r*.11,-1,6,false)
	for i in 4:
		var a := TAU*i/8+.2
		var arm := Vector3(cos(a)*r,sin(a)*r,0)
		k.tube("brass",Vector3(0,0,.12)-arm,Vector3(0,0,.12)+arm,r*.07,-1,5,false)
	k.tube("iron",Vector3.ZERO,Vector3(0,0,.16),r*.16,-1,8)
	k.pop()


static func long_odds(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.06,0,-.1,"tie")
	k.push(-2.05,.06,-2.2)
	k.container("main",6.06,[[-2.7,.95,.8,2.2],[1.4,0,2.5,2.05]])
	# The bar is the hole in the side.
	k.box("main_wood",-.95,.95,1.35,3.7,.07,.6)
	k.box("trim_glow",-.95,.7,1.66,3.6,.04,.03)
	k.box("main_wood",-.95,.13,1.4,3.6,.8,.08)
	k.solid(-.95,0,1.4,3.7,1,.5)
	k.shelves(-1.0,-.85,3.0,0,4,"main_wood",.17,["trim","brass","red","teal"])
	k.box("trim_glow",-1.0,2.15,-.7,3.0,.05,.05)
	k.light(-1.0,1.9,.3,"9be86a",1.5,6)
	k.pop()
	for x: float in [-3.6,-2.2,-.8]:
		k.rod("iron",x,.06,-.35,.03,.68)
		k.rod("red",x,.72,-.35,.2,.09,-1,12)
	card_table(k,-2.6,1.4,10)
	card_table(k,.6,1.0,-25)
	k.sign_board(-2.05,2.66,-.95,4.4,.8,"LONG ODDS",true,"main","trim_glow")
	if t==1:
		k.crate(3.4,-1.8,.9,.06,12,"main_wood")
		k.crate(3.3,-1.8,.6,.96,-8,"wood")
	if k.since(2):
		# Slot machines in a second box, set square to the first, open to the floor.
		k.push(3.65,.06,-1.15,-90)
		k.container("teal",4.4,[[-1.95,.0,1.95,2.2]])
		for i in 4:
			slot(k,-1.4+i*.92,-.7)
		k.box("trim_glow",0,2.25,1.25,3.9,.05,.05)
		k.light(0,1.9,.4,"9be86a",1.4,6)
		k.pop()
		# The cashier, behind bars like everybody else.
		k.push(3.9,.06,2.35,-12)
		k.box("main_wood",0,0,0,1.6,.95,.8)
		k.solid(0,0,0,1.6,2.1,.8)
		k.push(0,.95,.35)
		k.bars(1.6,1.1)
		k.pop()
		k.box("brass",-.3,.95,-.1,.4,.35,.35)
		k.box("main",0,2.05,0,1.7,.07,.95)
		k.words("trim_glow","CASHIER",0,2.24,.42,.2)
		k.pop()
		k.wire(Vector3(-4.8,2.55,-.9),Vector3(2.4,2.55,1.0),.4,.012,"dark","trim_glow")
	if k.since(3):
		# The box upstairs, one glass side, and half a coin in lights.
		k.push(-2.05,2.7,-2.35)
		k.box("grey",0,.0,1.75,6.0,.08,1.2)
		k.solid(0,0,1.75,6,.1,1.2)
		k.railing(Vector3(-2.95,.08,2.3),Vector3(2.95,.08,2.3),"brass",.85)
		k.box("main",0,.08,-1.0,5.6,2.05,.1)
		for x: float in [-2.8,2.8]:
			k.box("main",x,.08,.1,.1,2.05,2.2)
			k.solid(x,0,.1,.12,2.1,2.2)
		for i in 5:
			k.box("brass",-2.75+i*1.375,.08,1.15,.07,2.05,.07)
		k.leaf("glass",[Vector3(-2.75,.1,1.15),Vector3(1.37,.1,1.15),Vector3(1.37,2.1,1.15),Vector3(-2.75,2.1,1.15)])
		k.solid(-.7,0,1.15,4.1,2.1,.1)
		k.box("dark",0,2.13,.15,6.0,.12,2.7)
		k.box("trim_glow",0,2.12,1.52,6.0,.05,.04)
		card_table(k,-.9,-.1,0)
		k.light(-.6,1.8,.2,"ffcf80",1.3,5)
		k.pop()
		k.push(3.55,2.75,-.1)
		coin(k,.95)
		k.pop()
		k.push(4.35,.06,-3.2,180)
		k.ladder(0,0,0,2.6,0,"brass")
		k.pop()
		# The wheel. It is not level.
		k.push(-4.0,.06,2.0,0,4)
		k.rod("main_wood",0,0,0,.18,.8,.3,12)
		k.rod("main_wood",0,.8,0,.62,.14,-1,20)
		for i in 12:
			var a := TAU*i/12
			k.box("red" if i%2 else "dark",cos(a)*.44,.94,sin(a)*.44,.2,.02,.16,-rad_to_deg(a))
		k.rod("brass",0,.94,0,.12,.16,.03,10)
		k.solid(0,0,0,1.0,1,1.0)
		k.pop()


static func card_table(k: BuildWorks, x: float, z: float, yaw: float) -> void:
	k.push(x,.08,z,yaw)
	k.rod("dark",0,0,0,.34,.05,-1,12)
	k.rod("iron",0,.05,0,.06,.7)
	k.rod("main_wood",0,.74,0,.72,.07,-1,18)
	k.rod("green",0,.81,0,.63,.012,-1,18)
	for i in 7:
		k.box("bone" if i%2 else "red",cos(i*1.7)*.4,.824,sin(i*1.7)*.4,.11,.008,.16,i*47)
	for i in 3:
		k.rod(["red","trim","brass"][i],-.1+i*.11,.822,.05,.045,.05+i*.03,-1,8)
	for i in 3:
		var a := TAU*i/3+.4
		k.box("wood",cos(a)*1.05,0,sin(a)*1.05,.38,.45,.38,-rad_to_deg(a))
	k.solid(0,0,0,1.2,.85,1.2)
	k.pop()


static func slot(k: BuildWorks, x: float, z: float) -> void:
	k.push(x,.17,z)
	k.box("dark",0,0,0,.6,.7,.55)
	k.box("red",0,.7,-.05,.6,.85,.45)
	k.box("brass",0,1.55,-.05,.64,.08,.5)
	for i in 3:
		k.box("glow",-.16+i*.16,1.05,.18,.13,.2,.02)
	k.box("brass",0,.72,.24,.4,.05,.14)
	k.tube("steel",Vector3(.33,.95,0),Vector3(.38,1.35,.05),.02,-1,5)
	k.ball("red",Vector3(.38,1.38,.05),Vector3.ONE*.09,0,4,6)
	k.solid(0,0,0,.65,1.6,.55)
	k.pop()


static func coin(k: BuildWorks, r: float) -> void:
	k.tube("main",Vector3(0,r,-.06),Vector3(0,r,.06),r,-1,24)
	k.box("iron",0,-.25,-.1,.12,r,.12)
	for i in 16:
		var a := -.9+TAU*.78*i/16
		var b := -.9+TAU*.78*(i+1)/16
		k.tube("trim_glow",Vector3(cos(a)*r*.86,r+sin(a)*r*.86,.1),Vector3(cos(b)*r*.86,r+sin(b)*r*.86,.1),.04,-1,5,false)
	for i in 3:
		k.ball("trim_glow",Vector3(r*.4,r*(.55+i*.45),.1),Vector3.ONE*.16,0,4,7)
	k.light(0,r,.6,"8fe060",1.2,6)
