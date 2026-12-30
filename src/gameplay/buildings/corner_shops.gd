extends RefCounted

# Three more for the plots round the turntable: Wattz's shop, the Comanches' tyre works, the yard's dining car.
const Wattz := preload("res://gameplay/buildings/wattz.gd")
const Yard := preload("res://gameplay/buildings/yard.gd")

static func wattz_showroom(k: BuildWorks, t: int) -> void:
	k.pad(9.4,6.6,.12,0,-.4)
	k.push(0,.12,0)
	Wattz.cell(k,-1.9,-1.6,5.0,true)
	# Radios in the window, one of them on.
	for i in 5:
		k.box("white",-4.0+i*.8,0,-.55,.6,.8,.5)
		radio(k,-4.0+i*.8,.8,-.5,["red","trim","main","white","ochre"][i],i==2)
	k.solid(-2.4,0,-.55,3.9,.9,.5)
	k.table(-2.2,-2.3,2.0,.6,"white",0,.95)
	k.box("dark",-1.7,.98,-2.3,.4,.3,.3)
	k.sign_board(-1.9,2.95,.35,4.4,.8,"WATTZ",true)
	k.crate(2.0,-2.6,.8,0,6,"main")
	k.crate(2.05,-2.6,.55,.8,-12,"white")
	k.push(-3.6,0,1.9,-14,-8)
	k.box("trim",0,0,0,.85,1.1,.05)
	k.words("dark","SALE",0,.78,.04,.26)
	k.words("dark","ENDS SOON",0,.4,.04,.12)
	k.pop()
	if k.since(2):
		# Repairs, at a counter under its own canopy.
		k.push(2.75,0,-1.7)
		k.room("lying","main",3.2,3.0,2.5,[[-1.2,1.0,1.2,2.1]],[],[],"")
		k.box("white",0,.95,1.6,2.7,.08,.6)
		k.push(0,2.35,1.55)
		k.awning("trim_cloth",3.1,1.1,.35,0,"white")
		k.pop()
		k.box("steel",0,2.5,0,3.5,.1,3.4)
		k.solid(0,2.5,0,3.5,.1,3.4)
		k.shelves(0,-1.1,2.4,0,4,"steel",0,["main","trim","dark","steel"])
		k.box("steel",-.6,1.03,1.55,.4,.25,.3)
		k.box("screen",-.6,1.08,1.71,.28,.16,.02)
		k.lamp(0,2.2,.3,"cold",1.3,6)
		k.pop()
		k.words("trim","REPAIRS",2.75,2.44,-.08,.18)
		# Aerial mast on the back of the roof.
		k.push(3.7,2.6,-2.6)
		k.rod("steel",0,0,0,.05,3.0)
		for i in 4:
			k.tube("zinc",Vector3(-.55+i*.09,1.5+i*.4,0),Vector3(.55-i*.09,1.5+i*.4,0),.018,-1,5)
		k.ball("alarm",Vector3(0,3.05,0),Vector3.ONE*.12,0,4,6)
		k.pop()
	if k.since(3):
		# The big sign: rising bars in lights, a dish, and a window up top nobody can reach.
		k.push(-1.9,2.85,-1.9)
		k.tower(3.6,1.2,.9,"steel",.08,.9)
		k.box("main",0,.9,0,4.4,2.0,.3)
		k.solid(0,.9,0,4.4,2,.3)
		for i in 7:
			var tall := .35+1.15*(1-absf(i-3)/3.6)
			k.box("trim_glow",-1.35+i*.45,1.05,.18,.26,tall,.05)
		k.box("white",0,.92,.18,3.6,.07,.05)
		k.light(0,2.0,1.2,"ffd860",1.4,8)
		k.pop()
		k.dish(2.3,2.6,-1.4,.95,25,-32)
		for i in 3:
			k.push(1.4+i*1.25,0,1.75)
			k.box("white",0,0,0,.8,.55,.6)
			k.box("main",0,.55,0,.72,.68,.5)
			k.box("screen",0,.64,.26,.56,.46,.02)
			k.solid(0,0,0,.8,1.25,.6)
			k.pop()
		k.light(2.6,1.1,2.4,"8fe0a0",.9,4)
	k.pop()


static func radio(k: BuildWorks, x: float, y: float, z: float, fin: String, on: bool) -> void:
	k.box(fin,x,y,z,.44,.3,.22)
	k.box("dark",x-.09,y+.05,z+.115,.22,.2,.01)
	k.box("glow" if on else "bone",x+.12,y+.17,z+.115,.12,.07,.015)
	k.tube("dark",Vector3(x+.12,y+.09,z+.11),Vector3(x+.12,y+.09,z+.14),.035,-1,8)


static func tyre_works(k: BuildWorks, t: int) -> void:
	k.pad(9.4,7.0,.08,0,-.2)
	k.push(0,.08,0)
	# Lean-to with a vat under it.
	k.push(-2.2,0,-1.7)
	for row in [[0,-1.6,180,4.6],[-2.3,0,-90,3.2]]:
		k.push(row[0],0,row[1],row[2])
		k.tin("main",row[3],2.6,[],"rust")
		k.frame("tie",row[3],2.6)
		k.pop()
	for x: float in [-2.2,2.2]:
		k.box("tie",x,0,1.7,.15,2.9,.15)
		k.solid(x,0,1.7,.17,2.9,.17)
	k.push(0,0,.05)
	k.slope("oldzinc",5.0,3.8,2.95,-.35,"rust","tie",false)
	k.pop()
	vat(k,-.6,-.3)
	k.pop()
	k.push(-2.2,2.98,.12,0,-5)
	k.sign_board(0,0,0,3.4,.75,"TYRE WORKS",true)
	k.pop()
	for row in [[-4.1,1.3,6],[-3.1,1.6,4],[-4.0,2.4,3],[1.0,-2.9,7],[2.0,-2.8,5],[1.4,-2.0,3]]:
		k.tyres(row[0],row[1],row[2],.45)
	k.barrel(.7,-.9,"dark")
	k.barrel(.75,-.15,"trim")
	if k.since(2):
		# The press: two plates, four columns, a tyre between them; rollers out to the front.
		k.push(3.0,0,-1.4)
		for x: float in [-.75,.75]:
			for z: float in [-.75,.75]:
				k.rod("steel",x,0,z,.09,2.5)
		k.box("trim",0,0,0,1.9,.55,1.9)
		k.box("trim",0,1.45,0,1.8,.35,1.8)
		k.box("dark",0,2.45,0,1.9,.3,1.9)
		k.rod("zinc",0,1.8,0,.24,.7)
		k.tyre(0,.72,0,.6)
		k.box("ember",0,.56,0,1.1,.02,1.1)
		k.solid(0,0,0,1.9,2.7,1.9)
		k.light(0,1.1,1.3,"ff9a4a",1.0,5)
		k.pop()
		k.conveyor(Vector3(3.0,.62,-.3),Vector3(3.0,.5,2.6),.95)
		for i in 3:
			k.tyre(3.0,.75-i*.03,.35+i*.95,.4)
		k.pipe([Vector3(2.2,2.6,-1.6),Vector3(.8,2.85,-2.2),Vector3(-1.2,2.2,-2.2)],.07,"rust")
	if k.since(3):
		vat(k,-3.9,-1.9)
		k.stack_pipe(-.2,0,-3.0,.32,6.4,"rust",false)
		k.solid(-.2,0,-3.0,.7,6.4,.7)
		# An arch of tyres over the way in, the biggest one at the top.
		for i in 11:
			var a := PI*i/10
			k.push(-1.0+cos(a)*1.75,.35+sin(a)*2.65,2.75,0,0,rad_to_deg(a))
			k.tyre(0,0,0,.42,true)
			k.pop()
		for s: float in [-1.0,1.0]:
			k.solid(-1.0+s*1.75,0,2.75,.8,1.8,.8)
		k.push(-1.0,3.35,2.75)
		k.tyre(0,0,.0,.7,false,90)
		k.mark(0,0,.3,.72)
		k.pop()
		k.box("yellow",1.25,0,2.9,.12,1.5,.12)
		k.box("yellow",1.25,1.2,2.95,1.0,.5,.04)
		k.words("dark","NO SMOKING",1.25,1.45,2.98,.12)


static func vat(k: BuildWorks, x: float, z: float) -> void:
	k.push(x,0,z)
	k.rod("brick",0,0,0,.92,.5,-1,16)
	k.box("ember",0,.08,.9,.6,.3,.08)
	k.rod("iron",0,.5,0,.8,1.0,.9,18)
	k.rod("trim",0,1.36,0,.93,.09,-1,18)
	k.rod("rubber",0,1.47,0,.82,.04,-1,18)
	for i in 5:
		k.ball("rubber",Vector3(cos(i*2.1)*.45,1.5,sin(i*2.1)*.45),Vector3(.24,.12,.24),0,4,7)
	k.beam("wood",Vector3(.2,1.2,.1),Vector3(.75,2.4,.5),.06)
	k.solid(0,0,0,1.6,1.5,1.6)
	k.light(0,.5,1.3,"ff8a3c",.9,4)
	k.pop()


static func dining_car(k: BuildWorks, t: int) -> void:
	# The car on its own wheels, along the back of the plot.
	for z: float in [-2.75,-1.35]:
		k.box("iron",0,.02,z,9.4,.14,.09)
	for i in 14:
		k.box("tie",-4.5+i*.69,-.04,-2.05,.24,.1,2.5)
	k.push(0,0,-2.05)
	for x: float in [-3.1,3.1]:
		k.push(x,0,0,90)
		for s: float in [-.55,.55]:
			for w: float in [-.7,.7]:
				k.tube("iron",Vector3(w-.05,.5,s),Vector3(w+.05,.5,s),.36,-1,16)
			k.tube("steel",Vector3(-.8,.5,s),Vector3(.8,.5,s),.05,-1,7)
		k.pop()
		k.box("dark",x,.45,0,1.9,.2,1.3)
	k.box("dark",0,.78,0,8.8,.18,2.4)
	k.solid(0,0,0,8.8,1.0,2.4)
	k.push(0,.96,0)
	var holes := []
	for i in 6:
		if i!=3:
			holes.append([-3.95+i*1.38,.95,-2.95+i*1.38,1.85])
		else:
			holes.append([.2,0,1.1,2.0])
	for turn: float in [0.0,180.0]:
		k.push(0,0,0,turn)
		k.push(0,0,1.17)
		k.boards("main",8.7,2.2,holes if turn==0 else [],true)
		for i in 6:
			if i!=3 and turn==0:
				k.window(-3.45+i*1.38,.95,1.0,.9,"trim_wood",1,.02,true)
		k.box("bone",0,.55,.05,8.7,.28,.03) if turn else k.box("bone",-2.35,.55,.05,4.0,.28,.03)
		k.box("trim",0,2.02,.05,8.7,.1,.03)
		k.pop()
		k.pop()
	k.box("bone",2.95,.55,1.22,2.8,.28,.03)
	for x: float in [-4.35,4.35]:
		k.push(x,0,0,90 if x>0 else -90)
		k.boards("main",2.3,2.2,[],true)
		k.pop()
		k.solid(x,0,0,.12,2.2,2.3)
	k.words("dark","DINING CAR",-2.35,.69,1.24,.2)
	k.mark(2.95,2.4,1.3,.5)
	k.push(0,2.2,0)
	k.vault("zinc",9.0,2.6,0,.55,8)
	k.pop()
	k.box("wood",-1.2,0,-.35,4.4,1.0,.5)
	k.box("zinc",-1.2,1.0,-.35,4.5,.05,.6)
	k.lamp(-2.2,1.95,0,"glow",1.4,6)
	k.lamp(2.4,1.95,0,"glow",1.2,6)
	k.pop()
	k.pop()
	k.push(.65,0,-.35)
	for i in 3:
		k.box("wood",0,.0,.55-i*.3,1.3,.3*(i+1),.3)
		k.solid(0,0,.55-i*.3,1.3,.3*(i+1),.3)
	k.pop()
	k.barrel(-4.3,-.3,"rust")
	if k.since(2):
		# A deck in front with tables, under a string of bulbs.
		k.push(-2.4,0,1.4)
		for i in 12:
			k.box("wood",-2.05+i*.37,.0,0,.35,.22,3.0)
		k.solid(0,0,0,4.5,.22,3.0)
		for row in [[-1.2,-.5],[.9,.2],[-.9,.95]]:
			k.push(row[0],.22,row[1])
			k.rod("iron",0,0,0,.05,.72)
			k.rod("trim_wood",0,.72,0,.42,.05,-1,14)
			k.rod("white",.12,.77,.05,.1,.03,-1,10)
			k.rod("red",-.12,.77,-.1,.035,.14,-1,7)
			for s: float in [-.72,.72]:
				k.rod("main_wood",s,0,.1,.17,.45,-1,10)
			k.solid(0,0,0,.7,.8,.7)
			k.pop()
		k.railing(Vector3(-2.2,.22,1.45),Vector3(2.2,.22,1.45),"wood",.85)
		k.pop()
		for x: float in [-4.7,0.0]:
			k.rod("tie",x,0,3.0,.06,3.1)
			k.solid(x,0,3.0,.14,3.1,.14)
			k.wire(Vector3(x,3.05,3.0),Vector3(x*.8,3.35,-.85),.4,.012,"dark","glow")
		k.wire(Vector3(-4.7,3.05,3.0),Vector3(0,3.05,3.0),.4,.012,"dark","glow")
		k.light(-2.4,2.6,1.4,"ffc070",1.4,7)
	if k.since(3):
		# Up the stair to the roof: a floor, a bar, a rail and the wheel in lights.
		k.push(-1.2,3.75,-2.05)
		for i in 15:
			k.box("grey",-2.8+i*.4,0,0,.38,.07,2.3)
		k.solid(0,0,0,6.0,.1,2.3)
		k.railing(Vector3(-3.0,.07,1.12),Vector3(1.7,.07,1.12),"wood",.85)
		k.railing(Vector3(-3.0,.07,-1.12),Vector3(3.0,.07,-1.12),"wood",.85)
		k.box("main_wood",-1.4,.07,-.3,2.2,.95,.5)
		k.box("zinc",-1.4,1.02,-.3,2.3,.05,.62)
		k.solid(-1.4,0,-.3,2.2,1.05,.5)
		k.push(-1.4,2.15,-1.05)
		k.awning("trim_cloth",2.6,1.6,.3,0,"canvas")
		k.pop()
		for x: float in [-2.65,-.15]:
			k.box("wood",x,.07,-1.05,.09,2.1,.09)
		k.push(1.6,.07,-.85)
		k.box("iron",0,0,0,.1,.7,.1)
		for i in 18:
			var a := TAU*i/18
			var b := TAU*(i+1)/18
			k.tube("trim_glow",Vector3(cos(a)*.8,1.45+sin(a)*.8,0),Vector3(cos(b)*.8,1.45+sin(b)*.8,0),.05,-1,6,false)
		for i in 4:
			var arm := Vector3(cos(PI*i/4),sin(PI*i/4),0)*.78
			k.tube("trim",Vector3(0,1.45,0)-arm,Vector3(0,1.45,0)+arm,.035,-1,6,false)
		k.light(0,1.5,.8,"ffc258",1.3,7)
		k.pop()
		k.pop()
		k.push(4.55,0,-.35,180)
		k.stairs(3.0,3.8,.8,"wood")
		k.pop()
		Yard.wheels(k,3.0,2.3,12)
