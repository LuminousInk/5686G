extends RefCounted

# Eden: white timber, round tanks, clean water, red leaves. The only place in the yard anyone sweeps.

static func water_purifier(k: BuildWorks, t: int) -> void:
	k.pad(4.6,4.2,.1,-2.4,-1.7,"stone")
	k.push(-2.4,.1,-1.7)
	if t<3:
		drum(k,0,0)
	# Hand pump on its slab, a trough under the spout.
	k.push(1.75,0,1.35)
	k.box("stone",0,0,0,.7,.2,.7)
	k.rod("main",0,.2,0,.09,.95)
	k.rod("main",0,1.15,0,.12,.14)
	k.tube("main",Vector3(0,.95,0),Vector3(0,.85,.42),.045,-1,8)
	k.beam("trim",Vector3(0,1.25,-.1),Vector3(0,1.05,-.75),.045)
	k.solid(0,0,0,.4,1.2,.4)
	k.pop()
	k.pop()
	trough(k,-.65,.55,1.5)
	k.box("wood",-4.35,0,1.2,.9,.5,.5)
	for i in 3:
		k.plant(-4.6+i*.25,.5,1.2,.5,"redleaf")
	k.rod("zinc",-3.5,.1,.85,.17,.32,.2,12)
	k.rod("zinc",-3.05,.1,.95,.17,.32,.2,12)
	k.push(-2.4,.0,2.55)
	for x: float in [-1.15,1.15]:
		k.box("white",x,0,0,.09,1.5,.09)
	k.sign_board(0,.85,.05,2.5,.62,"CLEAN WATER",true,"main","trim")
	k.pop()
	if k.since(2):
		# Settling tanks, and reeds to do the rest.
		for row in [[2.7,-1.9,1.7],[2.3,1.7,1.3]]:
			k.push(row[0],0,row[1])
			tank(k,row[2],1.05 if row[2]>1.5 else .8)
			k.pop()
		k.pipe([Vector3(-1.2,2.2,-1.7),Vector3(1.6,2.2,-1.9),Vector3(1.6,1.2,-1.9)],.07,"trim")
		k.box("white",.6,0,-1.8,.1,2.15,.1)
		k.pipe([Vector3(2.7,.85,-.25),Vector3(2.7,.95,.1),Vector3(2.5,.75,.65)],.09,"trim")
		k.box("white",4.35,.0,.3,.9,.45,1.6)
		k.box("soil",4.35,.45,.3,.75,.03,1.45)
		k.solid(4.35,0,.3,.9,.5,1.6)
		for i in 9:
			k.plant(4.15+(i%2)*.35,.46,-.3+i*.16,.95,"leaf",4)
		# A duckboard between them.
		for i in 9:
			k.box("grey",.35+k.roll(-.03,.03),0,-3.3+i*.62,.95,.05,.5)
	if k.since(3):
		# Purifier house: glazed tank on a white frame, vine up the side.
		k.push(-2.4,.1,-1.7)
		k.tower(3.0,3.0,2.7,"white",.16,2.7)
		k.box("white",0,2.7,0,3.4,.14,3.4)
		k.solid(0,2.7,0,3.4,.14,3.4)
		k.railing(Vector3(-1.65,2.84,1.65),Vector3(1.65,2.84,1.65),"white",.8)
		k.railing(Vector3(-1.65,2.84,-1.65),Vector3(-1.65,2.84,1.65),"white",.8)
		k.railing(Vector3(1.65,2.84,-1.65),Vector3(1.65,2.84,1.65),"white",.8)
		k.rod("water",0,2.86,0,1.12,1.9,-1,22)
		k.rod("glass",0,2.84,0,1.2,2.35,-1,22)
		for i in 8:
			var a := TAU*i/8
			k.box("white",cos(a)*1.22,2.84,sin(a)*1.22,.07,2.4,.07,-rad_to_deg(a))
		for y: float in [2.84,4.0,5.2]:
			k.rod("white",0,y,0,1.27,.08,1.27,22)
		k.rod("trim",0,5.28,0,1.5,1.05,.1,22)
		k.ball("brass",Vector3(0,6.4,0),Vector3.ONE*.22)
		k.solid(0,2.8,0,2.2,2.6,2.2)
		# Filters underneath, on show.
		for i in 3:
			k.vessel(-.95+i*.95,-.5,.34,1.7,["main","trim","main"][i],0,"brass")
		k.pipe([Vector3(-.95,2.0,-.5),Vector3(-.95,2.35,-.5),Vector3(.95,2.35,-.5),Vector3(.95,2.0,-.5)],.05,"copper")
		k.pipe([Vector3(0,2.7,-.2),Vector3(0,2.35,-.5)],.05,"copper")
		k.ladder(1.72,0,.6,2.8,90,"white")
		for i in 70:
			var y := k.roll(0,5.4)
			var side := k.roll(-1.4,.9)*(1.0 if y<2.8 else .55)
			k.plant(-1.62 if y<2.8 else -1.32,y,side,k.roll(.18,.34),"redleaf",4)
		for i in 5:
			k.wire(Vector3(-1.6,0,-1.2+i*.5),Vector3(-1.35,5.2,-.6+i*.25),-.1,.02,"wood")
		k.light(0,2.2,1.0,"fff0d0",1.0,5)
		k.pop()


static func drum(k: BuildWorks, x: float, z: float) -> void:
	# Clay filter: three drums, one over the other, sand in the middle one.
	k.push(x,0,z)
	k.tower(1.7,1.7,1.1,"white",.12,1.1)
	k.box("white",0,1.1,0,1.9,.08,1.9)
	k.rod("clay",0,1.18,0,.62,1.15,.78,18)
	k.rod("clay",0,2.33,0,.84,.1,-1,18)
	k.rod("water",0,2.36,0,.74,.05,-1,18)
	k.rod("trim",0,1.62,0,.745,.12,-1,18)
	k.solid(0,0,0,1.7,2.4,1.7)
	k.rod("clay",0,0,0,.45,.55,.52,16)
	k.rod("water",0,.5,0,.47,.03,-1,16)
	k.tube("brass",Vector3(0,1.3,.5),Vector3(0,1.25,.75),.035,-1,7)
	k.pop()
	k.ladder(x-.1,0,z+1.05,2.0,0,"white")


static func trough(k: BuildWorks, x: float, z: float, w: float) -> void:
	for s: float in [-.27,.27]:
		k.box("white",x,.08,z+s,w,.42,.05)
	for s: float in [-.5,.5]:
		k.box("white",x+s*w,0,z,.05,.5,.58)
	k.box("water",x,.36,z,w-.05,.02,.5)
	k.solid(x,0,z,w,.45,.55)


static func tank(k: BuildWorks, r: float, high: float) -> void:
	var count := 18
	for i in count:
		var a := TAU*(i+.5)/count
		k.box("zinc",cos(a)*r,0,sin(a)*r,.05,high,TAU*r/count+.03,-rad_to_deg(a))
	for y: float in [.1,high-.12]:
		for i in count:
			var a := TAU*i/count
			var b := TAU*(i+1)/count
			k.tube("trim",Vector3(cos(a)*(r+.03),y,sin(a)*(r+.03)),Vector3(cos(b)*(r+.03),y,sin(b)*(r+.03)),.03,-1,5,false)
	k.rod("water",0,high-.24,0,r-.02,.04,-1,20)
	k.box("white",0,high,0,r*2+.3,.05,.45)
	k.solid(0,0,0,r*1.8,high,r*1.8)


static func hydroponics(k: BuildWorks, t: int) -> void:
	# Potting shed first, cold frames in front.
	k.pad(2.7,2.9,.1,-3.4,-2.1,"stone")
	k.push(-3.4,.1,-2.1)
	k.room("boards","white",2.4,2.6,2.2,[[-.9,0,.0,2.0],[.3,1.0,.95,1.7]],[[-.6,1.0,.6,1.8]],[],"pale")
	k.door(-.45,.85,1.95,"trim_wood",90,1.32)
	k.window(.62,1.0,.65,.7,"trim_wood",2,1.32)
	k.slope("zinc",2.9,3.2,2.25,.55,"","wood")
	k.shelves(.3,-1.05,1.6,0,4,"wood",0,["clay","clay","leaf","redleaf"])
	k.lamp(0,1.95,0,"glow",1.0,4)
	k.pop()
	for row in [[-3.2,2.1],[-.9,2.1],[1.4,2.1]]:
		k.push(row[0],0,row[1])
		frame_bed(k,2.0,1.3)
		k.pop()
	k.push(-3.4,2.45,-.68)
	k.sign_board(0,0,0,1.7,.42,"EDEN",true,"main","trim")
	k.pop()
	k.box("wood",-4.7,0,.2,.45,.4,.9)
	for i in 4:
		k.rod("clay",-4.7+(i%2)*.16-.08,.4,-.05+i*.16,.08,.16,.11,9)
		k.plant(-4.7+(i%2)*.16-.08,.55,-.05+i*.16,.3,"leaf",5)
	if t==1:
		for i in 6:
			k.box("wood",-.8+(i%3)*1.3,0,-1.0-(i/3)*1.3,1.1,.28,.7)
			for n in 4:
				k.plant(-1.2+(i%3)*1.3+n*.27,.28,-1.0-(i/3)*1.3,.45,"redleaf" if i%2 else "leaf",5)
	if k.since(2):
		# Glasshouse: dwarf wall, white ribs, an arched roof.
		k.push(1.45,0,-1.5)
		k.pad(6.6,4.6,.1,0,0,"stone")
		k.push(0,.1,0)
		for row in [[0,2.1,0,6.2,[[-.55,0,.55,1]]],[0,-2.1,180,6.2,[]],[3.1,0,90,4.2,[]],[-3.1,0,-90,4.2,[]]]:
			k.push(row[0],0,row[1],row[2])
			k.masonry("plaster",row[3],.7,row[4],.16)
			for i in 6 if row[3]>5 else 4:
				var x: float = -row[3]*.5+row[3]*i/(5 if row[3]>5 else 3)
				if row[4] and absf(x)<.6:
					continue
				k.box("white",x,.7,0,.06,1.2,.08)
			for part in k.pieces(row[3],1.9,row[4].map(func(o): return [o[0],0,o[2],2])):
				k.leaf("glass",[Vector3(part[0]-part[2]*.5,.7,0),Vector3(part[0]+part[2]*.5,.7,0),Vector3(part[0]+part[2]*.5,1.9,0),Vector3(part[0]-part[2]*.5,1.9,0)])
				k.solid(part[0],.7,0,part[2],1.2,.08)
			k.box("white",0,1.9,0,row[3],.08,.1)
			k.pop()
		if t==2:
			k.vault("glass",6.2,4.2,1.95,1.35,8,"white")
			for s: float in [-3.1,3.1]:
				var fan := [Vector3(s,1.98,2.1)]
				for i in 9:
					fan.append(Vector3(s,1.98+sin(PI*i/8)*1.33,cos(PI*i/8)*2.1))
				k.leaf("glass",fan)
		k.box("trim_wood",-.55,0,2.15,.08,2.0,.1)
		k.box("trim_wood",.55,0,2.15,.08,2.0,.1)
		k.push(-.52,0,2.18,-75)
		k.box("trim_wood",.5,.05,0,1.0,.7,.05)
		k.box("trim_wood",.5,1.85,0,1.0,.09,.05)
		k.box("trim_wood",.96,.7,0,.08,1.2,.05)
		k.pop()
		for z: float in [-1.45,-.35] if t==2 else [-1.6]:
			racks(k,z,5.4 if t==2 else 5.6)
		k.light(0,1.9,.3,"ffd9e0",1.4,6)
		k.pop()
		k.pop()
	if k.since(3):
		# The dome, and one tree under it.
		k.push(1.45,2.05,-1.5)
		var rings := 5
		var sides := 14
		for j in rings:
			var a := PI*.5*j/rings
			var b := PI*.5*(j+1)/rings
			for i in sides:
				var u := TAU*i/sides
				var v := TAU*(i+1)/sides
				var p := func(up: float,round_: float): return Vector3(cos(up)*cos(round_)*3.0,sin(up)*2.95,cos(up)*sin(round_)*2.1)
				k.leaf("glass",[p.call(a,u),p.call(b,u),p.call(b,v),p.call(a,v)])
				k.beam("white",p.call(a,u),p.call(b,u),.055)
				if j>0:
					k.beam("white",p.call(a,u),p.call(a,v),.04)
		k.ball("brass",Vector3(0,3.05,0),Vector3(.3,.4,.3))
		k.pop()
		k.solid(1.45,2.1,-1.5,4.6,2.0,3.2)
		k.push(1.45,.1,-1.35)
		k.rod("plaster",0,0,0,.75,.4,.8,16)
		k.rod("soil",0,.4,0,.7,.02,-1,16)
		k.solid(0,0,0,1.3,2.4,1.3)
		var top := Vector3(.12,2.2,0)
		k.tube("tie",Vector3(0,.38,0),Vector3(-.08,1.3,.05),.13,.1,9)
		k.tube("tie",Vector3(-.08,1.28,.05),top,.1,.07,8)
		for i in 7:
			var a := TAU*i/7
			var tip := top+Vector3(cos(a)*1.05,k.roll(.35,1.2),sin(a)*.95)
			k.tube("tie",top+Vector3.DOWN*k.roll(0,.4),tip,.05,.02,6)
			for n in 9:
				k.plant(tip.x+k.roll(-.45,.45),tip.y+k.roll(-.35,.35),tip.z+k.roll(-.45,.45),k.roll(.35,.6),"redleaf",6)
		k.pop()


static func frame_bed(k: BuildWorks, w: float, d: float) -> void:
	for s: float in [-.5,.5]:
		k.box("white",0,0,s*d,w,.36 if s>0 else .62,.05)
		k.beam("white",Vector3(s*w,.2,d*.5),Vector3(s*w,.33,-d*.5),.05,.5)
	k.box("soil",0,.16,0,w-.08,.04,d-.08)
	k.solid(0,0,0,w,.5,d)
	for i in 10:
		k.plant(-w*.4+(i%5)*w*.2,.2,-.25+(i/5)*.5,.26,"redleaf" if i%3 else "leaf",5)
	k.leaf("glass",[Vector3(-w*.5,.38,d*.5),Vector3(w*.5,.38,d*.5),Vector3(w*.5,.65,-d*.5),Vector3(-w*.5,.65,-d*.5)])
	for x: float in [-.5,0.0,.5]:
		k.beam("white",Vector3(x*w,.39,d*.5),Vector3(x*w,.66,-d*.5),.05,.03)


static func racks(k: BuildWorks, z: float, w: float) -> void:
	k.push(0,0,z)
	for y: float in [.35,1.05]:
		k.tube("white",Vector3(-w*.5,y,0),Vector3(w*.5,y,0),.09,-1,8)
		for i in int(w/.28):
			k.plant(-w*.5+.15+i*.28,y+.07,0,.36,"redleaf" if (i+int(y))%2 else "leaf",5)
	for x: float in [-.5,-.17,.17,.5]:
		k.box("white",x*(w-.2),0,-.08,.06,1.3,.06)
	k.box("cold",0,1.6,0,w*.8,.03,.08)
	k.solid(0,0,0,w,1.2,.4)
	k.pop()
