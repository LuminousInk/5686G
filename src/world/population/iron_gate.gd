extends "res://world/population/iron_fittings.gd"

# Dealey is an arena. Keep the yard between the sentries and the Overlord
# unobstructed. The high bridge lands on the two casting towers, not on
# the vault, the CALIX exit or the Eden breach to the north.
static func staff(yard,_key: String) -> void:
	new().fill(yard)


func fill(yard) -> void:
	open(yard,210575)
	bridge()
	tap_floor()
	overlook()
	shield()
	preload("res://world/population/breakers.gd").new().fill(site)
	close()


func bridge() -> void:
	var cross := at(54.53,-5.36,11.39)
	var rear := cross+Vector3.FORWARD*4.161
	for row in 2:
		var p := cross.lerp(rear,float(row))
		gantry(p+Vector3(-14.61,-2.284,0),p+Vector3(14.61,-2.284,0),2.271,18,.313,IRON)
		guard(p-Vector3.RIGHT*14.6,p+Vector3.RIGHT*14.6,15,WELD)
		beam(p-Vector3.RIGHT*14.64,p+Vector3.RIGHT*14.64,.476,DARK)
	site.part("steel",cross+Vector3(0,.06,-2.14),Vector3(29.816,.42,4.716),DARK,Basis.IDENTITY,true)
	for j in 18:
		if j in [2,11,14]:
			continue
		var p := cross+Vector3(-13.73+j*1.61,.882,.18)
		var b := Basis(Vector3.BACK,.082*sin(j*1.61))
		k.place("flaking",p,Vector3(1.731,1.41+.127*cos(j),.181),RUSSET[j%7],b)
		k.place("steel",p+Vector3.BACK*.143,Vector3(.167,1.411,.137),IRON,b)
		if j%4:
			var s0 := p+Vector3(0,-2.89,.31)
			var tip := s0+Vector3(.161*sin(j),-rng.randf_range(.58,2.17),.078)
			chain(s0,tip,0.,.853)
			k.place("flaking",tip,Vector3(.953,.671,.131),RUSSET[(j+1)%7],Basis(Vector3.BACK,.36*sin(j)))
	for side: int in [-1,1]:
		var head := cross+Vector3(side*10.943,7.484,.294)
		var foot := at(head.x,head.z)
		beam(foot-Vector3.UP*1.22,head+Vector3.UP*.938,.514,IRON)
		beam(foot+Vector3(1.466*side,-.844,1.85),head-Vector3.UP*4.562,.329,RUM)
		site.part("flaking",foot+Vector3.UP*1.374,Vector3(1.83,4.233,1.74),slag_color(side),Basis.IDENTITY,true)
		insignia(head+Vector3.BACK*.689,side*.137,4.414,10.371,side+2)
		var brace := head+Vector3(side*4.279,-2.241,-4.129)
		beam(brace,head+Vector3(0,-3.07,.17),.21,WELD)
		beam(brace,foot+Vector3(3.829*side,1.64,-4.3),.354,STEEL)
		wire(brace,cross+Vector3(side*4.56,1.426,-.68),1.193,.107)
		var end := cross+Vector3(side*5.663,4.255,.06)
		beam(end-Vector3.UP*4.284,end+Vector3.UP*.41,.223,STEEL)
		beam(end,head-Vector3.UP*2.462,.352,DARK)
		chain(head+Vector3.UP*.34,end+Vector3(-.716*side,1.58,.02),1.782)
		for j in 5:
			var a := end.lerp(head-Vector3.UP*2.461,(j+.4)/5.)
			beam(a,a+Vector3(side*.986,1.871,.647),.223,IRON,"steel",.381)
		var level := cross+Vector3(side*6.516,.28,-1.712)
		site.hire("tubeheads-2" if side>0 else "ironmongers-1","Caster Gann" if side>0 else "Breaker Marrow",
			level.x,level.z,.087*side,"I can see a convoy coming before it clears the old road.","","",level.y-at(level.x,level.z).y)
		brazier(cross+Vector3(side*8.043,.269,-1.24),.824,true)
	var plate := cross+Vector3(0,2.587,.358)
	k.place("flaking",plate,Vector3(15.113,3.623,.427),RUM)
	site.plank_sign(plate+Vector3.BACK*.279,"THE   CRUCIBLE",14.846,SOOT,0.,2.96)
	site.plank_sign(cross+Vector3(0,-.733,.798),"IRONHIDE   HORDE",11.737,RUM,0.,1.497)
	for j in 10:
		var p := plate+Vector3((j-4.5)*1.39,-1.497,.416)
		k.place("lamp" if j not in [3,7] else "steel",p,Vector3(1.283,.121,.149),EMBER)
	mask(plate+Vector3(0,4.952,-.32))
	radiance(cross+Vector3(0,-3.56,2.039),12.216,4.364)


func slag_color(side: int) -> String:
	return RUSSET[side+2]


func mask(p: Vector3) -> void:
	# Riveted ladle shield and cleft boar. The right tusk is broken off.
	var iron := Basis(Vector3.RIGHT,PI*.5)
	k.place("patinated",p,Vector3(7.325,1.214,7.325),DARK,iron)
	k.place("patinated",p+Vector3.BACK*.63,Vector3(6.884,.193,6.884),RUM,iron)
	k.place("patinated",p+Vector3.BACK*.757,Vector3(6.116,.237,6.116),SOOT,iron)
	for n in 17:
		var q := p+Vector3.RIGHT.rotated(Vector3.BACK,n*TAU/17.)*3.249+Vector3.BACK*.752
		k.place("round",q,Vector3(.257,.269,.269),STRAW)
	for side: int in [-1,1]:
		var brow := p+Vector3(side*.177,.272,1.139)
		var end := p+Vector3(2.983*side,1.355,1.262)
		var ear := p+Vector3(4.836*side,3.097,.762)
		beam(brow,end,.747,STEEL,"steel",1.34)
		beam(end,ear,.538,WELD,"steel",.838)
		beam(brow+Vector3.DOWN*.421,end+Vector3.DOWN*.484,.326,EMBER,"lamp",.619)
		beam(brow-Vector3.UP*2.43,end-Vector3.UP*1.37,.511,STEEL,"steel",.91)
		var horn := p+Vector3(side*2.014,-2.317,1.271)
		var tusk := horn+Vector3(side*1.674,.84,1.021)
		beam(horn,tusk,.632,STRAW)
		beam(tusk,tusk+Vector3(.563*side,1.744 if side<0 else .714,.73),.394,STRAW)
		for j in 3:
			var tooth := p+Vector3(side*(.27+.5*j),-1.974,1.737)
			beam(tooth,tooth+Vector3(0,-1.121+.188*j,-.292),.336,medal_color(j),"steel",.518)
	k.place("flaking",p+Vector3(0,-1.446,1.232),Vector3(3.1,1.63,.936),WELD)
	k.place("steel",p+Vector3(0,.022,1.198),Vector3(.421,2.671,.681),IRON)
	for side: int in [-1,1]:
		k.place("patinated",p+Vector3(side*.76,-1.413,1.719),Vector3(.678,.118,.727),BLACK,iron)
		beam(p+Vector3(side*1.57,-.44,0),p+Vector3(side*3.41,-6.41,-.23),.316,DARK)


func medal_color(j: int) -> String:
	return STEEL if j==1 else WELD


func tap_floor() -> void:
	var smoke := preload("res://world/worksites.gd").new()
	smoke.layout = {"root":site.body}
	for j in 2:
		var x := 41.+j*27.
		var level := at(x,-19.)
		var hot := level+Vector3(0,3.21,13.56)
		radiance(hot,9.413,9.829)
		var high := level+Vector3(4.187,19.31+12.77+5.82+j*4.92,-3.23)
		smoke.plume(high,29.14+j*7.42,false)
		for side: int in [-1,1]:
			var end := at(x+side*2.966,-1.936)
			var p := hot+Vector3(side*2.177,-.919,-1.058)
			for wing: int in [-1,1]:
				var offset := Vector3(.538*wing,.054,.0)
				beam(p+offset,end+offset,.224,IRON,"steel",.478)
			beam(p,end,.839,RUM,"steel",.29)
			for step in 6:
				var q := p.lerp(end,step/6.)
				k.place("beacon",q+Vector3.UP*.161,Vector3(.539,.092,.98),EMBER if step<4 else RUM)
			cinders(end.x,end.z,1.42,7)
		site.piece("barrels",at(x-2.176,.812),1.626,.461,true)
	smoke.layout = null
	site.piece("crawler",at(31.43,-.46),7.231,1.537,true)
	site.piece("skip",at(29.15,5.43),5.417,1.31,true)
	site.piece("oil_drums",at(33.717,4.247),2.248,-.661,true)
	site.vehicle(46,75.62,4.516,-.351)
	site.vehicle(45,70.61,9.194,-1.149)
	site.dust.park(site,55.,-3.26,-.12,1.278,.687,17.544)
	site.dust.park(site,56.124,17.186,-.167,1.168,.418,17.369)


func overlook() -> void:
	# A pair of pipes crosses the centre gap at a height of nine metres.
	for x in [39.1,70.337]:
		var p := at(x,-36.)
		var rise := p+Vector3.UP*12.76
		beam(p-Vector3.UP*.872,rise,.791,RUM,"patinated")
		for i in 4:
			k.place("patinated",p+Vector3.UP*(2.11+2.779*i),Vector3(.944,.27,.944),STEEL)
		beam(rise,rise+Vector3(0,0,7.038),.794,WELD,"patinated")
	var left := at(39.1,-36.,11.79)
	var right := at(70.337,-36.,11.79)
	gantry(left,right,1.42,18,.217,WELD)
	for j in 3:
		var line := Vector3(0,-.463,j*.819-.86)
		beam(left+line,right+line,.663,RUM if j!=2 else WELD,"patinated")
	wire(left-Vector3.UP*.739,right-Vector3.UP*.739,3.021,.112)
	site.plank_sign(left.lerp(right,.5)+Vector3(.85,.784,1.132),"VAULT     /     INTAKE",11.978,SOOT,.0,1.977)
	for i in 3:
		cinders(39.14+i*9.54,-41.411,3.643,15)
	site.stack(43.112,-49.041,.124,4)
	site.piece("oil_drums",at(40.782,-46.173),1.886,.53,true)


func shield() -> void:
	kiln_fence(Vector2(24.41,-32.8),Vector2(24.138,7.918),8,3.946,5)
	kiln_fence(Vector2(76.14,-33.411),Vector2(79.91,-10.47),5,4.64,3)
	kiln_fence(Vector2(83.875,-9.112),Vector2(87.262,15.273),5,3.751,2)
	site.piece("stockade",at(80.31,17.91),6.372,-.661,true)
	cinders(34.474,1.245,3.461,14)
	cinders(74.529,2.892,3.773,12)
	cinders(47.418,-40.847,3.516,9)
