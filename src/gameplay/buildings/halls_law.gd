extends RefCounted

# The Rangers' arsenal, big enough for the shed: limestone, timber, navy tin, and rifles in rows.

static func ranger_arsenal(k: BuildWorks, t: int) -> void:
	k.pad(10.6,6.9,.1,0,-.1,"stone")
	k.push(-2.5,.1,-1.6)
	k.room("masonry","stone",5.2,3.6,2.8,[[-1.9,1.0,-.9,2.0],[-.3,0,1.5,2.35]],[[-.5,1.2,.5,1.9]])
	k.window(-1.4,1.0,1.0,1.0,"main_wood",3,1.85,true)
	k.box("wood",0,2.8,0,5.6,.2,4.0)
	k.solid(0,2.8,0,5.6,.2,4.0)
	k.box("main",0,2.55,1.95,5.4,.32,.1)
	k.words("trim","RANGER ARSENAL",.1,2.71,2.02,.24)
	rack(k,-1.0,-1.5,6)
	k.table(1.4,-1.1,1.6,.8,"wood",0,.9)
	k.beam("dark",Vector3(.8,1.02,-1.1),Vector3(2.0,1.02,-1.0),.06)
	k.box("brass",1.3,.95,-.9,.3,.14,.18)
	k.lamp(0,2.45,0,"glow",1.5,6)
	k.pop()
	# The issue counter, outside, with the ledger you sign.
	k.box("wood",1.6,.1,-.2,2.0,.95,.6)
	k.solid(1.6,.1,-.2,2,1,.6)
	k.box("bone",1.4,1.06,-.15,.5,.04,.36,8)
	k.box("main",2.2,1.05,-.2,.4,.22,.3)
	k.push(1.6,.1,-.9)
	rack(k,0,0,7)
	k.pop()
	k.sign_board(1.6,2.1,-.95,1.5,.9,"",true)
	for i in 3:
		k.crate(-4.6+i*.05,1.35,.7-i*.1,.1+i*.62,i*9,"main_wood")
	k.bags(-2.4,1.6,1.9,4)
	if k.since(2):
		# A short lane to prove a rifle in: bags at one end, steel at the other.
		k.push(4.35,.1,0)
		k.box("soil",0,0,-.2,1.6,.04,6.2)
		for i in 3:
			k.box("tie",0,i*.38,-3.05,1.7,.36,.4)
		k.solid(0,0,-3.05,1.7,1.9,.4)
		k.box("iron",0,1.14,-3.0,1.7,.75,.08)
		for row in [[-.45,1.25,.17],[0,1.5,.24],[.48,1.2,.14]]:
			k.tube("white",Vector3(row[0],row[1],-2.8),Vector3(row[0],row[1],-2.76),row[2],-1,16)
			k.tube("red",Vector3(row[0],row[1],-2.76),Vector3(row[0],row[1],-2.74),row[2]*.5,-1,12)
			k.tube("iron",Vector3(row[0],row[1],-2.78),Vector3(row[0],1.95,-2.78),.012,-1,4,false)
		k.beam("iron",Vector3(-.8,1.95,-2.78),Vector3(.8,1.95,-2.78),.06)
		k.table(0,2.3,1.5,.7,"wood",0,.9)
		k.sack(-.3,.95,2.2,10)
		k.sack(.2,.95,2.25,-20)
		k.beam("dark",Vector3(-.05,1.15,2.7),Vector3(.05,1.17,1.6),.06)
		k.pop()
		# Loading bench under the counter lamp.
		k.push(1.5,.1,2.2)
		k.table(0,0,2.2,.8,"wood",0,.9)
		for i in 3:
			k.rod("iron",-.75+i*.7,.93,-.1,.05,.4)
			k.beam("iron",Vector3(-.75+i*.7,1.3,-.1),Vector3(-.5+i*.7,1.5,.1),.035)
		for i in 10:
			k.rod("brass",-.9+i*.19,.93,.25,.025,.1,-1,6)
		k.pop()
		for x: float in [.4,2.9]:
			k.box("wood",x,.1,1.0,.13,2.7,.13)
			k.solid(x,.1,1.0,.15,2.7,.15)
		k.push(1.65,0,.3)
		k.slope("main",3.0,2.6,2.75,.35,"","wood",false)
		k.pop()
		k.lamp(1.65,2.5,1.2,"glow",1.3,6)
	if k.since(3):
		# A loft full of rifles, and a door that came out of a bank in Waco.
		k.push(-2.5,3.1,-1.6)
		k.room("lying","white",4.8,3.0,1.55,[[-1.8,.35,-.6,1.2],[.6,.35,1.8,1.2]],[],[],"grey")
		k.window(-1.2,.35,1.2,.85,"main_wood",3,1.55,true)
		k.window(1.2,.35,1.2,.85,"main_wood",3,1.55,true)
		k.slope("main",5.2,3.4,1.62,.4,"","wood",false)
		k.star(0,.85,1.62,.42,"brass")
		k.pop()
		k.push(-1.9,.1,.4)
		k.push(1.5,1.2,.05,-62)
		vault_door(k)
		k.pop()
		k.pop()
		k.push(.55,.1,-2.55,0)
		k.box("main",0,0,0,.8,2.0,.75)
		k.box("trim",0,1.0,.39,.7,.06,.03)
		k.tube("brass",Vector3(.2,1.2,.38),Vector3(.2,1.2,.46),.08,-1,10)
		k.solid(0,0,0,.8,2,.75)
		k.pop()
		for s: float in [-1.0,1.0]:
			k.push(-2.4+s*1.5,.1,2.6)
			k.box("stone",0,0,0,.6,.5,.6)
			k.tube("iron",Vector3(0,.72,-.45),Vector3(0,.95,.55),.13,.1,12)
			k.solid(0,0,0,.65,1,.8)
			k.pop()


static func rack(k: BuildWorks, x: float, z: float, count: int) -> void:
	var wide := count*.27+.15
	k.push(x,0,z)
	k.box("main_wood",0,0,0,wide,.14,.3)
	k.box("main_wood",0,.95,-.08,wide,.08,.1)
	for i in count:
		var at := -wide*.5+.2+i*.27
		k.beam("wood",Vector3(at,.12,.06),Vector3(at,.62,0),.075,.05)
		k.beam("dark",Vector3(at,.6,0),Vector3(at,1.45,-.08),.035)
	k.solid(0,0,0,wide,1.4,.3)
	k.pop()


# Round, thick, on its own hinge, with the bolts showing.
static func vault_door(k: BuildWorks) -> void:
	k.tube("steel",Vector3(0,0,-.16),Vector3(0,0,.12),1.02,-1,24)
	k.tube("zinc",Vector3(0,0,.12),Vector3(0,0,.17),.84,-1,24)
	for i in 10:
		var a := TAU*i/10
		k.tube("brass",Vector3(cos(a)*.93,sin(a)*.93,.1),Vector3(cos(a)*.93,sin(a)*.93,.17),.05,-1,8)
	for i in 3:
		var a := PI*i/3
		var arm := Vector3(cos(a)*.42,sin(a)*.42,0)
		k.tube("brass",Vector3(0,0,.27)-arm,Vector3(0,0,.27)+arm,.035,-1,6)
	k.tube("brass",Vector3(0,0,.15),Vector3(0,0,.3),.09,-1,10)
	k.box("main",0,-1.2,0,.3,.25,.5)
	k.solid(0,-1.1,0,1.9,2.1,.35)
