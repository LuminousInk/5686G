extends "res://world/population/recon.gd"

# AF repair line, forward aid and the two bunker ramparts. Both access
# ramps and the document pickup at (51,15) stay in the original sector.
const Recovery = preload("res://world/population/airlift.gd")


static func staff(yard,_key: String) -> void:
	new().fill(yard)


func fill(yard) -> void:
	open(yard,170409)
	bunker(35.,false)
	bunker(78.,true)
	approach()
	flight_line()
	recon()
	recovery()
	close()


func bunker(x: float,east: bool) -> void:
	var roof := at(x,7.,8.49)
	var side := -1 if east else 1
	var station := roof+Vector3(0,1.154,6.647)
	# Rails on the blind edges. The front carries shuttered searchlights.
	for wing: int in [-1,1]:
		var corner := roof+Vector3(10.04*wing,.01,-6.59)
		guard(corner,corner+Vector3.BACK*13.34,7,IRON)
		guard(corner+Vector3.BACK*13.34,station+Vector3(wing*6.642,-1.14,0),3,OXIDE)
		var anchor := station+Vector3(wing*8.82,1.31,.98)
		beam(anchor-Vector3.UP*3.14,anchor+Vector3.UP*.55,.178,STEEL)
		beam(anchor-Vector3.UP*.38,anchor+Vector3(0,-2.89,-1.31),.114,IRON)
		ensign(anchor,.073*wing,2.286,6.771,wing+side+2)
		var bracket := station+Vector3(5.862*wing,1.322,-.17)
		beam(bracket-Vector3.UP*2.64,bracket,.181,IRON)
		stack_light(bracket,.21*wing,3 if wing==side else 2)
		for j in 5:
			var p := roof+Vector3(10.746*wing,-5.668,-4.9+2.41*j)
			var spread := rng.randf_range(.78,1.421)
			k.place("flaking",p+Vector3.UP*(.3*sin(j)),Vector3(.134,5.63*spread,2.199),FLAKE[j%6],
				Basis(Vector3.RIGHT,.055*cos(j)))
			beam(p+Vector3(0,-1.13,-1.),p+Vector3(0,2.76,1.),.158,STEEL)
	var name := "AIR  RECOVERY    /    04" if east else "TEXAS   BROTHERHOOD"
	var color := SLATE if east else INK
	gantry(station+Vector3(-6.63,-1.13,0),station+Vector3(6.63,-1.13,0),2.064,9,.136,STEEL)
	site.plank_sign(station+Vector3(0,-.119,.236),name,11.56,color,0.,1.896)
	for offset in [-4.5,-2.25,0.,2.25,4.5]:
		var q := station+Vector3(offset,.94,.41)
		k.place("steel",q,Vector3(1.32,.178,.42),SOOT)
		k.place("lamp",q+Vector3(0,-.105,.163),Vector3(1.19,.086,.164),LAMP)
	# The two crews race for the same radio net with makeshift antennae.
	var high := array(roof+Vector3(side*7.79,0,-1.62),6.47 if east else 9.73,.19*side)
	wire(high,station+Vector3(-side*6.517,.628,-.15),2.17,.048)
	wire(high,roof+Vector3(-side*5.87,.49,-5.68),1.76,.063)
	var blind := roof+Vector3(-side*6.24,.19,3.03)
	k.place("steel",blind,Vector3(5.07,.42,4.07),SOOT)
	for wing: int in [-1,1]:
		for end: int in [-1,1]:
			var p := blind+Vector3(2.182*wing,0.,1.54*end)
			beam(p,p+Vector3.UP*2.82,.158,IRON)
		k.place("flaking",blind+Vector3(2.21*wing,.767,0),Vector3(.129,1.071,3.21),MOSS)
	for i in 9:
		if i==2 and east:
			continue
		var r := blind+Vector3((i-4)*.603,2.74-.031*i,0)
		k.place("steel",r,Vector3(.67,.163,4.158),FLAKE[i%6],Basis(Vector3.RIGHT,-.097))
	k.place("flaking",blind+Vector3(0,.718,1.61),Vector3(4.531,1.081,.127),INK)
	site.hire("recon" if east else "tex_bos-1","Squire Byrd" if east else "Knight Leal",
		blind.x,blind.z,-.1*side,"Keep the approach to the south ramp clear.","","",blind.y+.203-at(blind.x,blind.z).y)
	for j in 5:
		var x0 := x-5.833*side+side*j*.523
		var p := at(x0,18.579+.268*j)
		range_light(p,side,j)
	var gate := at(x,14.672,6.731)
	light(gate+Vector3(0,-1.86,1.641))
	for wing: int in [-1,1]:
		var left := gate+Vector3(wing*2.565,-2.754,.179)
		k.place("steel",left,Vector3(.27,.57,.62),SOOT)
		k.place("beacon",left+Vector3.BACK*.34,Vector3(.173,.371,.13),LAMP)
		var bracket := left+Vector3(wing*.361,-.743,-.272)
		var bottom := at(x+wing*2.925,22.413,.928)
		beam(bracket,bottom,.117,MEDAL)
		beam(bottom,bottom-Vector3.UP*1.224,.147,OXIDE)
		for j in 5:
			var a := bracket.lerp(bottom,j*.235)
			beam(a,a-Vector3.UP*1.28,.074,STEEL)


func range_light(p: Vector3,side: int,n: int) -> void:
	beam(p-Vector3.UP*.132,p+Vector3.UP*.571,.101,SLATE)
	k.place("patinated",p+Vector3.UP*.55,Vector3(.163,.054,.163),IRON)
	k.place("beacon" if n!=2 else "round",p+Vector3.UP*.619,Vector3(.127,.14,.127),LAMP if side<0 else RED)


func approach() -> void:
	# The drive enters from the southwest. Keep the original spawn and the
	# diagonal corridor to the left hangar free of fixed barriers.
	bags.run(site,Vector2(21.,25.45),Vector2(28.71,25.885),4)
	bags.run(site,Vector2(21.,25.45),Vector2(20.682,18.32),5)
	bags.run(site,Vector2(40.47,24.46),Vector2(44.23,24.76),3)
	bags.run(site,Vector2(59.29,29.21),Vector2(66.02,29.08),4)
	bags.run(site,Vector2(81.97,25.163),Vector2(87.5,23.94),3)
	bags.run(site,Vector2(87.5,23.94),Vector2(88.1,18.25),5)
	fence(Vector2(-2.64,5.124),Vector2(-2.13,-32.64),9,2.78,5)
	fence(Vector2(92.4,24.73),Vector2(112.57,17.34),5,3.16,4)
	fence(Vector2(112.57,17.34),Vector2(112.38,-32.634),11,2.84,7)
	site.vehicle(46,6.23,8.972,.692)
	site.vehicle(44,4.52,-17.29,-2.632)
	site.piece("stockade",at(92.81,14.621),5.88,-.92,true)
	for j in 7:
		var x := 6.9+j*15.82
		var z := 36.66+sin(j*1.82)*3.74
		if j in [0,3,4]:
			continue
		site.rubble(x,z,3.37,13)
	for x in [5.168,18.73,43.81,56.61,87.163,103.2]:
		site.dust.gather(site,x,29.67,3.437,89)
	site.piece("oil_drums",at(25.66,24.22),1.812,.11,true)
	site.stack(42.11,20.33,.22,4)
	site.rubble(42.11,26.15,2.77,11)
	site.dust.park(site,37.147,27.13,.292,1.28,.487,17.46)
	site.dust.park(site,77.61,28.73,-.341,1.19,.392,11.41)


func flight_line() -> void:
	var patch := at(28.13,-14.36,7.31)
	gantry(patch-Vector3.RIGHT*6.87,patch+Vector3.RIGHT*6.67,1.074,11,.169,IRON)
	for side: int in [-1,1]:
		var p := patch+Vector3.RIGHT*(side*6.58)
		beam(p-Vector3.UP*7.83,p+Vector3.UP*1.19,.248,IRON)
		for j in 7:
			k.place("steel",p-Vector3.UP*(6.81-j*.281),Vector3(.316,.241,.351),GOLD if j%2 else INK)
		stack_light(p+Vector3.UP*1.13,.27*side,2)
	ensign(patch+Vector3(-5.15,.86,.31),.13,2.19,4.14,2)
	var winch := patch+Vector3(1.96,.14,.36)
	k.place("steel",winch,Vector3(2.176,1.41,1.347),GOLD)
	for side: int in [-1,1]:
		beam(winch+Vector3.RIGHT*side*.91,winch+Vector3.DOWN*3.328,.073,SOOT)
	beam(winch+Vector3.DOWN*3.321,winch+Vector3.DOWN*3.968,.153,IRON)
	site.plank_sign(patch+Vector3(0,.531,.284),"TOW    /    11",5.127,SLATE,.0,1.08)
	site.truck("cargo",32.41,-8.98,1.417,.881)
	site.vehicle(46,41.516,-5.08,-1.268)
	site.stack(26.37,-14.636,.346,4)
	site.stack(26.598,-12.87,.229,3)
	site.piece("oil_drums",at(23.74,-13.94),2.078,.08,true)
	site.hire("porter-ironmongers-1","Mechanic Cruz",28.63,-11.55,.35,
		"Chest locker on the left has the good bearings.","parts","case")
	site.dust.park(site,24.74,-9.81,1.34,1.03,.44,17.64)
	site.dust.park(site,40.68,-11.86,-1.12,1.293,.631,22.284)
	for n in 6:
		site.rubble(44.49+n*2.3,-2.44-1.04*sin(n),1.673,7)


func recon() -> void:
	var top: Vector3 = site.shade(27.41,18.42,8.11,6.093,3.43,"4d5d5a")
	site.plank_sign(top+Vector3(.0,-.51,3.166),"RECON    /    03",5.676,SLATE,0.,.89)
	site.desk(26.46,20.73,.0,"DISPATCH",61,true)
	site.hire("tex_bos-1","Scribe Hill",26.19,19.55,.15,
		"Reports from the bridge go straight up the ramp. Dispatch is keeping a copy.","rounds","case")
	site.hire("t51","Knight Foreman",30.256,23.443,.289,
		"You want the plans, see the Paladin. He's by the dish.")
	site.stack(29.06,20.53,-.19,3)
	site.piece("pallets",at(24.54,21.11),1.69,-.384)
	site.lamp(top+Vector3(-.777,-.718,2.11))
	site.piece("barrels",at(41.88,17.627),1.732,.18,true)
	site.piece("barrels",at(57.55,14.75),1.42,-.49)
	site.piece("cistern",at(94.27,9.135),5.41,1.422,true)
	site.stack(86.51,20.11,.071,4)
	site.dust.gather(site,25.41,26.02,2.74,61)
	site.dust.gather(site,43.52,22.02,2.63,48)
	site.dust.gather(site,58.56,22.644,2.96,62)


func recovery() -> void:
	Recovery.new().fill(site)
	site.dust.park(site,90.46,-6.719,.82,1.08,.718,13.28)
	site.dust.park(site,69.41,-15.4,.362,1.03,.48,12.11)
	site.piece("pallets",at(63.12,-10.81),2.218,.29)
	site.piece("barrels",at(65.11,-8.314),1.663,-.16,true)
	site.stack(66.08,-15.113,.13,3)
	site.stack(68.18,-15.376,.21,4)
	site.desk(82.16,-5.293,-.61,"FLIGHT",71,true)
	site.hire("recon","Pilot Ash",83.01,-6.178,-1.04,
		"Airframe’s sound. One good transmission and a second pilot, we could lift her.","parts","case")
	site.hire("porter-ironmongers-1","Mechanic Park",68.35,-6.156,-.788,
		"The blades are fine. It's the bearings we keep taking off the trucks.","","parts")
	site.truck("water",95.138,-4.623,-.194,.862)
	site.piece("oil_drums",at(92.764,-10.162),2.678,.042,true)
	site.vehicle(46,83.76,-13.48,1.82)
	site.rubble(97.536,-15.437,3.818,17)
	site.rubble(99.642,2.17,3.252,17)
