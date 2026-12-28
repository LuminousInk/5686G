extends "res://world/towns/fittings.gd"

const TYPES := ["fuel_pump_row","travel_store","thunderdome"]
const CARMINE := "ac3022"
const ROOF_PATCH := ["8f3c22","e09b46","913021"]
const PORCELAIN := "dbd3ad"
const SCRAP_TIN := ["73402c","6a5a43","633927","484039"]
const CANARY := "e5ab37"


func build(kit,kind: String,size: Vector3) -> void:
	start(kit,size)
	# All pump visuals, including the reduced Web set, share one island
	# batch. The 120 existing roadside bodies still own the interactions.
	match kind:
		"travel_store": market()
		"thunderdome": arena()


func islands(site,entries: Array) -> void:
	k = site.kit
	var nth := 0
	for entry in entries:
		if entry.asset_tag!="prop.fuel_pump_row":
			continue
		var p: Vector3 = entry.position_in_sector
		var row := nth%10
		var lane := nth/10
		nth += 1
		if not entry.get("stock_batch",false) and entry.get("resolved","").is_empty():
			dispenser(p,(row+lane*5)%8)
		k.place("stone",p+Vector3.DOWN*.079,Vector3(1.52,.37,3.3),SAND)
		for side: int in [-1,1]:
			k.place("steel",p+Vector3(0,.49,1.33*side),Vector3(.21,1.12,.23),CANARY)
			k.place("steel",p+Vector3(0,.84,1.33*side),Vector3(.24,.22,.24),IRON)
		if lane%3==0 and row%2==0:
			island(p,lane/3,row/2)
	# A single elevated service line links the chop shops to the forecourt.
	var a: Vector3 = site.location(58.,-61.)
	var b: Vector3 = site.location(122.,-61.)
	for dy in [.0,1.25]:
		beam(a+Vector3.UP*(8.3+dy),b+Vector3.UP*(8.3+dy),.41,CARMINE,"patinated")
	for j in 7:
		var p := a.lerp(b,j/6.)
		beam(p-Vector3.UP*1.71,p+Vector3.UP*10.2,.31,IRON)
		k.place("steel",p+Vector3.UP*9.87,Vector3(.62,.55,.49),PORCELAIN)
	for i in 4:
		var q: Vector3 = site.location(48.+18.*i,-63.4)
		k.place("steel",q+Vector3.UP*8.85,Vector3(12.93,2.26,.44),BLACK)
		label(q+Vector3(0,8.83,.33),1.04,["ENGINE","WELDING","WHEELS","ARMOUR"][i])
		if i<3:
			wire(q+Vector3(0,9.4,.31),q+Vector3(18.,9.4,.31),2.51,.059,i==2)
	var gate: Vector3 = site.location(31,-48)
	for j in 3:
		var q := gate+Vector3(0,0,8.*j)
		beam(q-Vector3.UP*1.44,q+Vector3.UP*6.23,.19,STEEL)
		k.place("steel",q+Vector3.UP*5.1,Vector3(2.26,2.93,.23),CARMINE)
		label(q+Vector3(0,5.22,.17),1.89,["V","8","!"][j])


func dispenser(p: Vector3,style: int) -> void:
	var paint := CARMINE if style%4 else BLUE
	var axis := Basis(Vector3.BACK,.11 if style==1 else .0)
	k.place("steel",p+Vector3.UP*.56,Vector3(.74,1.13,.57),paint,axis)
	k.place("steel",p+Vector3.UP*1.37,Vector3(.83,.66,.69),PORCELAIN,axis)
	k.place("steel",p+Vector3.UP*1.77,Vector3(.87,.17,.73),paint,axis)
	if style==3:
		k.place("lamp",p+Vector3.UP*1.89,Vector3(.61,.061,.32),LAMP)
	for side: int in [-1,1]:
		k.place("stone",p+Vector3(0,1.42,side*.35),Vector3(.58,.3,.081),BLACK)
		k.place("stone",p+Vector3(0,1.47,side*.391),Vector3(.42,.09,.029),BONE)
		k.place("steel",p+Vector3(0,.31,side*.32),Vector3(.78,.16,.13),STEEL)
	var left := p+Vector3(-.35,1.56,0)
	var mid := p+Vector3(-.65,.49,.11)
	beam(left,mid,.061,BLACK,"stone")
	beam(mid,mid+Vector3(.21,-.13,0),.058,BLACK,"stone")
	beam(mid+Vector3(.21,-.13,0),p+Vector3(-.39,1.21,.04),.062,BLACK,"stone")


func island(p: Vector3,column: int,row: int) -> void:
	# Two exposed rows under each truss. Wind has taken roof panels over
	# the scrap crew and twisted the northeast corner into the beams.
	var index := 5*column+row
	var collapsed := index in [3,6,13,16]
	if index in [4,7,12,19]:
		return
	var frame := Basis(Vector3.BACK,.041-.112*float(index==3)+.048*sin(index*1.916))
	var center := p+Vector3(7.,7.68,4.)
	for side: int in [-1,1]:
		var foot := p+Vector3(7.+7.*side,0,1.86)
		if not collapsed or side==-1:
			beam(foot-Vector3.UP*1.56,foot+Vector3.UP*7.62,.36,PORCELAIN)
			var rear := foot+Vector3.BACK*5.26
			beam(rear-Vector3.UP*1.56,rear+Vector3.UP*7.62,.33,PORCELAIN)
			beam(foot+Vector3.UP*7.17,rear+Vector3.UP*7.17,.26,IRON)
			k.place("steel",rear+Vector3.UP*1.42,Vector3(.63,3.11,.61),CARMINE)
			beam(foot+Vector3.UP*4.7,foot+Vector3(-3.3*side,7.2,0),.24,STEEL)
			k.place("steel",foot+Vector3.UP*1.35,Vector3(.61,2.82,.62),RED)
			k.place("stone",foot+Vector3.UP*5.11,Vector3(1.41,1.43,.46),CARMINE)
			if side==1:
				label(foot+Vector3(0,5.1,.31),.91,str(index+1).pad_zeros(2))
		for z in [-1.76,10.24]:
			var q := foot+Vector3(0,7.22,z-1.86)
			beam(q-Vector3.BACK*2.16,q+Vector3.BACK*2.16,.14,IRON)
	for z in [-6.12,6.12]:
		var a := center+frame*Vector3(-9.76,-1.02,z)
		var b := center+frame*Vector3(9.76,-1.02,z)
		gantry(a,b,.93,9,.148,STEEL)
		if not collapsed:
			for j in 3:
				k.place("lamp" if (index+j)%4==0 else "steel",a+Vector3(3.6+j*6.43,-.16,0),Vector3(3.4,.12,.33),LAMP)
	for j in 5:
		if (index*7+j*3)%16==0 or collapsed and j>1:
			continue
		var roof := center+frame*Vector3((j-2)*3.96,.19,0)
		var panel_bend := .0
		if (index*7+j)%12==1:
			panel_bend = -.14
		var axes := frame*Basis(Vector3.RIGHT,panel_bend)
		if panel_bend<0.:
			roof.y -= .88
		var panel := (j*11+index*7)%15
		var tone := STEEL if panel<7 else IRON
		k.place("steel",roof,Vector3(3.95,.33,14.48),RUST if panel==8 else tone,axes)
		for i in 4:
			var rib := roof+axes*Vector3(-1.86+i*.99,.19,0)
			k.place("steel",rib,Vector3(.058,.11,14.45),STEEL,axes)
		if panel in [3,7,10]:
			solar(roof,axes,index)
		elif panel in [8,12]:
			cooler(roof+axes*Vector3(0,.22,-3.),.88)
		elif index%4==0 and j==3:
			var top := roof+Vector3.UP*3.
			beam(roof,top,.087,STEEL)
			for i in 5:
				k.place("steel",top-Vector3.UP*i*.34,Vector3(1.22-.13*i,.046,.058),IRON)
		for z in [-7.24,7.24]:
			k.place("steel",roof+axes*Vector3(0,-.27,z),Vector3(4.,1.08,.22),CARMINE,axes)
			k.place("stone",roof+axes*Vector3(0,.21,z*1.011),Vector3(3.966,.19,.18),CANARY,axes)
	if collapsed:
		wire(center+Vector3(-6.,-.76,5.4),center+Vector3(6.,-.54,5.4),2.96,.053)
		k.place("steel",center+Vector3(3.4,-.98,1.6),Vector3(5.,.21,7.1),RUST,Basis.from_euler(Vector3(.17,.14,-.34)))
	if column==0:
		k.place("steel",center+Vector3(-9.88,-.41,0),Vector3(.32,1.68,14.51),RED)
		label(center+Vector3(-10.11,-.39,0),1.12,"NUK-EE’S     /     "+str(row+1),BONE,-PI*.5)
	if index in [2,5,7,11,13,17]:
		var boom := center+Vector3(-4.,5.19,4.191)
		beam(center+Vector3(-4.,-1.,4.63),boom,.158,IRON)
		beam(boom,boom+Vector3(1.02,0,.0),.21,IRON)
		wire(boom,center+Vector3(4.13,-.39,5.99),1.7,.082)
		for j in 5:
			var length := 2.21+.31*sin(j*1.27)
			var q := boom+Vector3(.143+j*.191,-.5*length,0)
			k.place("flaking",q,Vector3(.221,length,.073),ROOF_PATCH[j%3],Basis(Vector3.BACK,.024))
	if row<4 and index%4==1:
		var dark := center+Vector3(-5.2,-1.45,6.01)
		wire(dark,dark+Vector3(6.,-.06,.071),1.43,.041,true)


func solar(p: Vector3,frame: Basis,index: int) -> void:
	var tilt := frame*Basis(Vector3.RIGHT,.25 if index%5 else -.11)
	for j in 3:
		if index%6==1 and j==2:
			continue
		var q := p+frame*Vector3(0,.87,(j-1)*3.5)
		k.place("steel",q,Vector3(3.47,.15,3.18),BONE,tilt)
		for i in 4:
			var c := q+tilt*Vector3((i-1.5)*.81,.09,0)
			k.place("stone",c,Vector3(.78,.061,3.06),GLASS if (i+index)%4 else "36606b",tilt)
		for side: int in [-1,1]:
			var a := q+tilt*Vector3(1.51*side,0,-1.03)
			beam(a,a+Vector3.DOWN*.98,.097,STEEL)


func market() -> void:
	box(0,3.,0,40.,12.,55.,RUST,"brick")
	box(0,8.31,0,40.83,2.65,55.8,PORCELAIN)
	box(0,9.76,0,41.23,.39,56.,CANARY,"steel")
	box(0,10.11,0,40.61,.46,55.42,IRON,"steel")
	for side: int in [-1,1]:
		for j in 11:
			var z := j*4.91-24.55
			box(20.14*side,3.97,z,.21,4.44,4.56,GLASS)
			for i in 4:
				box(20.31*side,3.97,z-2.19+i*1.47,.23,4.51,.11,STEEL,"steel")
			box(20.32*side,5.03,z,.24,.13,4.51,PORCELAIN)
			box(20.46*side,6.61,z,1.49,.39,4.92,CARMINE,"steel")
			box(20.67*side,6.31,z,1.54,.13,4.98,CANARY)
			box(20.22*side,1.55,z,.51,.25,4.85,BONE)
			if (j+side)%3==1 or j==6:
				for n in 5:
					var p := Vector3(20.511*side,2.01+.71*n,z)
					var skew := .14*sin(n*1.35+j*.971)
					k.place("timber",p,Vector3(.19,.59,4.08),ROOF_PATCH[(j+n)%3],Basis(Vector3.RIGHT,skew))
				var bottom := Vector3(20.659*side,1.91,z-2.)
				beam(bottom,bottom+Vector3(0,3.927,4.03),.169,RUST)
				beam(bottom+Vector3(0,2.81,0),bottom+Vector3(0,1.97,4.03),.136,IRON)
			elif j%3==0:
				box(20.61*side,3.91,z,.24,1.56,1.66,CARMINE)
				label(Vector3(20.84*side,3.88,z),.51,["FUEL","PIE","BBQ","ICE"][j/3],BONE,side*PI*.5)
		box(side*20.49,8.16,0,.4,2.35,43.72,CARMINE,"steel")
		label(Vector3(20.76*side,8.21,0),1.73,"NUK-EE’S      ATOMIC   TRAVEL   PLAZA",BONE,side*PI*.5)
		for j in 4:
			cooler(Vector3(side*10.,10.31,-18.+9.*j),1.9)
	for j in 4:
		shutter(Vector3(-14.7+9.83*j,.0,27.58),8.27,5.31,CARMINE,.5 if j==2 else .09)
	label(Vector3(0,8.31,28.1),1.51,"ICE    /    DRY GOODS    /    ICE","60261c")
	ladder(18.41,28.36,.3,10.4)
	for j in 8:
		var x := -17.6+j*5.04
		beam(Vector3(x,9.61,27.31),Vector3(x,12.13,27.31),.114,IRON)
		if j!=7:
			wire(Vector3(x,12.13,27.31),Vector3(x+5.04,12.13,27.31),.532,.051)
		if j%2==0:
			box(x,10.94,27.42,2.12,1.716,.145,IRON,"steel")
			for i in 3:
				box(x-.651+.657*i,11.1,27.55,.467,.831,.177,LAMP if i==1 else CARMINE,"lamp")


func arena() -> void:
	var side := -1 if number==126 else 1
	# Rotten spandrels and braces shear off in different bays each side.
	for j in 8:
		var phase := 2*j+side
		var a := Vector3(2.54*side,4.71,-16.+4.*j)
		beam(a-Vector3.UP*4.,a+Vector3(0,4.47,3.971),.218,RUST)
		for i in 7:
			if (i+phase)%11==2: continue
			var h := rng.randf_range(2.69,5.81)
			var v := Vector3(.17*side,-4.81+h*.5,(i+.4)*.57)
			k.place("flaking",a+v,Vector3(.199,h,.57),ROOF_PATCH[(i+j)%3],Basis(Vector3.RIGHT,sin(i*.91+phase)*.127))
	box(0,3.73,0,4.06,11.74,35.65,"724633","brick")
	box(0,9.94,0,4.38,.45,35.74,STEEL,"steel")
	for j in 9:
		var z := -16.+4.*j
		box(side*2.12,6.1,z,.47,13.6,.42,IRON,"steel")
		box(-side*2.14,4.81,z,.38,11.51,.58,CARMINE,"steel")
		var q := Vector3(0,10.24,z)
		for i in 7:
			var left := i/7.
			var right := (i+1)/7.
			var a := q+Vector3(-17.5*side*left,8.*sin(left*PI*.5),0)
			var b := q+Vector3(-17.5*side*right,8.*sin(right*PI*.5),0)
			if (j==2 or j==5) and i>3 and side==-1:
				break
			beam(a,b,.34,STEEL)
			if j<8 and (j+side*2+2+2*i)%7 in [1,3] and i<4:
				var normal := Basis(Vector3.BACK,-side*atan2(b.y-a.y,absf(b.x-a.x)))
				var q2 := (a+b)*.5+Vector3.BACK*2.-Vector3.UP*.241
				var pitch := normal*Basis(Vector3.RIGHT,.12*sin(i+2.28*j))
				k.place("steel",q2,Vector3(a.distance_to(b),.134,3.928),SCRAP_TIN[(i+j)%4],pitch)
				for rib in 4:
					k.place("steel",q2+pitch*Vector3(0,.087,(rib-1.5)*.889),Vector3(a.distance_to(b),.063,.077),IRON,pitch)
			if j<8 and i%2==0:
				beam(a,a+Vector3.BACK*4.,.19,RUST)
			if j<8 and (j+i)%3==0:
				beam(a,b+Vector3.BACK*4.,.11,IRON)
	if side==-1:
		gantry(Vector3(0,8.66,17.65),Vector3(35.,8.66,17.65),3.42,17,.31,RUST)
		box(17.5,10.21,17.93,26.35,3.55,.41,BLACK,"steel")
		label(Vector3(17.5,10.19,18.21),2.39,"THUNDERDOME")
		wire(Vector3(2.,9.71,16.),Vector3(32.,9.74,16.),1.16,.07,true)
	for i in 6:
		var x := -side*(2.36+i*.77)
		box(x,4.-.48*i,.0,.84,.42,32.,STEEL if i%2 else RED,"steel")
