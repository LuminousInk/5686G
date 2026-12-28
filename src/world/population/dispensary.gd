extends "res://world/population/pilgrim_kit.gd"

# Reused canvas, the mission's own well and two different kinds of freight.
# The old first-aid desk still serves visitors on the opposite side of the lane.
func fill(yard) -> void:
	begin(yard,31023)
	marquee()
	triage()
	distribution()
	fuel()
	south_gate()
	end()


func pole(tip: Vector3,lean: Vector3,section := .173) -> void:
	var foot := at(tip.x+lean.x,tip.z+lean.z,-.381)
	beam(foot,tip+Vector3.UP*.448,section,OAK,"timber")
	site.shape(foot+Vector3.UP*1.488,Vector3(section*1.39,3.,section*1.39))
	for h: float in [.051,.269,.341]:
		beam(tip+Vector3.UP*h,tip+Vector3.UP*(h+.049),section+.044,IRON)
	for j in 2:
		var brace := foot+Vector3(1.38*(1-2*j),.205,-.44)
		beam(brace,foot+Vector3.UP*1.961,.098,SCRAP[2+j],"timber")


func marquee() -> void:
	var a := at(28.31,4.87,3.972)
	var b := at(36.28,3.15,6.619)
	var c := at(44.03,5.04,4.131)
	var d := at(45.19,16.111,4.68)
	var e := at(36.831,17.51,5.601)
	var f := at(28.739,16.244,3.286)
	for p: Vector3 in [a,b,c,d,e,f]:
		pole(p,Vector3(.144*sin(p.x),0,.211*cos(p.z)),.247 if p==b or p==e else .174)
	gantry(b-Vector3.UP*.414,e-Vector3.UP*.414,.406,11,.082,COAL)
	canvas(a,b,e,f,"a78255",31,.687)
	canvas(b,c,d,e,"843b33",34,.754)
	wire(b,at(36.2,-3.89,11.46),1.61,.071)
	wire(c,at(44.1,-2.77,5.26),.71,.04,true)
	wire(d,at(46.713,20.64,.53),.239,.053)
	wire(f,at(24.5,19.92,.27),.323,.04)
	for anchor: Vector3 in [at(46.713,20.64),at(24.5,19.92)]:
		beam(anchor-Vector3.UP*.29,anchor+Vector3(.114,.911,.142),.133,RUST)
	for p: Vector3 in [c,d,e]:
		var lamp := p+Vector3(.22,-1.409,.421)
		beam(p,lamp+Vector3.UP*1.36,.084,COAL)
		beam(lamp+Vector3.UP*1.356,lamp,.023,IRON)
		lamp_cage(lamp,.0,.184)
	wire(e+Vector3.DOWN*.673,d+Vector3.DOWN*.673,.751,.024,true)
	fabric(e+Vector3(0,-.587,.143),.193,2.316,3.141,24)
	var lintel := e.lerp(d,.581)+Vector3(.0,-1.913,.19)
	beam(e-Vector3.UP*1.781,d-Vector3.UP*1.966,.207,COAL,"timber")
	site.plank_sign(lintel,"PILGRIM   AID",5.116,TABARD,.157,.936)
	crossing(at(36.831,17.521,6.412),.157,2.677,LINEN)
	beam(e,e+Vector3.UP*1.941,.135,OAK,"timber")
	for j in 9:
		var top := a.lerp(f,(j+.5)/9.)-Vector3.UP*.614
		var h := 2.326+.263*sin(j*3.76)
		var mid := top-Vector3.UP*h*.496
		k.place("flaking",mid,Vector3(.081,h,1.416),MOSS if j%3 else SCRAP[j%6],
			Basis.from_euler(Vector3(.0,-.123*cos(j),-.114)))
	bags.run(site,Vector2(28.07,3.424),Vector2(28.692,16.633),4)
	bags.run(site,Vector2(28.692,16.633),Vector2(35.535,17.62),3)
	bags.run(site,Vector2(31.26,4.27),Vector2(35.919,3.69),4)
	wreckage(26.761,6.84,2.468,19)
	site.vehicle(44,24.577,12.36,-.782)


func triage() -> void:
	for i in 4:
		var p := at(31.419+.09*cos(i),6.32+i*2.702)
		var yaw := 1.571+sin(i*1.75)*.136
		stretcher(p,yaw,MOSS if i%2 else BLOOD,i in [0,3])
		site.shape(p+Vector3.UP*.312,Vector3(.832,.641,2.162),Basis(Vector3.UP,yaw))
		site.dust.gather(site,p.x,p.z,1.55,14)
	# Match the two cots under the forward roof to the travel beds at Gruene.
	for i in 2:
		var p := at(42.157,6.618+3.679*i)
		var yaw := -.451 if i else -.131
		stretcher(p,yaw,TABARD if i==0 else MOSS,i==1)
		site.shape(p+Vector3.UP*.311,Vector3(.836,.591,2.121),Basis(Vector3.UP,yaw))
	canisters(37.91,5.08,.167,4)
	site.desk(37.538,12.27,.641,"BANDAGES",76,true)
	site.hire("porter-los-1","Novice Bess",36.779,11.381,.637,
		"Leave the clean linen here. Tie a knot in the corner if it went through the fever ward.","","aid")
	site.hire("medic","Mercy Four",34.309,8.778,-1.17,
		"Please state your name. If you have no name I can offer you a number.")
	site.hire("rose-1","Sister Inez",40.508,8.391,.931,
		"Two from the train. One walked in. One came tied to a door. Both stayed for supper.","lunch")
	site.stack(34.,15.54,-.217,5)
	site.stack(43.981,14.959,.073,2)
	site.piece("barrels",at(30.527,2.242),2.061,-.765,true)
	site.piece("oil_drums",at(26.163,18.323),2.231,.194,true)
	wreckage(28.671,18.78,1.567,11,false)


func distribution() -> void:
	site.truck("water",69.741,9.72,-.314,.939)
	site.truck("cargo",77.396,13.873,-.139,.868)
	site.piece("cistern",at(80.116,5.718),6.663,1.111,true)
	site.piece("barrels",at(81.123,13.821),2.437,-.176,true)
	site.desk(63.858,10.881,-.432,"WATER   RATION",68)
	site.hire("porter-bayou-1","Lita Ramos",64.392,9.779,-.437,
		"A clean jug gets a full measure. I wash the others first. Takes a little longer.","canteen","case")
	site.hire("porter-los-1","Rye Mendoza",73.129,14.737,-.896,
		"Forty jugs on the manifest, thirty-nine in the bed. Check the ditch coming in.","","case")
	var tap := at(66.602,10.936)
	beam(tap-Vector3.UP*.31,tap+Vector3.UP*1.49,.174,STEEL,"patinated")
	for j in 3:
		var p := tap+Vector3(0,1.087+.123*j,0)
		beam(p,p+Vector3.UP*.061,.233,IRON,"patinated")
	beam(tap+Vector3.UP*1.43,tap+Vector3(-.561,1.427,.263),.142,RUST,"patinated")
	beam(tap+Vector3(-.561,1.427,.263),tap+Vector3(-.566,1.218,.267),.137,STEEL,"patinated")
	wire(tap+Vector3.UP*.614,at(68.811,11.461,1.799),.804,.132)
	for i in 4:
		var p := at(63.746+.64*i,12.472+.167*i)
		k.place("patinated",p+Vector3.UP*.271,Vector3(.527,.551,.527),STEEL)
		k.place("drum",p+Vector3.UP*.551,Vector3(.453,.029,.453),GLASS)
		wire(p-Vector3.RIGHT*.267+Vector3.UP*.481,p+Vector3.RIGHT*.267+Vector3.UP*.481,-.431,.031)
	site.stack(73.917,8.611,-.083,4)
	site.stack(78.561,18.73,-.287,5)
	wreckage(80.481,19.831,2.13,21,false)
	site.dust.gather(site,64.06,12.112,4.67,68)


func fuel() -> void:
	# The flamer crew store their fuel separately, behind a blast wall.
	bags.run(site,Vector2(62.17,3.47),Vector2(69.34,4.28),5)
	bags.run(site,Vector2(62.17,3.47),Vector2(61.84,-.884),3)
	canisters(65.031,2.35,-.119,7)
	site.piece("oil_drums",at(68.749,1.427),2.353,1.43,true)
	site.stack(72.234,2.267,.089,4)
	var a := at(62.353,3.664,6.037)
	var b := at(69.592,4.277,3.849)
	pole(a,Vector3(.163,0,-.04))
	pole(b,Vector3(-.178,0,.094))
	fabric(a-Vector3.UP*.28,-.13,1.713,3.476,35)
	wire(a,b,.848,.049,true)
	wire(a,at(63.841,-3.049,7.001),.661,.049)
	site.plank_sign(at(65.756,4.412,1.698),"DELIVERANCE",3.871,"633427",-.121,.714)
	for x: float in [64.479,67.061]:
		beam(at(x,4.102),at(x,4.102,2.069),.132,OAK,"timber")
	site.hire("warden","Sister Chayo",61.334,4.796,-.514,
		"Deliverance has a second valve under the strap. Close that one first or leave the tank where it is.")
	site.dust.gather(site,63.29,4.521,2.84,53)


func south_gate() -> void:
	# Only the shoulders of the highway spur have cover.
	bags.run(site,Vector2(39.57,22.981),Vector2(45.856,21.371),4)
	bags.run(site,Vector2(59.349,20.511),Vector2(64.716,22.961),3)
	site.vehicle(47,62.395,17.98,.564)
	site.rubble(66.813,23.173,2.817,11)
	site.dust.gather(site,46.64,23.211,3.036,56)
	site.rubble(36.313,22.619,2.774,9)
	site.hire("rose-1","Gate Sister Angel",46.839,19.878,.461,
		"If you can walk, go on up to the courtyard. If you can't, wave to the tent.")
	var tip := at(60.274,20.995,6.04)
	pole(tip,Vector3(.31,0,.101))
	fabric(tip+Vector3(0,-.328,.087),-.497,1.968,3.223,30)
	wire(tip,at(62.353,3.664,6.037),1.495,.061)
	wire(tip,at(69.592,4.277,3.849),1.217,.043,true)
	site.plank_sign(at(60.511,21.31,1.681),"SOUTH   GATE",3.328,COAL,-.497,.749)
	site.stack(61.871,20.734,.643,3)
	wreckage(42.419,23.994,1.748,14,false)
