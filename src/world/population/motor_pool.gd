extends "res://world/population/road_hardware.gd"

# West entrance, pit crew, chop shops and south flag line. Through traffic
# can use the whole gap between rows five and six from the west gate.


static func staff(site,_key: String) -> void:
	new().fill(site)


func fill(site) -> void:
	yard = site
	start(site.art,Vector3.ONE)
	rng.seed = 20819
	tower(28.52,3.72,6.24,-1.32,"Lynx Cantú",3)
	west_gate()
	approach()
	court()
	marker()
	workshops()
	southern_line()
	preload("res://world/population/bowl.gd").new().fill(site)
	yard = null
	k = null


func west_gate() -> void:
	var z := -9.83
	var b := Basis(Vector3.UP,-PI*.5)
	var center: Vector3 = yard.at(28.11,z)
	var deck := center+Vector3.UP*8.03
	for side: int in [-1,1]:
		var p := deck+Vector3(0,.0,6.13*side)
		var foot: Vector3 = yard.at(p.x,p.z)
		beam(foot-Vector3.UP*.47,p+Vector3.UP*1.45,.31,IRON)
		var toe: Vector3 = yard.at(25.61,p.z)
		beam(toe,p-Vector3.UP*1.62,.225,WELD)
		yard.part("flaking",foot+Vector3.UP*.68,Vector3(1.24,1.79,1.16),COPPER,Basis.IDENTITY,true)
		yard.part("flaking",toe+Vector3.UP*.48,Vector3(1.07,1.21,1.11),WELD,Basis.IDENTITY,true)
		for n in 8:
			var q := p-Vector3.UP*(1.34+.703*n)
			k.place("steel",q,Vector3(.413,.218,.431),CREAM if n%3 else ROUGE)
		var pole := p+Vector3(0,3.25,side*1.47)
		beam(p,pole,.187,WELD)
		beam(p-Vector3.UP*1.33,pole+Vector3(0,-.23,1.24*side),.139,IRON)
		pennant(pole,-PI*.5,2.15,5.67,2+side)
		yard.rubble(24.84,p.z,1.42,9)
		yard.lamp(p+Vector3(-.41,-1.19,0))
		var row := Vector3(0,0,side*4.89)
		var lamp := deck+row+Vector3.UP*1.32
		for j in 3:
			k.place("patinated",lamp,Vector3(.286,.223,.286),TAR,b*Basis(Vector3.RIGHT,PI*.5))
			k.place("beacon",lamp+b.z*.139,Vector3(.202,.202,.06),LAMP,b)
			lamp -= Vector3.BACK*.36*side
	gantry(deck-Vector3(0,1.16,6.28),deck+Vector3(0,-1.16,6.28),2.29,13,.179,IRON)
	yard.plank_sign(deck+b.z*.27,"ASPHALT   COMANCHES",12.11,TAR,-PI*.5,1.92)
	yard.plank_sign(deck-b.z*.274,"MIND   THE   AXLE   WEIGHT",11.88,ROUGE,PI*.5,1.85)
	for i in 12:
		var p := deck+Vector3(-.46,-1.023,i*.994-5.44)
		k.place("lamp" if i not in [3,9] else "steel",p,Vector3(.123,.086,.941),ROUGE)
	engine(deck+Vector3.UP*1.84,b,1.62)
	wire(deck+Vector3(0,1.,-6.),deck+Vector3(0,1.,6.),.731,.041,true)
	wire(deck+Vector3(0,.85,-6.),deck+Vector3(10.,-.04,-13.),1.74,.051)
	wire(deck+Vector3(0,1.,6.),deck+Vector3(11.,.21,4.),1.67,.051)
	light(deck-Vector3.UP*2.3,"ffd394",7.56)
	yard.dust.park(yard,21.52,-10.39,PI*.5,.942,.513,24.39)
	yard.dust.park(yard,26.73,-9.41,PI*.51,.963,.41,11.47)
	stack(24.2,-15.41,4)
	stack(23.72,-16.69,3)
	yard.piece("barrels",yard.at(24.67,-4.3),1.93,.27,true)
	yard.hire("los-2","Toby Trejo",23.1,-4.9,-1.89,
		"Keep the pump numbers on your left till you see the ring.|Fastest way to lose a rig is to run over a hose.")


func court() -> void:
	# Rawls, the V8 and the quest bike stay at the original three locations.
	var top: Vector3 = yard.at(34.1,-28.)+Vector3.UP*5.36
	for side: int in [-1,1]:
		var a := top+Vector3(3.77*side,.76,-4.821)
		var b := top+Vector3(3.77*side,-.45,4.74)
		for v: Vector3 in [a,b]:
			var p: Vector3 = yard.at(v.x,v.z)
			beam(p-Vector3.UP*.72,v+Vector3.UP*1.56,.189,IRON)
			k.place("patinated",p+Vector3.UP*.82,Vector3(.451,1.73,.451),ROUGE)
			yard.shape(p+Vector3.UP*1.23,Vector3(.31,2.56,.31))
		beam(a,b,.169,SCRAP[4])
		beam(a,b+Vector3.UP*.43,.124,COPPER)
		if side>0:
			pennant(a+Vector3.UP*1.47,-1.31,2.24,4.32,1)
			wire(b+Vector3.UP*1.31,Vector3(42.,8.68,-26.41),1.88,.071)
	for i in 13:
		if i in [3,11]:
			continue
		var gap := i-6.
		var b := Basis(Vector3.BACK,-.051*signf(gap))*Basis(Vector3.RIGHT,.119)
		var q := top+Vector3(.633*gap,.26-.057*absf(gap),0)
		k.place("steel",q,Vector3(.643,.14,9.87),ROUGE if i%4 else SCRAP[2],b)
		k.place("steel",q+Vector3(.083,.12,0),Vector3(.063,.18,9.89),IRON,b)
	yard.plank_sign(top+Vector3(-3.96,-.38,-.59),"ROAD   CHIEF",7.82,ROUGE,-PI*.5,1.19)
	var wall := top+Vector3(3.27,-2.87,-.36)
	for i in 12:
		var height := 2.67+.73*sin(i*4.93)
		var q := wall+Vector3(0,-.39,-3.23+i*.605)
		k.place("timber",q,Vector3(.137,height,.591),SCRAP[i%6],Basis(Vector3.RIGHT,sin(i*1.64)*.094))
	yard.plank_sign(wall+Vector3(-.19,.47,-.63),"CUTTER   RAWLS",4.71,TAR,-PI*.5,.93)
	yard.piece("oil_drums",yard.at(36.37,-32.33),1.64,.412,true)
	yard.stack(35.84,-24.49,-.041,3)
	yard.rail(Vector2(37.77,-32.81),Vector2(37.88,-23.72),true,1.28)
	yard.vehicle(45,30.74,-20.9,-.83)
	yard.hire("porter-los-1","Rae Sosa",29.4,-23.68,-1.29,
		"Round the west side for the race. If you're here for payroll, take it up with Rawls.","parts","case")
	light(top-Vector3.UP*2.05,"ffb161",6.79)
	for j in 3:
		yard.dust.gather(yard,22.61+j*4.87,-33.-j*.54,2.74,37)
	yard.dust.park(yard,16.78,-32.7,2.67,.971,.441,14.2)


func marker() -> void:
	# A trade post built against the two back legs of the old mascot.
	var top: Vector3 = yard.shade(31.86,20.77,7.34,5.17,3.71,"94553a")
	yard.desk(30.68,20.64,-1.29,"OIL   RAGS",71,true)
	yard.hire("porter-los-1","Celia Park",31.84,20.36,-1.51,
		"Bell means fill up. Two bells means clear out.","tire","parts")
	yard.vehicle(45,29.18,25.63,.62)
	yard.stack(34.31,22.47,.14,4)
	yard.piece("barrels",yard.at(29.26,27.34),1.389,.19)
	yard.piece("pallets",yard.at(34.96,26.74),2.21,.279)
	yard.rubble(34.38,28.61,1.89,12)
	stack(31.83,27.42,4)
	stack(33.26,27.61,3)
	for j in 3:
		var p: Vector3 = yard.at(33.1+j*1.48,13.14)
		var pole := p+Vector3.UP*(5.72+.76*j)
		beam(p,pole,.137,COPPER)
		pennant(pole,-1.93,1.482,3.94,j+1)
	wire(Vector3(31.7,7.95,24.7),Vector3(34.81,8.54,13.14),2.47,.061)
	wire(top+Vector3(-3.2,0.,2.01),Vector3(30.6,6.32,25.),.66,.039,true)


func workshops() -> void:
	for j in 4:
		var x := 48.+j*18.
		var p: Vector3 = yard.at(x,-61.23)
		var top := p+Vector3.UP*8.02
		yard.dust.park(yard,x,-61.33,.051*j,.942,.421,11.92)
		yard.piece("oil_drums",yard.at(x-5.1,-61.),1.846,j*.634,true)
		yard.stack(x+5.33,-59.79,-.07*j,2+j%3)
		stack(x-3.19,-60.77,3+j%2)
		for side: int in [-1,1]:
			var q := p+Vector3(side*6.21,0,0)
			beam(q,q+Vector3.UP*7.69,.23,IRON)
			beam(q+Vector3.UP*4.69,top+Vector3(6.11*side,-1.32,3.),.181,WELD)
			for i in 4:
				k.place("steel",q+Vector3.UP*(.31+i*.399),Vector3(.403,.354,.407),GOLD if i%2 else TAR)
		gantry(top+Vector3(-6.31,-1.633,2.56),top+Vector3(6.31,-1.633,2.56),1.01,10,.14,COPPER)
		if j==0:
			engine(p+Vector3(.71,1.24,1.87),Basis(Vector3.UP,.22),1.18)
			k.place("steel",p+Vector3(.71,.41,1.87),Vector3(2.02,.807,2.02),IRON)
		elif j==1:
			yard.vehicle(46,x,-59.74,3.22)
			beam(top+Vector3(-.79,-.72,2.66),p+Vector3(0,2.4,2.76),.074,IRON)
			beam(top+Vector3(.82,-.72,2.66),p+Vector3(0,2.4,2.76),.061,IRON)
		elif j==2:
			yard.vehicle(45,x+1.44,-58.42,.19)
			yard.vehicle(47,x-.29,-58.42,.28)
			yard.vehicle(45,x-2.19,-57.95,.417)
		else:
			yard.truck("ammo",x,-57.89,.099,.8)
		if j!=1:
			pennant(top+Vector3(-6.06,-.64,2.81),-.11,1.69,4.74,2+j)
			beam(top+Vector3(-6.03,-1.67,2.61),top+Vector3(-6.07,.49,2.82),.138,IRON)
	yard.hire("los-2","Paz Luna",62.54,-56.64,.37,
		"The bus takes eight plugs a week. Better than pulling it myself.","wire","parts")
	yard.hire("porter-ironmongers-1","Luis Castro",89.2,-57.4,-.63,
		"I can patch a tread while you watch the first heat.","tire","parts")


func southern_line() -> void:
	# The retaining fence follows the shoulder. Leave two marks in the dust
	# where bikes drop through the break between the east and west yards.
	var last := Vector3.ZERO
	for j in 19:
		var x := 43.71+j*4.87
		var z := 32.71+.969*sin(j*1.33)
		var p: Vector3 = yard.at(x,z)
		var top := p+Vector3(.38*sin(j*1.91),3.83+rng.randf_range(-.64,1.291),-.14)
		beam(p-Vector3.UP*.74,top,.139,SCRAP[j%6])
		if j>0 and j not in [5,6,12]:
			wire(last,top,.461,.061)
			wire(last+Vector3.DOWN*.891,top+Vector3.DOWN*.891,.51,.089)
			var a: Vector3 = yard.at(last.x,last.z)
			yard.rail(Vector2(a.x,a.z),Vector2(x,z),true,1.163)
			for n in 7:
				var q := a.lerp(p,(n+.51)/7.)
				var h := rng.randf_range(.672,2.661)
				k.place("flaking",q+Vector3.UP*(h*.49),Vector3(.735,h,.091),
					ROUGE if j%6==0 else SCRAP[n%6],Basis(Vector3.BACK,.093*sin(n)))
		if j in [1,3,8,14,16]:
			pennant(top,.092,1.672,3.73,j)
			yard.rubble(x,z+1.64,2.21,12)
		else:
			yard.dust.gather(yard,x,z+.97,2.94,42)
		last = top
	yard.vehicle(46,81.42,38.81,1.01)
	yard.vehicle(44,106.54,37.91,-2.31)
	yard.vehicle(45,98.14,32.,-.14)
	yard.truck("cargo",52.63,38.14,1.13,.91)
	yard.dust.park(yard,67.,27.91,.14,.941,.361,26.81)
	yard.dust.park(yard,99.31,25.12,-.296,.819,.321,32.1)
	for j in 11:
		var x := 47.41+j*7.56
		var z := 40.13+2.26*sin(1.731*j)
		yard.rubble(x,z,2.71+sin(j*2.01),7+j%11,j%4==1)


func approach() -> void:
	# Salvage is sorted on the verges. The central gap and the pullout to
	# the chief's office are open to the player truck.
	var last := Vector3.ZERO
	for n in 5:
		var x := 6.24+n*4.28
		var z := -3.78+sin(n*.768)*.814
		var p: Vector3 = yard.at(x,z)
		var pole := p+Vector3(.12*cos(n*1.46),2.76+cos(n*.67)*1.333,-.162)
		beam(p-Vector3.UP*.37,pole,.116,WELD)
		if n>0:
			wire(last,pole,.504,.032,n==2)
			yard.rail(Vector2(last.x,last.z),Vector2(x,z),true,.88)
			for j in 5:
				if j==2 or n==3 and j==4:
					continue
				var end := last.lerp(pole,(j+.5)*.2)
				var q: Vector3 = yard.at(end.x,end.z)
				var height := .813+.56*sin(n*3.07+j*1.49)
				k.place("flaking",q+Vector3(0,height*.46,-.24),Vector3(.92,height,.068),
					SCRAP[(j+n)%6],Basis(Vector3.BACK,.132*cos(n+j))*Basis(Vector3.RIGHT,-.18))
		yard.rubble(x+.62,z+.603,1.89,7)
		last = pole
	var warning: Vector3 = yard.at(13.46,-4.78)
	var brace := Basis(Vector3.UP,-1.01)
	for side: int in [-1,1]:
		var p := warning+brace.x*(.84*side)
		beam(p-Vector3.UP*.48,p+Vector3.UP*1.81,.082,IRON)
	yard.plank_sign(warning+Vector3.UP*1.39,"LOW   GEAR",2.38,ROUGE,-1.01,.609)
	yard.piece("oil_drums",yard.at(14.99,-4.89),1.361,-.247,true)
	stack(18.36,-4.27,2)
	stack(17.49,-3.62,3)
	yard.hire("porter-los-1","Leah Skye",19.669,-4.853,-1.894,
		"Keep to the middle. I just finished picking up the last axle.","parts","tire")
	for n in 6:
		var x := 5.62+n*3.14
		var z := -16.54+.454*sin(n*1.523)
		var p: Vector3 = yard.at(x,z)
		var h := .94+.56*sin(n*3.72)
		var b := Basis(Vector3.BACK,.084*sin(n*.75))
		yard.part("flaking",p+Vector3.UP*.304,Vector3(.63,.87,.68),IRON,b,true)
		beam(p-Vector3.UP*.3,p+b.y*h,.179,COPPER)
		k.place("steel",p+b.y*(h-.101),Vector3(.206,.176,.213),CREAM,b)
		yard.dust.gather(yard,x-.647,z-.77,2.932,42)
		if n in [0,3,4]:
			yard.rubble(x,z-1.561,1.8,11)
	yard.stack(17.81,-15.611,.056,3)
	yard.vehicle(47,21.31,-15.813,-1.73)
	yard.piece("pallets",yard.at(9.17,-19.15),2.11,.37)
