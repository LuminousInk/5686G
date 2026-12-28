extends "res://world/population/road_hardware.gd"

# The Thunderdome occupies the two rows of surviving grandstands at
# Hillsboro. Customs, the rig pit and wagering face the access ramp.
const TRACK := "78553e"
const CENTER := 150.5


func fill(site) -> void:
	yard = site
	start(site.art,Vector3.ONE)
	rng.seed = 22611
	tower(125.16,39.64,7.92,.24,"Petra Tate",4)
	tower(176.84,32.42,6.39,-.58,"Lupe Flores",5)
	upper_gate()
	pit()
	crowd()
	slope()
	back_lot()
	yard = null
	k = null


func upper_gate() -> void:
	var origin: Vector3 = yard.at(CENTER,42.71)
	var head := origin+Vector3.UP*8.23
	for side: int in [-1,1]:
		var toe := origin+Vector3(17.51*side,0.,0.)
		var p := toe+Vector3.UP*5.78
		for level in 4:
			var mark := Vector3(0,1.831*level,0)
			k.place("steel",toe+Vector3(0,1.13,.673)+mark,Vector3(4.21,.091,1.067),IRON)
			for j in 7:
				var a := toe+Vector3((j-3)*.56,1.97,.58)+mark
				k.place("flaking",a,Vector3(.61,1.756,.132),
					SCRAP[(level+j)%6],Basis(Vector3.BACK,sin(j*4.89)*.071))
		var arm := p+Vector3(-3.36*side,7.81,1.38)
		beam(p,arm+Vector3.UP*.74,.218,IRON)
		beam(arm-Vector3.UP*2.49,arm+Vector3(1.54*side,0,0),.166,COPPER)
		pennant(arm,side*.19,4.06,9.52,side+2)
		yard.plank_sign(p+Vector3(0,1.05,1.18),"IN" if side<0 else "OUT",3.21,TAR,0.,1.67)
		yard.plank_sign(p+Vector3(0,-1.22,1.18),"03" if side<0 else "04",2.83,ROUGE,0.,1.25)
		for j in 4:
			var x := CENTER+side*(12.21+j*1.29)
			stack(x,44.163+.49*cos(j),3+j%3)
		var c := Vector3(CENTER+side*12.41,head.y+.04,42.81)
		for j in 5:
			var a := c+Vector3(-j*1.239*side,0.,.0)
			var b := a+Vector3(.33,-rng.randf_range(.73,2.821),-.16)
			beam(a,b,.051,IRON)
			k.place("steel",b+Vector3.DOWN*.14,Vector3(.831,.49,.077),
				SCRAP[j%6],Basis(Vector3.BACK,rng.randf_range(-.62,.49)))
		for j in 5:
			var q := Vector3(CENTER+side*(6.9+j*.886),head.y+4.3,42.89)
			k.place("steel",q,Vector3(.846,.756,.47),IRON)
			k.place("beacon" if j>1 else "round",q+Vector3.BACK*.25,Vector3(.561,.561,.215),LAMP)
		var upright := Vector3(CENTER+side*6.61,head.y+4.32,42.46)
		beam(upright-Vector3.UP*.7,upright,.172,IRON)
		beam(upright-Vector3.UP*.39,upright+Vector3(4.34*side,-.39,0),.13,IRON)
	var crossbar := head+Vector3(0,5.2,.12)
	for x in [-5.8,5.8]:
		beam(crossbar+Vector3(x,-2.89,0),crossbar+Vector3(x,1.36,0),.159,IRON)
	yard.plank_sign(crossbar,"ASPHALT   COMANCHES",13.72,ROUGE,0.,1.901)
	wire(crossbar+Vector3(-6.24,.93,0),crossbar+Vector3(6.24,.93,0),.77,.039)
	yard.plank_sign(head+Vector3(0,-.91,.61),"HEAT   3      /      OPEN   CLASS",11.1,TAR,0.,1.25)
	for x in [-5.17,5.17]:
		beam(head+Vector3(x,-.36,.61),head+Vector3(x,.77,.13),.088,IRON)
	yard.dust.park(yard,147.81,41.41,.107,.941,.47,19.11)
	yard.dust.park(yard,153.61,40.94,-.13,.942,.51,29.56)


func pit() -> void:
	# Keep the centre open for cars to line up. Bikes and the crew stand
	# outside the tyre wall near the damaged left-hand bleachers.
	for side: int in [-1,1]:
		for j in 6:
			var z := 11.16+j*5.53
			var x := CENTER+side*9.34
			var p: Vector3 = yard.at(x,z)
			var q := Vector2(x,z+4.31)
			if j not in [2,4]:
				yard.rail(Vector2(x,z),q,true,1.24)
				k.place("steel",p+Vector3(0,.77,2.135),Vector3(.11,.721,4.311),ROUGE if j%2 else CREAM)
			if j in [1,3,5]:
				stack(x-side*.41,z+.759,3 if side>0 else 2)
			yard.dust.gather(yard,x,z+1.47,2.11,39)
		for j in 6:
			var p: Vector3 = yard.at(CENTER+side*(7.98+sin(j*.43)),12.4+j*5.14)
			k.place("flaking",p+Vector3.UP*.016,Vector3(.164,.052,3.98),CREAM,
				Basis(Vector3.UP,side*.041*sin(j)))
		var beam_top: Vector3 = yard.at(CENTER+side*13.463,15.61)+Vector3.UP*9.04
		pennant(beam_top,-side*1.49,3.21,5.821,side+3)
		beam(beam_top+Vector3.UP*.21,beam_top+Vector3(side*1.94,1.73,0),.17,IRON)
		wire(beam_top,beam_top+Vector3(.0,-.16,19.11),2.1,.073,true)
	yard.vehicle(45,144.68,31.47,.267)
	yard.vehicle(45,143.04,29.31,.003)
	yard.vehicle(46,143.7,19.47,-.295)
	yard.vehicle(44,157.07,27.41,-.151)
	yard.dust.park(yard,157.07,27.41,-.125,.919,.22,13.51)
	yard.stack(157.51,19.72,-.23,4)
	yard.piece("oil_drums",yard.at(143.31,24.21),1.681,.36,true)
	yard.piece("barrels",yard.at(157.56,35.2),1.434,.86)
	yard.hire("mohawk","Joe Sparks",145.31,26.54,.678,
		"There's no restart. Pick a clean line when the lamps go red.")
	yard.hire("porter-los-1","Dale Park",155.33,20.33,-.63,
		"The clock out front runs slow. Take the time off the inside rail.","tire","parts")
	# Light from gauges on the working side of the ring.
	var score: Vector3 = yard.at(CENTER,11.4)+Vector3.UP*7.63
	gantry(score+Vector3(-10.33,0,0),score+Vector3(10.33,0,0),1.17,15,.16,WELD)
	for side: int in [-1,1]:
		var a := score+Vector3(side*10.338,0.,0.)
		beam(a-Vector3.UP*8.17,a+Vector3.UP*1.264,.26,IRON)
		beam(a+Vector3(2.71*side,2.68,-.43),a+Vector3.UP*.12,.19,WELD)
		var board := score+Vector3(side*3.848,-.16,.38)
		yard.plank_sign(board,"03     /    DIRT" if side<0 else "04     /    STEEL",7.576,TAR,.0,1.841)
		for i in 6:
			var p := score+Vector3(side*(1.12+i*1.42),-1.44,.43)
			k.place("beacon" if (i<4 or side<0) else "round",p,Vector3.ONE*.31,RED if side>0 else LAMP)
	for side: int in [-1,1]:
		light(score+Vector3(side*5.,-2.11,1.61),"ffab60",7.09)
	yard.piece("stockade",yard.at(156.4,8.64),4.9,-.17,true)


func crowd() -> void:
	# Small groups sit at the front of the raked benches. Match each standing
	# height to the corresponding board in travel_plaza.gd.
	var cast := ["porter-los-1","shale-1","porter-ironmongers-1","mohawk","los-2","porter-carbon-2"]
	var people := ["Mara Tol","Cal Mott","Arch Terry","Rosa East","Doc Neal","Leon Vin"]
	var lines := ["Listen. Number three's lost a cylinder.","Mind the hot metal on the rail.",
		"There's work at the welders once they're done.","I sold him those tyres yesterday.",
		"Don't block my view of the lamps.","Steel paid four to one last Sunday."]
	for i in 6:
		var side := -1 if i<3 else 1
		var j := (i*2+1)%6
		var x := CENTER+side*(17.5-2.36-.77*j)
		var z := 17.1+(i%3)*8.42+.967*sin(1.2*i)
		var mid: Vector3 = yard.at(CENTER+17.5*side,25.)
		var p: Vector3 = yard.at(x,z)
		yard.hire(cast[i],people[i],x,z,-side*PI*.5,lines[i],"","",mid.y-p.y+4.185-.48*j)


func slope() -> void:
	var shade: Vector3 = yard.shade(133.21,53.27,8.64,6.119,3.876,"6f4b39")
	yard.plank_sign(shade+Vector3(0,-.74,3.46),"BETS    /    WEIGH   IN",7.489,ROUGE,0.,1.17)
	yard.desk(134.441,54.891,.1,"TICKETS",61,true)
	yard.hire("porter-los-1","Vic Matos",134.44,53.86,.04,
		"The house gets paid first. You get paid if anything's left.","rounds","case")
	yard.lamp(shade+Vector3(1.09,-.69,2.67))
	yard.stack(130.41,55.66,.2,4)
	yard.stack(130.866,51.442,-.062,2)
	yard.piece("barrels",yard.at(129.61,52.98),1.494,-.39)
	yard.rail(Vector2(133.23,56.02),Vector2(132.64,60.22),false)
	yard.rail(Vector2(136.876,56.41),Vector2(136.61,60.64),false)
	yard.truck("ammo",168.54,52.129,-.77,1.04)
	yard.piece("hauler",yard.at(175.41,49.6),6.87,.32,true)
	yard.stack(163.61,49.421,-.45,3)
	yard.vehicle(45,127.41,51.32,-1.1)
	yard.vehicle(46,140.61,64.73,-.61)
	yard.truck("water",112.85,69.94,-1.42,.93)
	yard.vehicle(44,121.89,78.2,-2.69)
	yard.vehicle(45,162.73,61.3,.33)
	yard.dust.park(yard,145.7,52.01,.03,1.03,.441,33.17)
	yard.dust.park(yard,157.32,55.86,.341,1.067,.398,22.48)
	for side: int in [-1,1]:
		for j in 9:
			var x := CENTER+side*(10.92+.7*j)
			var z := 44.419+j*4.34
			if j%3==0:
				stack(x,z,3+j%2)
			if not (side<0 and j in [2,3]):
				yard.rubble(x+1.04*side,z,1.96,9)
			yard.dust.gather(yard,x+1.814*side,z+1.612,3.82,56)
			if j in [4,7]:
				var a: Vector3 = yard.at(x,z)
				var top := a+Vector3.UP*(8.1 if j==4 else 6.92)
				beam(a-Vector3.UP*.488,top,.183,WELD)
				pennant(top,.071,2.038,5.346,j+side)
				beam(top-Vector3.UP*.844,top+Vector3.LEFT*.964,.081,COPPER)
	yard.piece("stockade",yard.at(172.36,66.317),7.83,-.17,true)
	yard.hire("shale-1","Jo Boyer",164.61,55.36,-.868,
		"Don't stand in the middle. They come through here after the final.","rounds","case")


func back_lot() -> void:
	# The finish chute bends east, following the spine of the ridge.
	# A sling hoist recovers the losers. Its load hangs over a scrap crib.
	var top: Vector3 = yard.at(171.13,85.14)+Vector3.UP*8.77
	var b := Basis(Vector3.UP,.32)
	for side: int in [-1,1]:
		var pivot := top+b.x*(4.794*side)
		for end: int in [-1,1]:
			var a := pivot+b.z*(2.373*end)
			var p: Vector3 = yard.at(a.x,a.z)
			beam(p-Vector3.UP*.38,pivot+Vector3.UP*.96,.329,IRON)
			yard.part("stone",p,Vector3(1.16,1.14,1.14),WELD,b,true)
			beam(p+Vector3.UP*1.77,pivot+b.x*(4.79*float(-side)),.102,COPPER)
			if end==1:
				stack(a.x,a.z+1.13,2+(side+1))
		beam(pivot-Vector3.UP*2.52-b.z*.66,pivot-Vector3.UP*2.52+b.z*.66,.163,IRON)
		pennant(pivot+Vector3.UP*.71,.32,2.06,5.681,side+2)
	gantry(top-b.x*5.13,top+b.x*5.13,.838,12,.134,GOLD)
	yard.plank_sign(top+b.z*.537,"DROP   AXLES   HERE",7.706,TAR,.32,1.26)
	k.place("steel",top-Vector3.UP*.47,Vector3(1.42,.71,1.47),GOLD,b)
	var hook := top-Vector3.UP*4.89
	for side in [-1,1]:
		beam(top+b.x*(side*.43),hook,.052,TAR)
		beam(hook,hook+Vector3(0,-1.12,side*.729),.061,IRON)
	engine(hook-Vector3.UP*1.52,b,1.181)
	yard.rubble(171.33,87.41,2.443,13)
	yard.vehicle(46,170.51,91.16,.18)
	yard.vehicle(44,165.45,91.94,.79)
	yard.truck("cargo",179.86,83.387,-.318,.791)
	yard.hire("porter-ironmongers-1","Kira Poe",167.91,88.76,-.51,
		"Race damage out here. Engine work up at the blue doors.","parts","case")
	var last := Vector3.ZERO
	for j in 13:
		var x := 137.663+sin(j*.581)*1.716
		var z := 78.164+j*3.141
		var p: Vector3 = yard.at(x,z)
		var top_post := p+Vector3(.47*sin(1.612*j),4.09+1.74*sin(j*.86),-.35)
		beam(p-Vector3.UP*.449,top_post,.108,COPPER)
		if j>0 and j not in [2,7]:
			wire(last,top_post,.477,.059)
			yard.rail(Vector2(last.x,last.z),Vector2(x,z),true,.94)
		if j in [1,5,8,11]:
			pennant(top_post,-.26,1.436,3.032,j)
			stack(x-.96,z,j%3+2)
		else:
			yard.rubble(x-.382,z,1.79,9)
		last = top_post
	yard.piece("hauler",yard.at(133.7,107.57),6.52,-.77,true)
	yard.piece("barrels",yard.at(144.8,81.09),1.799,.44)
	yard.piece("pallets",yard.at(142.27,83.93),2.476,-.13)
	yard.stack(141.95,82.08,.17,4)
	yard.dust.park(yard,148.98,74.71,.27,1.031,.51,27.64)
