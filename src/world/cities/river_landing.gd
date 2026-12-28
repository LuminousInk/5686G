extends "res://world/towns/fittings.gd"

# Flood controls face both the street and the pool. The service hatches
# and mechanical winches occupy the existing barred sluice, never the path.
const CLAY := "b55934"
const PATINA := "43736c"
const IVORY := "eed3a0"
const INK := "252722"


func gate(kit,end: int) -> void:
	start(kit,Vector3.ONE)
	var angle := PI if end<0 else 0.
	var z := end*6.88
	for sign_side: int in [-1,1]:
		var x := sign_side*2.42
		for i in 10:
			var y := .28+i*.371
			box(x,y,z+end*.294,4.05,.351,.15,IRON if i%3==0 else "524941","steel")
		for a in [-1.,1.]:
			box(x+1.72*a,1.91,z+.41*end,.18,3.67,.21,STEEL,"steel")
			for i in range(1,9):
				k.place("round",Vector3(x+1.72*a,i*.41,z+end*.51),Vector3.ONE*.105,IRON)
		for y in [.61,3.08]:
			box(x,y,z+.41*end,3.64,.135,.183,RUST,"steel")
		var drive := Vector3(x,5.76,z)
		for axle in [-1.,1.]:
			k.place("patinated",drive+Vector3(axle*.83,.08,0),Vector3(1.11,.28,1.11),STEEL,Basis(Vector3.BACK,PI*.5))
		for i in 7:
			box(x,5.24+i*.153,z+end*.397,1.51,.067,.126,INK)
		box(x,5.59,z+end*.48,.103,1.24,.19,STEEL,"steel")
		for frame in [-1.,1.]:
			box(x+frame*1.23,5.18,z,.14,2.08,.15,IRON,"steel")
		box(x,6.38,z,2.68,.186,1.42,PATINA,"steel")
		var index := (2 if end>0 else 0)+(1 if end*sign_side<0 else 2)
		label(Vector3(x,2.16,z+end*.53),.88,"0"+str(index),IVORY,angle)
		box(x,.5,z+end*.76,.37,1.21,.55,IRON,"steel")
		box(x,.92,z+end*.77,.41,.21,.59,GOLD)
		box(x,3.52,z+end*.55,1.19,.27,.46,IRON,"steel")
		box(x,3.44,z+end*.81,.92,.123,.107,LAMP,"lamp")
	for x in [-4.83,0.,4.83]:
		box(x,2.21,z+end*.54,.39,4.5,.22,PATINA,"steel")
		for y in [.48,3.52,4.24]:
			box(x,y,z+.55*end,.84,.4,.77,STEEL,"steel")
		k.place("patinated",Vector3(x,4.29,z+end*.994),Vector3(.65,.19,.65),RUST,Basis(Vector3.RIGHT,PI*.5))
		for i in 4:
			box(x,4.29,z+end*1.107,.62,.056,.094,BONE,"steel",Basis(Vector3.BACK,i*PI*.25))
	box(0,4.37,z+end*.57,9.09,.79,.29,PATINA,"steel")
	label(Vector3(-end*2.42,4.37,z+end*.746),.48,"SAN ANTONE",IVORY,angle)
	label(Vector3(end*2.42,4.37,z+end*.746),.48,"FLOOD GATE",IVORY,angle)
	for y in [3.976,4.769]:
		box(0,y,z+end*.63,9.14,.066,.32,IVORY,"steel")
	var high := 7.74
	for side: int in [-1,1]:
		for x in [3.79,4.26]:
			box(side*x,5.92,z,.105,4.46,.105,IRON,"steel")
		beam(Vector3(3.78*side,4.76,z-end*.32),Vector3(1.59*side,7.61,z-.32*end),.106)
	box(0,high,z,9.21,1.66,.33,"4a271b","steel")
	for y in [high-.82,high+.82]:
		box(0,y,z,9.51,.114,.47,CLAY,"steel")
	for i in 29:
		if i%7==4: continue
		for j in [-1.,1.]:
			var intact: bool = (i<5 or i>17) and (i+int(j))%3!=1
			k.place("beacon" if intact else "round",Vector3(-4.38+i*.31,high+.808*j,z+.257*end),Vector3.ONE*.096,LAMP if intact else IRON)
	# Repair plates splice the old marquee where its first supports failed.
	for x in [-4.02,3.98]:
		box(x,high,z+end*.21,.586,1.81,.097,IRON,"steel",Basis(Vector3.BACK,.12*x))
		for dy in [-.61,.61]:
			k.place("round",Vector3(x-.13*x*dy,high+dy,z+.29*end),Vector3.ONE*.147,RUST)
	label(Vector3(0,high,z+end*.215),1.01,"PASEO DEL RÍO" if end<0 else "RIVER WALK","ffe4ac",angle)
	label(Vector3(0,high,z-end*.215),.88,"NORTH LANDING" if end<0 else "SOUTH LANDING",IVORY,PI-angle)
	for side: int in [-1,1]:
		wire(Vector3(4.22*side,8.5,z),Vector3(10.36*side,6.58,z-end*2.),.94,.037,true)
		wire(Vector3(4.22*side,8.16,z),Vector3(10.36*side,6.3,z-end*2.),1.38)
		for i in 4:
			box(4.29*side,.16+i*.25,z+end*1.23,.91,.25,.68,"9a764c","timber",Basis(Vector3.UP,.14*i))


func bridge(kit,index: int) -> void:
	start(kit,Vector3.ONE)
	# Main arches alternate with relief girders and a timber footbridge.
	var timber := index==4
	var tone := PATINA if index==1 else ("745036" if timber else RUST)
	var style := "timber" if timber else "steel"
	for j in 32:
		box(-7.27+j*.47,.89,0,.461,.22,3.19,"937451" if j%4 else STEEL,style)
	for side: int in [-1,1]:
		var z := 1.438*side
		gantry(Vector3(-7.46,.116,z),Vector3(7.46,.116,z),.681,16,.133,tone)
		box(0,.068,z,15,.189,.243,IRON,style)
		var access := timber and side<0
		box(0,2.13,z,8.52 if access else 15.,.117,.136,tone,style)
		for i in 15:
			if access and (i<3 or i>=12):
				continue
			var a := Vector3(i-7.5,1.02,z)
			var b := a+Vector3.RIGHT
			beam(a,a+Vector3.UP*1.12,.084,IRON,style)
			beam(a,b+Vector3.UP*1.04,.054,tone,style)
			if not timber:
				beam(b,a+Vector3.UP*1.04,.054,tone,style)
		for x in [-6.,6.]:
			if access: continue
			box(x,1.72,z,.28,1.98,.28,IRON,style)
			box(x,2.72,z,.44,.25,.44,IVORY)
			k.place("beacon",Vector3(x,3.02,z),Vector3(.31,.45,.31),LAMP)
		if index==1:
			box(0,1.56,z,.35,.94,.36,INK)
			box(0,1.57,z+side*.11,5.2,.98,.19,"2a4f4b","steel")
			label(Vector3(0,1.58,z+.226*side),.57,"PRESA SUR",IVORY,PI if side<0 else 0.)
	for x in [-6.,6.]:
		beam(Vector3(x,.34,-1.52),Vector3(x,.34,1.52),.346,tone,style)
	beam(Vector3(-7.,.19,.54),Vector3(7.,.19,.54),.51,RUST,"patinated")
	for i in range(-6,7,2):
		beam(Vector3(i,.19,.54),Vector3(i+.19,.19,.54),.59,IRON,"patinated")
