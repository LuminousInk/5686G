extends RefCounted

# Order of the Ashen Rose: limewashed stone, clay tile, clean canvas, iron roses. Candles, always.

static func field_hospital(k: BuildWorks, t: int) -> void:
	# Ridge tent on a board floor.
	k.push(-2.75,0,-1.2)
	k.box("grey",0,0,0,4.2,.12,5.0)
	k.solid(0,0,0,4.2,.12,5)
	for s: float in [-1.0,1.0]:
		for i in 5:
			var a := -2.5+i
			for row in [[Vector2(2.05,1.15),Vector2(1.05,1.95)],[Vector2(1.05,1.95),Vector2(0,3.0)]]:
				var p := [Vector3(s*row[0].x,row[0].y,a+1),Vector3(s*row[0].x,row[0].y,a),Vector3(s*row[1].x,row[1].y,a),Vector3(s*row[1].x,row[1].y,a+1)]
				if s<0:
					p = [p[1],p[0],p[3],p[2]]
				k.leaf("canvas",p)
			var q := [Vector3(s*2.0,.12,a+1),Vector3(s*2.0,.12,a),Vector3(s*2.05,1.17,a),Vector3(s*2.05,1.17,a+1)]
			k.leaf("canvas",q)
			k.tube("sack",Vector3(s*2.05,1.17,a+.5),Vector3(s*2.55,.02,a+.5),.01,-1,4,false)
		k.solid(s*2.02,0,0,.12,1.6,5)
		# Flaps tied back.
		k.leaf("canvas",[Vector3(s*2.05,.12,2.52),Vector3(s*1.2,.12,2.55),Vector3(s*.6,1.5,2.53),Vector3(0,3.0,2.5),Vector3(s*1.05,1.95,2.5),Vector3(s*2.05,1.15,2.5)])
	k.leaf("canvas",[Vector3(2.05,.12,-2.5),Vector3(-2.05,.12,-2.5),Vector3(-2.05,1.15,-2.5),Vector3(-1.05,1.95,-2.5),Vector3(0,3.0,-2.5),Vector3(1.05,1.95,-2.5),Vector3(2.05,1.15,-2.5)])
	for z: float in [-2.45,0,2.45]:
		k.rod("wood",0,.1,z,.045,3.0)
	k.tube("wood",Vector3(0,2.98,-2.6),Vector3(0,2.98,2.6),.035,-1,7)
	for z: float in [-1.6,.1]:
		k.bunk(-1.0,z,90,"trim_cloth",1)
		k.bunk(1.0,z,90,"canvas",1)
	k.lamp(0,2.5,.6,"glow",1.4,6)
	# The rose on both slopes.
	k.mark(1.5,1.62,.3,1.5,90,-39)
	k.mark(-1.5,1.62,.3,1.5,-90,-39)
	k.pop()
	k.push(-.1,0,2.2,-8)
	k.table(0,0,1.1,.55,"white")
	k.box("trim",-.2,.87,0,.4,.22,.28)
	k.box("canvas",.3,.87,0,.3,.08,.35)
	k.pop()
	k.rod("zinc",-4.4,0,2.4,.2,.4,.24,12)
	k.push(-2.75,0,3.45)
	k.sign_board(0,.5,0,1.5,.45,"AID",true,"main","trim")
	k.box("wood",0,0,-.04,.08,.55,.06)
	k.pop()
	if t==1:
		k.crate(1.2,-1.0,.8,0,8,"white")
		k.crate(1.25,-1.0,.55,.8,-14,"white")
		k.crate(2.1,-1.2,.7,0,-5,"white")
	if k.since(2):
		# The ward.
		k.pad(5.2,4.8,.16,2.25,-1.6,"stone")
		k.push(2.25,.16,-1.7)
		k.room("masonry","plaster",4.6,4.2,2.9,[[-.6,0,.6,2.2],[-1.9,1.0,-1.1,2.0],[1.1,1.0,1.9,2.0]],[[-1.2,1.0,-.4,2.0],[.4,1.0,1.2,2.0]])
		k.door(0,1.1,2.15,"trim_wood",85,2.12)
		k.window(-1.5,1.0,.8,1.0,"trim_wood",2,2.12,true)
		k.window(1.5,1.0,.8,1.0,"trim_wood",2,2.12,true)
		tiles(k,4.9,4.6,2.9,1.25)
		for z: float in [-1.2,.4]:
			k.bunk(-1.6,z,90,"trim_cloth",1)
			k.bunk(1.6,z,90,"trim_cloth",1)
		k.shelves(0,-1.85,1.6,0,4,"white",0,["white","trim","canvas","brass"])
		k.lamp(0,2.5,0,"glow",1.5,6)
		k.pop()
		k.sign_board(2.25,2.42,.65,1.2,.42,"WARD",false,"main","trim")
	if k.since(3):
		# Arcade along the front.
		k.pad(5.2,2.0,.16,2.25,1.75,"stone")
		k.push(2.25,.16,2.5)
		for x: float in [-2.35,-.8,.8,2.35]:
			k.box("plaster",x,0,0,.42,2.0,.42)
			k.box("stone",x,1.95,0,.54,.12,.54)
			k.solid(x,0,0,.44,2.5,.44)
		arches(k,[-2.35,-.8,.8,2.35],2.05,.75)
		k.box("plaster",0,2.8,0,5.3,.5,.4)
		k.push(0,0,-.85)
		k.slope("clay",5.3,2.0,3.2,.25,"","tie",false)
		k.pop()
		k.mark(0,3.12,.22,.62)
		k.lamp(-1.6,2.3,-.2,"glow",1.0,5)
		k.lamp(1.6,2.3,-.2,"glow",0)
		k.seat(1.6,-.9,1.3)
		k.pop()
		# Theatre lamp in the ward, water over it.
		k.push(4.2,0,-3.35)
		k.tower(1.1,1.1,4.1,"white",.1,2.05)
		k.vessel(0,0,.72,1.35,"white",4.15,"trim")
		k.rod("trim",0,5.55,0,.8,.4,.06,18)
		k.pipe([Vector3(-.5,4.2,.3),Vector3(-.5,3.0,.3)],.04,"copper")
		k.pop()


# Clay pantiles, laid as sheets with a bolster ridge.
static func tiles(k: BuildWorks, w: float, d: float, y: float, rise: float) -> void:
	k.gable("clay",w-.4,d-.4,y,rise,"plaster","tie","",.3)
	for i in int(w/.4):
		k.tube("clay",Vector3(-w*.5+i*.4,y+rise+.03,0),Vector3(-w*.5+i*.4+.42,y+rise+.05,0),.12,-1,8)


# Round arches between piers, cut from stone.
static func arches(k: BuildWorks, piers: Array, y: float, rise: float) -> void:
	for n in piers.size()-1:
		var a: float = piers[n]+.2
		var b: float = piers[n+1]-.2
		var mid := (a+b)*.5
		var r := (b-a)*.5
		for i in 10:
			var u := PI*i/10
			var v := PI*(i+1)/10
			var from := Vector3(mid-cos(u)*r,y+sin(u)*minf(r,rise),0)
			var to := Vector3(mid-cos(v)*r,y+sin(v)*minf(r,rise),0)
			for s: float in [-.2,.2]:
				var row := [Vector3(from.x,from.y,s),Vector3(to.x,to.y,s),Vector3(to.x,y+rise+.03,s),Vector3(from.x,y+rise+.03,s)]
				if s<0:
					row = [row[1],row[0],row[3],row[2]]
				k.leaf("plaster",row)
			k.leaf("plaster",[Vector3(from.x,from.y,.2),Vector3(from.x,from.y,-.2),Vector3(to.x,to.y,-.2),Vector3(to.x,to.y,.2)])
		k.box("plaster",piers[n],y,0,.42,rise+.03,.4)
	k.box("plaster",piers[-1],y,0,.42,rise+.03,.4)


static func chapel(k: BuildWorks, t: int) -> void:
	if t==1:
		# A wayside niche with a swept floor round it.
		k.push(0,0,-.6)
		for i in 3:
			k.box("stone",0,0,.2+i*.35,3.4-i*.2,.42-i*.14,.8)
			k.solid(0,0,.2+i*.35,3.4-i*.2,.42-i*.14,.8)
		k.push(0,.42,-.2)
		k.masonry("plaster",2.4,2.3,[[-.6,.6,.6,1.75]],.6)
		k.box("plaster",0,.6,-.32,1.3,1.2,.08)
		k.box("plaster",0,2.3,0,1.7,.4,.6)
		k.box("plaster",0,2.7,0,.9,.35,.6)
		k.box("clay",0,3.05,0,1.1,.08,.75)
		k.box("clay",0,2.29,0,2.65,.07,.8)
		cross(k,0,3.12,0,.8)
		k.mark(0,1.3,-.25,.95)
		candles(k,0,.62,.05,9,.95)
		k.pop()
		k.light(0,1.6,.5,"ffb060",1.6,6)
		candles(k,-1.0,.43,.35,5,.7)
		candles(k,1.0,.43,.35,5,.7)
		k.pop()
		for s: float in [-1.0,1.0]:
			k.seat(s*1.5,2.0,1.7,0)
			k.box("clay",s*2.3,0,.4,.5,.45,.5)
			k.plant(s*2.3,.45,.4,.7,"redleaf",8)
		for i in 26:
			k.box("stone",-2.4+(i%7)*.8+k.roll(-.05,.05),-.02,.9+(i/7)*.75+k.roll(-.05,.05),.7,.05,.62,k.roll(-3,3))
		k.sign_board(-3.6,.6,1.2,1.4,.45,"SHRINE",false,"main","trim")
		k.box("wood",-3.6,0,1.15,.08,.7,.08)
		return
	k.pad(5.8,7.0,.16,0,-.4,"stone")
	k.push(0,.16,-1.0)
	k.since(2)
	k.room("masonry","plaster",4.6,5.2,3.6,[[-.75,0,.75,2.4]],[[-1.9,1.4,-1.3,2.6],[-.3,1.4,.3,2.6],[1.3,1.4,1.9,2.6]])
	for s: float in [-1.0,1.0]:
		k.push(s*2.3,0,0,90*s)
		for x: float in [-1.6,0,1.6]:
			k.window(x,1.4,.6,1.2,"tie",2,.02,true)
		k.pop()
		for z: float in [-2.2,.0,2.0]:
			k.box("plaster",s*2.55,0,z,.4,2.5,.5)
			k.solid(s*2.55,0,z,.4,2.5,.5)
	k.push(0,0,0,90)
	tiles(k,5.5,5.1,3.6,1.45)
	k.pop()
	for s: float in [-1.0,1.0]:
		k.push(s*.78,0,2.72,95*s)
		k.box("trim_wood",-s*.36,.03,0,.72,2.3,.06)
		for y: float in [.35,1.2,2.0]:
			k.box("iron",-s*.36,y,.04,.68,.07,.02)
		k.pop()
	# Pews, altar, light.
	for i in 3:
		for s: float in [-1.0,1.0]:
			k.seat(s*1.2,1.3-i*.95,1.5)
			k.box("tie",s*1.2,.47,1.45-i*.95,1.5,.45,.05)
	k.box("stone",0,0,-1.7,1.8,.95,.7)
	k.solid(0,0,-1.7,1.8,.95,.7)
	k.box("trim_cloth",0,.96,-1.7,.8,.02,.74)
	cross(k,0,1.4,-2.35,1.5)
	candles(k,-.6,.97,-1.7,4,.4)
	candles(k,.6,.97,-1.7,4,.4)
	k.light(0,2.6,-.4,"ffb060",2.0,7)
	k.pop()
	if t==2:
		k.push(0,3.5,1.72)
		rosette(k,.0,.35,.55)
		k.pop()
		cross(k,0,5.2,1.75,.8)
		k.sign_board(-2.0,1.4,1.85,.9,.6,"",true)
	if k.since(3):
		# The bell wall, stepped like the old missions.
		k.push(0,.16,2.05)
		k.masonry("plaster",5.8,4.4,[[-.8,0,.8,2.5],[-2.3,1.2,-1.6,2.6],[1.6,1.2,2.3,2.6]],.7)
		k.push(0,4.4,0)
		k.masonry("plaster",4.2,1.7,[[-1.55,.25,-.75,1.35],[.75,.25,1.55,1.35]],.7)
		k.box("clay",0,1.7,0,4.4,.09,.85)
		k.push(0,1.79,0)
		k.masonry("plaster",1.9,1.5,[[-.45,.2,.45,1.2]],.7)
		k.box("clay",0,1.5,0,2.1,.09,.85)
		cross(k,0,1.59,0,1.1)
		k.bell(0,1.12,0,.32)
		k.pop()
		k.bell(-1.15,1.28,0,.28)
		k.bell(1.15,1.28,0,.28)
		k.pop()
		for s: float in [-1.0,1.0]:
			k.box("clay",s*2.5,4.4,0,.9,.09,.85)
			k.ball("stone",Vector3(s*2.55,4.72,0),Vector3(.42,.6,.42))
			for y: float in [1.2]:
				k.box("trim",s*1.95,y,.3,.7,1.4,.03)
				k.mark(s*1.95,1.95,.33,.62)
			k.box("stone",s*1.05,0,.42,.36,2.6,.2)
		k.box("stone",0,2.6,.42,2.5,.25,.24)
		rosette(k,0,3.55,.62,.4)
		# The flame that is never let out.
		k.push(-3.6,-.16,.7)
		k.box("stone",0,0,0,.8,.75,.8)
		k.rod("iron",0,.75,0,.18,.18,.4,14)
		k.ball("ember",Vector3(0,1.1,0),Vector3(.36,.55,.36),.14,7,9)
		k.ball("glow",Vector3(0,1.05,0),Vector3(.22,.36,.22),.1,6,8)
		k.light(0,1.5,.3,"ff9a4a",1.5,6)
		k.solid(0,0,0,.8,1.1,.8)
		k.pop()
		k.pop()
		for s: float in [-3.4,3.5]:
			for i in 4:
				k.plant(s+k.roll(-.2,.2),0,-.6-i*.7,.8,"redleaf",8)


static func cross(k: BuildWorks, x: float, y: float, z: float, high: float) -> void:
	k.box("dark",x,y,z,high*.1,high,high*.1)
	k.box("dark",x,y+high*.62,z,high*.6,high*.1,high*.1)
	k.ball("trim",Vector3(x,y+high*.67,z+high*.06),Vector3.ONE*high*.24,.12,6,9)


static func candles(k: BuildWorks, x: float, y: float, z: float, count: int, wide: float) -> void:
	for i in count:
		k.candle(x+k.roll(-.5,.5)*wide,y,z+k.roll(-.12,.12),k.roll(.07,.24))


# Round window: stone ring, five iron petals, warm glass.
static func rosette(k: BuildWorks, x: float, y: float, r: float, z := .0) -> void:
	k.tube("stone",Vector3(x,y,z-.05),Vector3(x,y,z+.05),r*1.25,-1,20)
	k.tube("glow",Vector3(x,y,z+.05),Vector3(x,y,z+.07),r,-1,20)
	for i in 5:
		var a := PI*.5+TAU*i/5
		k.tube("trim",Vector3(x+cos(a)*r*.52,y+sin(a)*r*.52,z+.07),Vector3(x+cos(a)*r*.52,y+sin(a)*r*.52,z+.1),r*.3,-1,10)
		k.beam("dark",Vector3(x,y,z+.1),Vector3(x+cos(a)*r,y+sin(a)*r,z+.1),.04)
