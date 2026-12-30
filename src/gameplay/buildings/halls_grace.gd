extends RefCounted

# Eden's glasshouse and the Sisters' cathedral, both sized for the train shed.
const Rose := preload("res://gameplay/buildings/rose.gd")
const Eden := preload("res://gameplay/buildings/eden.gd")

static func biodome(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.1,0,-.1,"stone")
	# First vault, end on to the yard, beds down both sides.
	glasshouse(k,-3.0,-.75,4.0,5.2,2.9)
	for x: float in [-4.2,-1.8]:
		for z: float in [-2.1,.4]:
			bed(k,x,z,"leaf" if z<0 else "redleaf")
	k.lamp(-3.0,2.6,-.7,"glow",1.4,6)
	k.push(-3.0,.1,2.35)
	k.sign_board(0,2.15,0,2.2,.6,"BIODOME",false,"main","trim")
	k.pop()
	k.rod("zinc",-.65,.1,2.7,.2,.36,.24,12)
	k.sign_board(.4,.55,2.8,1.05,.7,"",true)
	k.box("white",.4,0,2.76,.08,.6,.06)
	if t==1:
		Eden.trough(k,1.8,.4,1.6)
		k.crate(2.4,-1.6,.8,.1,10,"white")
	if k.since(2):
		glasshouse(k,3.0,-.75,4.0,5.2,2.9)
		for x: float in [1.8,4.2]:
			for z: float in [-2.1,.4]:
				bed(k,x,z,"redleaf" if z<0 else "leaf")
		# Rain on a pipe: a tank between the vaults and nozzles down each ridge.
		k.vessel(0,-2.4,.62,2.7,"white",.1,"trim")
		for s: float in [-1.0,1.0]:
			k.pipe([Vector3(0,3.0,-2.4),Vector3(s*1.2,3.35,-2.4),Vector3(s*3.0,2.75,-2.4),Vector3(s*3.0,2.75,1.3)],.05,"trim")
			for i in 5:
				k.rod("brass",s*3.0,2.58,-2.0+i*.75,.05,.12,.02,7)
				k.tube("water",Vector3(s*3.0,2.55,-2.0+i*.75),Vector3(s*3.0,1.2,-2.0+i*.75),.008,.035,5,false)
		k.lamp(3.0,2.6,-.7,"glow",1.4,6)
	if k.since(3):
		# The lantern: a ring of white posts and glass between the vaults, with the tree in it.
		k.push(0,.1,.75)
		k.rod("stone",0,0,0,1.3,.4,-1,20)
		k.rod("soil",0,.4,0,1.15,.05,-1,18)
		k.solid(0,0,0,1.8,.5,1.8)
		tree(k)
		for i in 10:
			var a := TAU*i/10
			var b := TAU*(i+1)/10
			var from := Vector3(cos(a)*1.55,2.9,sin(a)*1.55)
			var to := Vector3(cos(b)*1.55,2.9,sin(b)*1.55)
			k.beam("white",from,to,.09)
			k.beam("white",from+Vector3.UP*1.0,to+Vector3.UP*1.0,.09)
			k.beam("white",from,from+Vector3.UP,.07)
			k.leaf("glass",[from,to,to+Vector3.UP,from+Vector3.UP])
			var top := Vector3(0,4.75,0)
			k.beam("white",from+Vector3.UP,top,.06)
			k.leaf("glass",[from+Vector3.UP,to+Vector3.UP,top])
		for i in 4:
			var a := TAU*(i+.5)/4
			k.rod("white",cos(a)*1.55,0,sin(a)*1.55,.08,2.9)
			k.solid(cos(a)*1.55,0,sin(a)*1.55,.18,2.9,.18)
		k.ball("trim",Vector3(0,4.85,0),Vector3.ONE*.25,0,6,10)
		k.light(0,3.2,0,"ffe2b0",1.4,7)
		k.mark(0,3.4,1.64,.9)
		k.pop()


# A round-roofed glass hall running front to back, on a low white wall.
static func glasshouse(k: BuildWorks, x: float, z: float, w: float, d: float, high: float) -> void:
	k.push(x,.1,z)
	for s: float in [-1.0,1.0]:
		k.box("white",s*w*.5,0,0,.14,.75,d)
		k.solid(s*w*.5,0,0,.16,1.6,d)
	k.push(0,0,-d*.5)
	k.box("white",0,0,0,w,.75,.14)
	k.solid(0,0,0,w,high*.8,.14)
	k.pop()
	for s: float in [-1.0,1.0]:
		k.box("white",s*w*.34,0,d*.5,w*.32,.75,.14)
		k.solid(s*w*.34,0,d*.5,w*.32,1.8,.14)
		k.box("white",s*.62,.0,d*.5,.09,2.1,.12)
	k.box("white",0,2.1,d*.5,1.33,.09,.12)
	var sides := 10
	var bays := 4
	for end: float in [-.5,.5]:
		for i in sides:
			var p := rib(w,high,i,sides)
			var q := rib(w,high,i+1,sides)
			var row := [Vector3(p.x,p.y,end*d),Vector3(q.x,q.y,end*d),Vector3(q.x,.75,end*d),Vector3(p.x,.75,end*d)]
			if end<0 or minf(absf(p.x),absf(q.x))>=.5:
				k.leaf("glass",row)
			else:
				k.leaf("glass",[row[0],row[1],Vector3(q.x,2.15,end*d),Vector3(p.x,2.15,end*d)])
	for n in bays+1:
		var at := -d*.5+d*n/bays
		for i in sides:
			var p := rib(w,high,i,sides)
			var q := rib(w,high,i+1,sides)
			k.beam("white",Vector3(p.x,p.y,at),Vector3(q.x,q.y,at),.07)
			if n<bays:
				k.leaf("glass",[Vector3(p.x,p.y,at),Vector3(p.x,p.y,at+d/bays),Vector3(q.x,q.y,at+d/bays),Vector3(q.x,q.y,at)])
	k.box("white",0,high-.03,0,.12,.1,d)
	k.pop()


static func rib(w: float, high: float, i: int, sides: int) -> Vector2:
	var a := PI*i/sides
	return Vector2(cos(a)*w*.5,.75+sin(a)*(high-.75))


static func bed(k: BuildWorks, x: float, z: float, fin: String) -> void:
	k.box("wood",x,.1,z,.95,.42,2.1)
	k.box("soil",x,.52,z,.82,.03,1.97)
	k.solid(x,.1,z,.95,.5,2.1)
	for i in 10:
		k.plant(x-.22+(i%2)*.44,.53,z-.85+i*.19,.42 if i%3 else .6,fin,5)


static func tree(k: BuildWorks) -> void:
	k.tube("tie",Vector3(0,.4,0),Vector3(.08,1.7,0),.16,.1,9)
	for i in 5:
		var a := TAU*i/5
		var tip := Vector3(cos(a)*.75,2.35+.25*(i%2),sin(a)*.75)
		k.tube("tie",Vector3(.08,1.55,0),tip,.07,.03,6)
		k.ball("redleaf",tip,Vector3(1.0,.75,1.0),.22,6,9)
	k.ball("redleaf",Vector3(0,2.9,0),Vector3(1.4,1.0,1.4),.2,7,10)


static func ashen_cathedral(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.14,0,-.1,"stone")
	# The nave: open arches to the yard, pews, an altar at the back.
	k.push(-.4,.14,-1.0)
	k.push(0,0,-2.2,180)
	k.masonry("plaster",5.6,3.1)
	k.pop()
	for s: float in [-1.0,1.0]:
		k.push(s*2.7,0,0,s*90)
		k.masonry("plaster",4.4,3.1,[[-1.5,1.1,-.7,2.4],[.7,1.1,1.5,2.4]])
		for x: float in [-1.1,1.1]:
			k.window(x,1.1,.8,1.3,"trim_wood",2,0,true)
		k.pop()
	k.push(0,0,2.2)
	for x: float in [-2.6,-1.0,1.0,2.6]:
		k.box("plaster",x,0,0,.44,2.1,.44)
		k.box("stone",x,2.05,0,.56,.12,.56)
		k.solid(x,0,0,.46,3.0,.46)
	Rose.arches(k,[-2.6,-1.0,1.0,2.6],2.15,.75)
	k.box("plaster",0,2.9,0,5.65,.25,.42)
	k.pop()
	Rose.tiles(k,6.0,4.9,3.1,1.05)
	for z: float in [-.4,.55,1.5]:
		for x: float in [-1.35,1.35]:
			k.seat(x,z,1.7)
	k.box("stone",0,0,-1.55,1.8,.95,.6)
	k.box("trim_cloth",0,.94,-1.52,.7,.02,.66)
	k.solid(0,0,-1.55,1.8,1,.6)
	Rose.cross(k,0,1.5,-2.0,1.3)
	Rose.candles(k,0,.97,-1.45,9,1.6)
	k.lamp(0,2.6,0,"glow",1.7,7)
	k.mark(0,3.02,2.45,.62)
	k.pop()
	if t==1:
		k.sign_board(3.9,.6,1.2,1.1,.7,"",true)
		k.box("wood",3.9,.1,1.15,.08,.6,.08)
	if k.since(2):
		# A cloister down the side, a bell in its own frame, a bank of candles.
		k.push(4.2,.14,.35,90)
		for x: float in [-2.7,-.9,.9,2.7]:
			k.box("plaster",x,0,.75,.34,2.0,.34)
			k.solid(x,0,.75,.36,2.6,.36)
		k.push(0,0,.75)
		Rose.arches(k,[-2.7,-.9,.9,2.7],2.0,.7)
		k.pop()
		k.slope("clay",5.9,2.2,2.75,.4,"","tie",false)
		k.pop()
		k.push(-4.35,.14,-1.9)
		k.tower(1.2,1.2,3.4,"tie",.13,1.7)
		k.bell(0,3.1,0,.42)
		k.box("clay",0,3.4,0,1.6,.14,1.6)
		k.tube("sack",Vector3(0,2.4,0),Vector3(.05,.9,0),.015,-1,4,false)
		k.pop()
		k.push(3.1,.14,2.7)
		for i in 3:
			k.box("dark",0,i*.32,-i*.26,1.5,.3,.3)
			Rose.candles(k,0,.3+i*.32,-i*.26,9,1.35)
		k.solid(0,0,-.2,1.5,.9,.8)
		k.light(0,1.3,.1,"ffb060",1.2,5)
		k.pop()
	if k.since(3):
		# Two towers either side of the arches, a rose lit from behind, iron flowers on the steps.
		for x: float in [-3.75,2.95]:
			k.push(x,.14,1.35)
			k.box("stone",0,0,0,1.15,.5,1.15)
			k.box("plaster",0,.5,0,.95,3.3,.95)
			k.solid(0,0,0,1.1,3.8,1.1)
			for y: float in [1.0,2.4]:
				k.box("dark",0,y,.48,.22,.9,.02)
				k.box("glow",0,y+.05,.49,.12,.78,.02)
			k.box("stone",0,3.75,0,1.15,.12,1.15)
			k.rod("clay",0,3.87,0,.72,.95,.05,4)
			Rose.cross(k,0,4.75,0,.45)
			k.pop()
		k.push(-.4,.14,1.2)
		k.box("plaster",0,3.1,.05,3.0,.55,.36)
		k.box("plaster",0,3.6,.05,2.2,.6,.36)
		k.box("stone",0,4.2,.05,1.5,.14,.46)
		Rose.rosette(k,0,3.72,.62,.26)
		k.pop()
		k.light(-.4,3.9,2.2,"ffa060",1.2,6)
		for s: float in [-1.0,1.0]:
			k.push(-.4+s*1.75,.14,2.75)
			k.box("stone",0,0,0,.6,.45,.6)
			k.solid(0,0,0,.6,1.0,.6)
			for i in 3:
				var a := TAU*i/3
				k.tube("dark",Vector3(0,.45,0),Vector3(cos(a)*.18,1.1+i*.12,sin(a)*.18),.02,-1,5)
				k.ball("trim",Vector3(cos(a)*.18,1.15+i*.12,sin(a)*.18),Vector3.ONE*.22,.14,5,8)
			k.pop()
