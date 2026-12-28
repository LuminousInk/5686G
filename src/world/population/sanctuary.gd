extends "res://world/population/pilgrim_kit.gd"

# The north/south gap takes a truck. The older barricade remains at z=-12
# and the quest, church and treatment room are all north of that line.
static func staff(yard,_key: String) -> void:
	new().fill(yard)


func fill(yard) -> void:
	begin(yard,163107)
	parapets()
	gate_watch()
	watch()
	procession()
	preload("res://world/population/votives.gd").new().fill(site)
	preload("res://world/population/dispensary.gd").new().fill(site)
	preload("res://world/population/court_well.gd").new().fill(site)
	end()


func parapets() -> void:
	# Land the corner braces on the two existing cloister fronts.
	for side: int in [-1,1]:
		var x := 54.+17.*side
		var front := at(x,-3.71)
		var sill := front+Vector3.UP*7.912
		for col in 6:
			for row in 10:
				var q := front+Vector3((col-2.5)*1.127+(row%2)*.172,row*.677+.289,.023)
				if row>3 and (col==0 or col==5):
					continue
				var style := "flaking" if row in [0,3,7] or col==1 else "stone"
				var stone: String = QUARRY[(col*3+row+side+7)%7]
				k.place(style,q,Vector3(1.106,.656,rng.randf_range(.227,.419)),stone)
		for edge: int in [-1,1]:
			var foot := front+Vector3(3.15*edge,-.616,1.193)
			beam(foot,sill+Vector3(edge*3.11,-.76,.0),.988,QUARRY[1],"flaking",1.611)
			site.shape(foot+Vector3(0,3.5,-.388),Vector3(1.,7.1,1.55))
			for j in 5:
				var ledge := front+Vector3(3.15*edge,1.37*j+.339,1.19-.193*j)
				k.place("stone",ledge,Vector3(1.182,.285,1.931),QUARRY[j])
			k.place("flaking",sill+Vector3(3.13*edge,-.149,.0),Vector3(1.711,.524,2.38),LINEN)
		var bracket := sill+Vector3(0,1.32 if side<0 else .182,1.49)
		beam(bracket+Vector3.UP*.597,bracket+Vector3(0,-.351,-2.),.182,OAK,"timber")
		fabric(bracket,.081*side,3.728,7.421 if side<0 else 6.03,side+3)
		for j in 6:
			var z := -8.94-4.64*j
			var base := at(x+side*3.97,z)
			var top := base+Vector3(-.493*side,7.63,-.1)
			beam(base-Vector3.UP*1.643,top,.964,QUARRY[j],"flaking",1.023)
			k.place("stone",top,Vector3(1.321,.39,1.462),LINEN)
			if j%2:
				wreckage(base.x+side*.91,z+.365,2.36,18)
				beam(top,base+Vector3(1.078*side,1.02,3.763),.203,SCRAP[j],"timber")
		for j in 13:
			var z := -6.272-2.594*j
			if j in [4,5,9]:
				continue
			var top := at(x+side*3.16,z,8.327)
			var high := rng.randf_range(.76,1.76)
			k.place("flaking",top+Vector3.UP*(high-1.36)*.5,Vector3(1.16,high,1.869),QUARRY[j%7])
			k.place("stone",top+Vector3.UP*(high-.702),Vector3(1.369,.211,1.953),QUARRY[(j+3)%7])
			if j%3==0:
				beam(top+Vector3.DOWN,top+Vector3(.813*side,3.147,.141*j),.167,OAK,"timber")
		wreckage(x+3.6*side,-1.44,3.91,29)
		wreckage(x-1.69*side,-.67,2.1,19)


func gate_watch() -> void:
	bags.run(site,Vector2(41.821,-12.618),Vector2(48.664,-12.181),4)
	bags.run(site,Vector2(59.251,-12.164),Vector2(66.193,-12.74),4)
	for side: int in [-1,1]:
		var x := 53.148+side*5.399
		var hook := at(x,-2.557,7.527)
		beam(hook-Vector3.BACK*1.74,hook+Vector3(0,.0,.682),.159,OAK,"timber")
		fabric(hook+Vector3(.0,-.273,.697),side*.013,1.771,3.294,side+6)
		var lamp := at(x,-2.144,3.259)
		beam(hook,lamp,.049,IRON)
		lamp_cage(lamp,0.,.234)
		var rise := at(x,-9.776,6.754)
		beam(rise,rise+Vector3.BACK*1.788,.157,OAK,"timber")
		fabric(rise,.0+PI,1.74,4.154,side+4)
		var inner_lamp := at(x,-9.89,1.981)
		beam(inner_lamp,inner_lamp+Vector3(0,0.,1.355),.126,OAK,"timber")
		lamp_cage(inner_lamp,.0,.193)
		wreckage(53.71+side*12.741,-.917,1.687,14)
	wire(at(36.23,-3.618,12.644),at(47.969,-3.476,8.582),1.349,.048,true)
	wire(at(58.171,-3.292,8.38),at(71.481,-5.488,10.241),1.879,.049,true)
	site.dust.gather(site,53.091,-6.614,4.871,55)


func watch() -> void:
	# The bell frame reuses the western cloister roof. Its steps are on the
	# outside so the watch can be changed while the hospital is in use.
	var deck := at(36.32,-7.23,10.961)
	for i in 13:
		var p := deck+Vector3((i-6)*.567,.031*sin(i*2.24),0)
		k.place("timber",p,Vector3(.549,.216,6.419),SCRAP[i%6])
	site.shape(deck,Vector3(7.38,.237,6.33))
	for side: int in [-1,1]:
		var rail := deck+Vector3(3.349*side,.145,-2.93)
		guard(rail,rail+Vector3.BACK*5.82,4,OAK)
		var corner := rail+Vector3.BACK*5.82
		for point: Vector3 in [rail,corner]:
			var base := point-Vector3.UP*3.631
			var tip := point+Vector3(.316*side,4.421+.247*side,.094)
			beam(base,tip,.348,OAK,"timber")
			beam(base,point+Vector3(-side*3.052,-.07,.092),.187,STEEL)
			beam(point+Vector3.DOWN*2.,point+Vector3(side*1.32,.0,0),.168,RUST)
			beam(tip-Vector3.UP*1.639,tip+Vector3(-side*2.25,-.153,0),.241,COAL,"timber")
		var eave := deck+Vector3(side*4.42,4.46+.38*side,-3.81)
		beam(eave,eave+Vector3.BACK*7.7,.232,OAK,"timber")
		for i in 10:
			var q := rail+Vector3(side*.142,.543,i*.631)
			k.place("flaking",q,Vector3(.113,1.344,.669),SCRAP[(i+2)%6],Basis(Vector3.RIGHT,.085*sin(i)))
	beam(deck+Vector3(-4.76,4.16,2.932),deck+Vector3(4.76,4.86,2.932),.26,COAL,"timber")
	for i in 17:
		var u := (i-8)*.536
		if i in [4,14]:
			continue
		var b := Basis.from_euler(Vector3(-.031,.0,.085))
		k.place("steel",deck+Vector3(u,4.81+.085*u,.07),Vector3(.54,.16,7.97+.54*sin(i)),SCRAP[i%6],b)
		k.place("steel",deck+Vector3(u+.218,4.94+.085*u,.068),Vector3(.051,.125,7.837),STEEL,b)
	for j in 6:
		var c := deck+Vector3(-2.893+j*1.166,1.13,2.97)
		k.place("flaking",c,Vector3(1.23,2.34-.16*sin(j),.216),OXIDE if j==0 else SCRAP[j%6])
		k.place("timber",c+Vector3(0,-.79,.153),Vector3(1.167,.22,.137),OAK)
	site.hire("warden","Sister Luzia",deck.x+.94,deck.z+1.34,.307,
		"The fence is down past the ditch. My orders are to watch the road to Gruene.","","",11.079)
	var foot := deck+Vector3(-2.68,-.114,-1.926)
	var top := foot+Vector3(-.438,11.71,.41)
	beam(foot,top,.236,COAL)
	for i in 8:
		var p := foot.lerp(top,.532+i*.065)
		beam(p+Vector3.LEFT*.874,p+Vector3.RIGHT*.874,.085,RUST)
		if i<7:
			beam(p+Vector3.LEFT*.826,p+Vector3(.834,.674,.024),.08,STEEL)
	k.place("beacon",top,Vector3.ONE*.361,"ff5c1e")
	wire(top-Vector3.UP*.767,at(22.,-24.,1.6),2.576,.051)
	wire(top-Vector3.UP*3.107,at(65.,-40.,21.28),3.179,.067)
	ladder(32.761,-4.016,deck.y-11.3,deck.y+.353)
	crossing(deck+Vector3(1.728,6.161,3.24),-.11,4.652,COAL)
	beam(deck+Vector3(1.728,1.45,3.24),deck+Vector3(1.728,6.77,3.24),.178,OAK,"timber")
	for side: int in [-1,1]:
		lamp_cage(deck+Vector3(3.461*side,2.03,3.244),.0,.338)
	# A lower, bomb-damaged lean-to on the other flank.
	var anchor := at(71.54,-6.116,7.62)
	for i in 8:
		var p := anchor+Vector3(-3.14+i*.881,0,0)
		var last := p+Vector3(.171*sin(i),4.69-.349*i,-2.3)
		beam(p,last,.176,OAK,"timber")
		beam(p,last+Vector3(-.14,1.281,-.73),.066,RUST)
		if i<5:
			beam(last,last+Vector3(.84,-.31,0),.187,COAL,"timber")
		beam(last,last+Vector3(.13,-.22,-5.18+.418*i),.137,SCRAP[i%6],"timber")
	canvas(anchor+Vector3(-3.09,4.51,-7.31),anchor+Vector3(1.,3.05,-5.61),
		anchor+Vector3(1.,3.227,-2.216),anchor+Vector3(-3.16,4.69,-2.314),"816448",11,.518)


func procession() -> void:
	var p := at(53.,-9.16)
	# Broken paving outlines the old processional way. No raised step in it.
	for side: int in [-1,1]:
		for j in 24:
			var x := 53.28+side*4.63+.198*sin(j*.56)
			var z := 13.46-j*1.733
			if j in [3,4,12,14,17,19]:
				continue
			var q := at(x,z,.033)
			k.place("stone",q,Vector3(.372,.136,1.608),QUARRY[(j+1)%7],Basis(Vector3.UP,.123*sin(j*2.1)))
			site.dust.gather(site,x+.315*side,z,.72,17)
		for j in 4:
			var z := -6.873-j*8.119
			var pad := at(54.+12.343*side,z)
			var base := pad+Vector3.UP*3.517
			beam(base,pad,.142,OAK,"timber")
			lamp_cage(base,.0,.227)
			if j<3:
				wire(base,base+Vector3(0,0,-8.119),.86,.047)
				wire(base-Vector3.UP*.1,base+Vector3(-.267,.123,-8.119),1.67,.028)
	# Dressing remains on the outer two metres against the old stone arches.
	for j in 5:
		var z := -9.648-j*5.015
		if j!=3:
			var foot := at(67.313,z)
			beam(foot,foot+Vector3(.493,1.172,.233),.149,SCRAP[j],"timber")
			wreckage(67.031,z,.871,7)
	var ladder_top := p+Vector3(-12.923,6.568,-10.269)
	wire(ladder_top,at(40.261,-7.81,6.421),1.188,.056)
	site.stack(43.69,-6.91,.03,2)
	site.piece("barrels",at(64.16,-9.41),1.734,.62,true)
	site.piece("cistern",at(78.8,-19.71),6.74,.481,true)
	site.piece("oil_drums",at(78.17,-15.15),2.362,.216,true)
	site.dust.park(site,52.113,7.16,.016,1.4,.438,22.914)
	site.dust.park(site,53.478,18.43,-.169,1.1,.318,17.624)
