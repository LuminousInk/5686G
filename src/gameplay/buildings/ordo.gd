extends RefCounted

# Ordo Machina: chapel gables on a switch room. Dark red board, brass, and coils that never quite stop humming.

static func energy_works(k: BuildWorks, t: int) -> void:
	# Bench shrine: a steep little open house, draped in red.
	k.pad(5.6,4.8,.12,-.6,-1.4,"brick")
	k.push(-.6,.12,-1.5)
	k.room("boards","main_wood",5.0,4.2,2.7,[[-1.55,0,1.55,2.45]],[[-.45,.9,.45,2.1]],[],"tie","tie")
	k.push(0,0,0,90)
	k.gable("oldzinc",4.4,5.2,2.7,2.35,"main","tie","rust",.35)
	k.pop()
	# Brass edging down both slopes and a finial.
	for s: float in [-1.0,1.0]:
		k.beam("trim",Vector3(s*2.95,2.38,2.58),Vector3(0,5.13,2.58),.1,.05)
		k.box("trim",s*1.62,0,2.16,.14,2.5,.14)
	k.box("trim",0,2.43,2.16,3.4,.14,.14)
	k.rod("trim",0,5.05,2.5,.05,.7,.01)
	k.ball("trim",Vector3(0,5.25,2.5),Vector3.ONE*.2)
	k.mark(0,3.35,2.17,1.5)
	# The bench, its cloth, a gun being seen to.
	k.table(0,-1.2,2.6,.9,"tie",0,.95)
	k.box("main_cloth",0,.97,-1.2,1.5,.03,.96)
	k.leaf("main_cloth",[Vector3(-.75,.3,-.7),Vector3(0,.16,-.7),Vector3(.75,.3,-.7),Vector3(.75,1.0,-.71),Vector3(-.75,1.0,-.71)])
	k.beam("steel",Vector3(-.5,1.08,-1.1),Vector3(.45,1.08,-1.05),.09,.12)
	k.box("cold",.1,1.13,-1.08,.3,.03,.05)
	k.coil(-1.8,0,-1.5,2.0,.2)
	k.coil(1.8,0,-1.5,2.0,.2)
	for x: float in [-1.2,-1.0,1.05,1.2]:
		k.candle(x,1.0,-1.35,k.roll(.1,.2))
	k.light(0,2.0,-.8,"cfe0ff",1.6,6)
	k.wire(Vector3(-1.8,2.3,-1.5),Vector3(1.8,2.3,-1.5),.35,.02,"copper")
	k.box("trim",-1.95,.0,.9,.5,1.0,.4)
	k.solid(-1.95,0,.9,.5,1,.4)
	k.pop()
	k.coil(2.85,0,2.1,2.6,.26)
	k.box("brick",2.85,0,2.1,.9,.3,.9)
	k.solid(2.85,0,2.1,.7,2.6,.7)
	k.wire(Vector3(2.85,2.8,2.1),Vector3(1.6,2.7,.7),.25,.02,"copper")
	k.words("trim","HYMN 119",-.6,2.0+.62,.72,.17)
	if k.since(2):
		# Coil house: brass frame, glass front.
		k.pad(2.9,4.3,.12,3.5,-1.65,"brick")
		k.push(3.5,.12,-1.65)
		k.push(0,0,-1.95)
		k.masonry("brick",2.7,2.6)
		k.pop()
		for s: float in [-1.0,1.0]:
			for z: float in [-1.0,.9,1.9]:
				k.box("trim",s*1.3,0,z,.1,2.6,.1)
		for x: float in [-.45,.45]:
			k.box("trim",x,0,1.9,.07,2.6,.07)
		k.box("trim",0,2.5,1.9,2.7,.12,.12)
		k.box("trim",0,.8,1.9,2.6,.06,.06)
		k.leaf("glass",[Vector3(-1.3,0,1.9),Vector3(1.3,0,1.9),Vector3(1.3,2.5,1.9),Vector3(-1.3,2.5,1.9)])
		k.leaf("glass",[Vector3(1.3,0,1.9),Vector3(1.3,0,-1.9),Vector3(1.3,2.5,-1.9),Vector3(1.3,2.5,1.9)])
		k.solid(0,0,1.9,2.7,2.6,.1)
		k.solid(1.3,0,0,.1,2.6,3.9)
		k.slope("oldzinc",3.1,4.4,2.62,.5,"","tie")
		for z: float in [-1.2,-.2,.8]:
			k.coil(.55,0,z,1.8,.24)
		# Cells on charge.
		for n in 3:
			k.box("trim",-.75,.35+n*.55,-.4,.5,.05,2.4)
			for i in 6:
				k.box("dark",-.75,.4+n*.55,-1.4+i*.4,.22,.26,.2)
				k.box("cold",-.63,.5+n*.55,-1.4+i*.4,.02,.06,.1)
		k.light(0,1.9,.4,"cfe0ff",1.3,5)
		k.pop()
	if k.since(3):
		# Twin spires either side of the front, and the round window between.
		for x: float in [-3.45,2.25]:
			k.push(x,0,1.25)
			k.box("brick",0,0,0,.95,3.0,.95)
			k.solid(0,0,0,.95,3,.95)
			k.box("trim",0,3.0,0,1.1,.14,1.1)
			k.push(0,3.14,0)
			k.tower(.7,.7,2.3,"trim",.07,1.15)
			k.pop()
			k.coil(0,3.14,0,3.1,.2)
			k.rod("trim",0,5.44,0,.55,.1,.4,8)
			k.pop()
		k.wire(Vector3(-3.45,6.4,1.25),Vector3(2.25,6.4,1.25),.55,.02,"cold")
		k.push(-.6,3.47,.95)
		k.tube("glow",Vector3(0,0,-.03),Vector3(0,0,-.01),.92,-1,20)
		for i in 4:
			var spoke := Vector3(cos(PI*i/4),sin(PI*i/4),0)*.95
			k.beam("trim",-spoke,spoke,.06)
		k.ball("cold",Vector3.ZERO,Vector3(.4,.4,.16))
		for i in 16:
			var a := TAU*i/16
			var b := TAU*(i+1)/16
			k.tube("trim",Vector3(cos(a)*.95,sin(a)*.95,0),Vector3(cos(b)*.95,sin(b)*.95,0),.07,-1,6,false)
		k.pop()
		for i in 3:
			k.box("brick",-.6,0,1.35+i*.32,3.4,.36-i*.12,.34)
			k.solid(-.6,0,1.35+i*.32,3.4,.36-i*.12,.34)


static func turret_control(k: BuildWorks, t: int) -> void:
	# Relay hut: a container re-boarded in red, racks humming behind the hatch.
	k.pad(6.6,3.6,.1,-.6,-1.7,"slab")
	k.push(-.6,.1,-1.9)
	k.container("main",6.06,[[-2.2,0,-1.2,2.05],[-.3,.85,2.2,1.95]])
	k.door(-1.7,.95,2.0,"trim",95,1.2)
	for i in 5:
		k.box("dark",-.6+i*.62,.17,-.75,.55,1.85,.5)
		for n in 5:
			k.box(["ember","glow","screen"][(i+n)%3],-.75+i*.62+n*.07,1.0+(n%3)*.25,-.49,.045,.03,.01)
			k.box("trim",-.6+i*.62,.4+n*.3,-.495,.48,.02,.015)
	k.solid(.7,0,-.75,3.2,2,.5)
	k.box("trim",.95,.8,1.3,2.7,.06,.5)
	k.box("trim",.4,.86,1.25,.7,.35,.3,0,-14)
	k.box("screen",.4,.93,1.42,.5,.22,.02,0,-14)
	k.lamp(.6,2.15,.3,"glow",1.3,5)
	k.dish(-2.2,2.6,-.2,.75,15,-30,"trim")
	k.pop()
	k.sign_board(.4,2.15,-.58,2.3,.5,"FIRE CONTROL",false,"main","trim")
	for i in 3:
		k.pipe([Vector3(2.55,.1,-1.6+i*.2),Vector3(2.55,2.0+i*.2,-1.6+i*.2),Vector3(1.9,2.4+i*.1,-1.6+i*.2)],.035,"copper")
	k.box("trim",3.2,0,-1.4,1.0,1.4,.6)
	k.solid(3.2,0,-1.4,1,1.4,.6)
	k.box("ember",3.0,1.0,-1.09,.1,.1,.02)
	if t==1:
		k.sign_board(-4.35,.5,.4,.95,.65,"",true)
		k.box("tie",-4.35,0,.35,.09,.6,.09)
	if k.since(2):
		# Upper room behind a wall of screens.
		k.push(-.3,2.72,-1.9)
		k.room("boards","main_wood",4.4,2.9,2.3,[[-1.8,.7,1.0,1.8],[1.25,0,2.05,2.0]],[[-.6,.8,.6,1.6]],[],"tie","tie")
		k.box("dark",-.4,.7,1.36,2.75,1.1,.03)
		for i in 8:
			k.box("screen" if i%3 else "ember",-1.43+(i%4)*.68,.77+(i/4)*.52,1.385,.58,.42,.02)
		k.box("trim",-.4,1.82,1.52,3.0,.08,.3)
		k.slope("oldzinc",4.9,3.5,2.35,.4,"rust","tie")
		k.mark(0,.35,1.48,.75)
		k.pop()
		k.push(1.55,2.72,-.1)
		k.box("tie",0,-.09,0,2.0,.08,1.0)
		k.solid(0,-.09,0,2,.08,1)
		k.pop()
		k.push(4.65,0,.0,180)
		k.stairs(2.6,2.62,.85,"tie")
		k.pop()
		# Brass choir desk at the foot of it all.
		k.push(-3.6,0,1.9,18)
		k.box("trim",0,0,0,1.5,.8,.7)
		k.box("trim",0,.8,-.05,1.5,.14,.6,0,18)
		k.solid(0,0,0,1.5,.95,.7)
		for i in 12:
			k.rod("ember" if i%4==0 else "brass",-.6+i*.11,.93,-.02,.025,.06,-1,6)
		k.pop()
		k.wire(Vector3(-3.6,.8,1.6),Vector3(-2.5,2.6,-.7),.2,.03,"copper")
	if k.since(3):
		# The mast.
		k.push(3.7,0,-2.6)
		k.box("slab",0,0,0,2.0,.3,2.0)
		k.tower(1.3,1.3,9.6,"steel",.1,1.2)
		k.push(0,5.6,0)
		k.box("steel",0,0,0,1.9,.08,1.9)
		k.pop()
		k.dish(0,5.7,.85,.7,20,-20,"trim")
		k.dish(-.9,7.2,.3,.5,-70,-15,"trim")
		k.dish(.8,7.9,.4,.5,60,-15,"trim")
		k.dish(0,9.2,.4,.62,-10,-45,"trim")
		k.rod("steel",0,9.6,0,.04,2.2)
		k.ball("alarm",Vector3(0,11.85,0),Vector3.ONE*.26)
		k.ladder(0,.3,.68,9.0,0,"iron")
		k.pop()
		for i in 5:
			k.wire(Vector3(3.2,8.8-i*.9,-2.1),Vector3(-2.3+i*.9,5.2,-1.6),.5+i*.08,.018,"copper")
