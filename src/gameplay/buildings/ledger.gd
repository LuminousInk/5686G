extends RefCounted

# Half-Life Syndicate: containers piled up by people who never paid for one. Green light, awnings, washing, prices.

static func trading_post(k: BuildWorks, t: int) -> void:
	k.push(-1.3,0,-2.2)
	k.container("teal",6.06,[[-2.6,.95,.9,2.2],[1.5,0,2.4,2.05]])
	k.box("wood",-.85,.93,1.35,3.7,.06,.65)
	k.solid(-.85,0,1.4,3.6,1,.5)
	for i in 9:
		k.box("wood" if i%3 else "main_wood",-2.5+i*.41,0,1.55,.4,.92,.03)
	k.shelves(-1.7,-.85,1.7,0,4,"wood",.17,["trim","red","canvas","yellow","blue"])
	k.shelves(.2,-.85,1.7,0,4,"wood",.17,["canvas","wood","brass","green"])
	k.push(-.85,2.42,1.2)
	k.awning("main_cloth",3.9,1.35,.5,0,"trim_cloth")
	k.pop()
	k.lamp(-1.6,2.1,.2,"trim_glow",0)
	k.lamp(.0,2.1,.2,"glow",1.4,5)
	# Goods on the counter: a scale, tins, a jar of caps.
	k.box("brass",-2.2,.99,1.35,.34,.05,.22)
	k.rod("brass",-2.2,1.04,1.35,.02,.3)
	k.box("brass",-2.2,1.32,1.35,.5,.02,.03)
	for i in 5:
		k.rod(["red","trim","zinc"][i%3],-1.5+i*.17,.99,1.4,.06,.14,-1,8)
	k.rod("glass",.2,.99,1.4,.09,.24,-1,10)
	k.pop()
	k.crate(2.65,-.35,.8,0,10)
	k.crate(2.55,-.4,.6,.8,-14,"main_wood")
	k.sack(3.3,0,.35,30)
	k.sack(3.35,.17,.3,-10)
	k.barrel(-4.55,-.2,"trim")
	k.push(-2.15,2.62,-.9 if t==1 else .03,0,-5)
	k.sign_board(0,0,0,3.0,.65,"TRADING POST",false,"main","trim")
	k.pop()
	# The slate everybody argues with.
	k.push(2.2,0,2.3,-20,-10)
	k.box("wood",0,0,0,.8,1.25,.05)
	k.box("dark",0,.32,.03,.68,.85,.02)
	k.words("bone","TODAY",0,1.02,.045,.12)
	k.words("bone","SCRAP  4",0,.8,.045,.09)
	k.words("bone","WATER  9",0,.62,.045,.09)
	k.words("bone","ADVICE  40",0,.44,.045,.09)
	k.pop()
	if t==1:
		k.sign_board(3.9,.8,-1.2,1.1,.75,"",true)
		k.box("tie",3.9,0,-1.25,.09,.9,.09)
	if k.since(2):
		k.push(-.9,2.6,-2.3)
		k.container("ochre",6.06,[[-2.4,.75,-.4,1.85],[.4,0,1.3,2.05],[1.7,.8,2.6,1.7]])
		k.window(-1.4,.88,2.0,1.1,"trim",4,1.2,true)
		k.door(.85,.85,2.0,"main",100,1.2,.13)
		k.mark(0,1.35,1.32,.72)
		k.table(-1.4,.1,1.6,.7,"wood")
		k.lamp(-.4,2.1,.2,"glow",1.2,5)
		k.pop()
		# Landing and the outside stair.
		for i in 9:
			k.box("grey",-3.55+i*.8,2.55,-.55,.78,.05,1.1)
		k.solid(-.35,2.5,-.55,7.2,.1,1.1)
		k.railing(Vector3(-3.9,2.6,-.05),Vector3(1.9,2.6,-.05),"wood")
		for x: float in [-3.8,1.8]:
			k.box("wood",x,0,-.05,.12,2.55,.12)
			k.solid(x,0,-.05,.14,2.5,.14)
		k.push(4.75,0,-.55,180)
		k.stairs(2.6,2.55,.9,"wood")
		k.pop()
		# Neon coin with a bite out of it.
		k.push(3.5,3.55,-2.0,18)
		k.box("steel",0,-.95,0,.09,1.1,.09)
		k.tube("main",Vector3(0,.72,-.06),Vector3(0,.72,.06),.8,-1,22)
		for i in 15:
			var a := -.9+TAU*.78*i/15
			var b := -.9+TAU*.78*(i+1)/15
			k.tube("trim_glow",Vector3(cos(a)*.68,.72+sin(a)*.68,.1),Vector3(cos(b)*.68,.72+sin(b)*.68,.1),.03,-1,5,false)
		for i in 3:
			k.ball("trim_glow",Vector3(.32,.38+i*.34,.1),Vector3.ONE*.13,0,4,7)
		k.pop()
		k.light(3.2,4.3,-1.0,"8fe060",1.0,6)
		washing(k,Vector3(-4.0,4.3,.1),Vector3(1.8,4.2,.1))
	if k.since(3):
		k.push(1.3,5.2,-2.25,5)
		k.container("oxide",6.06,[[-2.6,.7,-.6,1.9],[.3,0,1.2,2.05]])
		k.window(-1.6,.83,2.0,1.2,"trim",4,1.2,true)
		k.door(.75,.85,2.0,"main",70,1.2,.13)
		k.sign_board(-.9,2.62,.9,3.6,.8,"NIGHT MARKET",true,"main","trim_glow")
		k.lamp(-.6,2.1,.3,"glow",1.2,5)
		k.pop()
		for z: float in [-3.3,-1.2]:
			k.box("rust",4.1,0,z,.2,5.2,.2)
			k.solid(4.1,0,z,.22,5.2,.22)
		k.beam("rust",Vector3(4.1,.4,-3.3),Vector3(4.1,4.8,-1.2),.08)
		k.beam("rust",Vector3(4.1,4.8,-3.3),Vector3(4.1,.4,-1.2),.08)
		k.ladder(2.6,2.6,-.95,2.7,0,"iron")
		k.push(-2.9,5.25,-2.2)
		k.awning("trim_cloth",2.2,1.9,.4,0,"main_cloth")
		k.pop()
		# Strings of bulbs out to two poles.
		for x: float in [-4.6,2.9]:
			k.rod("tie",x,0,3.4,.06,3.6)
			k.solid(x,0,3.4,.14,3.6,.14)
			k.wire(Vector3(x,3.5,3.4),Vector3(-.6+x*.5,5.1,-1.0),.6,.01,"dark","glow")
		k.wire(Vector3(-4.6,3.5,3.4),Vector3(2.9,3.5,3.4),.5,.01,"dark","trim_glow")
		# The till sits in a cage.
		k.push(-3.6,0,1.9)
		k.box("wood",0,0,0,1.5,.95,.8)
		k.solid(0,0,0,1.5,1,.8)
		k.push(0,.95,.35)
		k.bars(1.5,1.1)
		k.pop()
		k.box("brass",0,.95,-.05,.45,.35,.35)
		k.box("main",0,2.05,0,1.6,.06,.9)
		k.words("trim","CASHIER",0,2.2,.4,.16)
		k.pop()
		k.table(.3,2.3,1.6,.8,"wood",8)
		for i in 7:
			k.box(["trim","brass","dark","red"][i%4],-.3+i*.2,.87,2.3+k.roll(-.2,.2),k.roll(.1,.2),k.roll(.05,.2),.14,k.roll(0,90))


static func washing(k: BuildWorks, from: Vector3, to: Vector3) -> void:
	k.wire(from,to,.14,.008,"canvas")
	for i in 7:
		var x := lerpf(from.x,to.x,.1+i*.125)
		var y := lerpf(from.y,to.y,.1+i*.125)-.1
		var w := k.roll(.35,.6)
		var h := k.roll(.4,.85)
		k.leaf(["canvas","blue","red","canvas","burlap"][i%5],[Vector3(x-w*.5,y-h,from.z+.03),Vector3(x+w*.5,y-h*.96,from.z-.02),Vector3(x+w*.5,y,from.z),Vector3(x-w*.5,y,from.z)])


static func mercenary_quarters(k: BuildWorks, t: int) -> void:
	# A saloon with gun ports where the windows ought to be.
	k.pad(6.6,5.6,.14,-1.2,-.9,"tie")
	k.push(-1.2,.14,-1.6)
	k.room("lying","main_wood",6.0,4.0,2.8,[[-1.9,0,-.7,2.15],[.3,1.0,1.9,1.85]],[[-1.1,1.4,-.4,1.65],[.4,1.4,1.1,1.65]],[],"tie")
	# Batwing doors.
	for s: float in [-1.0,1.0]:
		k.push(-1.3+s*.58,.55,2.05,28*s)
		k.box("trim_wood",-s*.27,0,0,.52,1.05,.04)
		for i in 4:
			k.box("tie",-s*.27,.14+i*.22,.02,.42,.07,.03)
		k.pop()
	k.window(1.1,1.0,1.6,.85,"trim_wood",3,2.02,false)
	# Bar, stools, bottles.
	k.box("tie",1.2,0,-.6,2.8,1.05,.5)
	k.box("wood",1.2,1.05,-.6,3.0,.06,.68)
	k.solid(1.2,0,-.6,3,1.1,.6)
	for i in 4:
		k.rod("tie",.1+i*.72,0,.15,.16,.7,-1,10)
	k.shelves(1.2,-1.75,2.8,0,4,"tie",0,["green","brass","red","trim"])
	k.bunk(-2.1,-1.35,0,"burlap")
	k.lamp(1.0,2.35,0,"trim_glow",0)
	k.lamp(-1.0,2.35,.5,"glow",1.4,6)
	k.pop()
	# False front and porch.
	k.push(-1.2,2.9,.5)
	k.boards("main_wood",6.3,1.5 if t==1 else .5,[],false,"tie")
	if t==1:
		k.sign_board(0,.45,.06,4.2,.8,"GUNS FOR HIRE",true,"main","trim")
	k.pop()
	k.push(-1.2,.14,1.15)
	k.slope("oldzinc",6.4,1.5,2.35,.35,"rust","tie",false)
	for x: float in [-3.0,-1.0,1.0,3.0]:
		k.box("tie",x,0,.65,.12,2.3,.12)
		k.solid(x,0,.65,.14,2.3,.14)
	k.pop()
	if t==1:
		k.push(-1.2,2.94,-1.6)
		k.slope("oldzinc",6.2,4.3,.0,.35,"rust","tie",false)
		k.pop()
	# What a rifle costs today.
	k.push(3.1,0,1.7,-14,-8)
	k.box("tie",0,0,0,1.1,1.6,.06)
	k.box("dark",0,.4,.035,.98,1.1,.02)
	k.words("bone","WAGES",0,1.36,.05,.15)
	k.words("bone","PISTOL  10",0,1.1,.05,.1)
	k.words("bone","RIFLE  18",0,.9,.05,.1)
	k.words("bone","SOBER  28",0,.7,.05,.1)
	k.pop()
	k.barrel(2.6,-.2)
	k.table(3.7,.2,1.0,1.0,"tie")
	if k.since(2):
		# Upper floor, set back behind a balcony.
		k.push(-1.2,2.98,-2.1)
		k.box("tie",0,-.05,.5,6.3,.06,4.0)
		k.solid(0,-.08,.5,6.3,.1,4)
		k.room("lying","main_wood",5.8,2.9,2.4,[[-2.3,.9,-1.3,1.8],[-.5,0,.4,2.05],[1.2,.9,2.2,1.8]],[[-.5,1.2,.5,1.5]],[],"tie")
		k.window(-1.8,.9,1.0,.9,"trim_wood",2,1.47,true)
		k.window(1.7,.9,1.0,.9,"trim_wood",2,1.47,true)
		k.door(-.05,.85,2.0,"trim_wood",60,1.47)
		if t==2:
			k.slope("oldzinc",6.3,3.5,2.42,.5,"rust","tie")
		k.railing(Vector3(-3.05,0,2.45),Vector3(3.05,0,2.45),"tie")
		k.sign_board(0,.42,2.52,3.6,.72,"GUNS FOR HIRE",true,"main","trim")
		k.pop()
		k.push(4.8,0,-.55,180)
		k.stairs(2.7,2.95,.9,"tie")
		k.pop()
		# Ammunition cage.
		k.push(3.55,0,-2.7)
		k.box("slab",0,0,0,2.3,.1,1.9)
		for row in [[0,.95,0,2.2],[0,-.95,0,2.2],[1.1,0,90,1.9],[-1.1,0,90,1.9]]:
			k.push(row[0],.1,row[1],row[2])
			k.bars(row[3],2.1)
			k.pop()
		k.box("oldzinc",0,2.2,0,2.4,.05,2.1)
		k.crate(-.4,-.3,.75,.1,5,"green")
		k.crate(.5,-.35,.65,.1,-9,"green")
		k.crate(-.35,-.3,.5,.85,20,"main")
		k.pop()
		# The ring, where disputes go.
		k.push(-3.3,0,2.85)
		k.box("canvas",0,0,0,2.6,.14,1.7)
		for x: float in [-1.25,1.25]:
			for z: float in [-.8,.8]:
				k.rod("trim",x,0,z,.05,1.15)
		for y: float in [.55,.85,1.1]:
			for z: float in [-.8,.8]:
				k.tube("canvas",Vector3(-1.25,y,z),Vector3(1.25,y,z),.018,-1,5,false)
			for x: float in [-1.25,1.25]:
				k.tube("canvas",Vector3(x,y,-.8),Vector3(x,y,.8),.018,-1,5,false)
		k.pop()
	if k.since(3):
		# Rooftop bar behind steel plate.
		k.push(-1.2,5.4,-2.1)
		k.box("tie",0,0,0,6.2,.1,3.3)
		k.solid(0,0,0,6.2,.1,3.3)
		for i in 6:
			k.box(["steel","rust","dark"][i%3],-2.55+i*1.02,.1,1.55,1.0,k.roll(.75,1.15),.06,0,k.roll(-4,4))
		k.solid(0,0,1.55,6.1,1,.1)
		for s: float in [-3.0,3.0]:
			for i in 3:
				k.box(["rust","steel"][i%2],s,.1,-1.0+i*1.0,.06,k.roll(.7,1.1),.98)
			k.solid(s,0,0,.1,1,3)
		for x: float in [-1.6,1.8]:
			for z: float in [-1.4,1.2]:
				k.box("tie",x,.1,z,.1,2.3,.1)
		k.push(.1,.1,-.1)
		k.slope("oldzinc",4.0,3.2,2.25,.35,"rust","tie",false)
		k.pop()
		k.box("tie",.1,.1,-.3,2.6,1.0,.45)
		k.box("wood",.1,1.1,-.3,2.8,.06,.6)
		k.shelves(.1,-1.3,2.6,0,3,"tie",.1,["green","brass","trim"])
		k.words("trim_glow","LAST CALL",.1,1.95,1.45,.34)
		k.light(.1,1.9,.5,"9fe070",1.3,6)
		k.pop()
		k.wire(Vector3(-4.2,7.6,-.7),Vector3(3.0,4.2,.6),.5,.01,"dark","trim_glow")
