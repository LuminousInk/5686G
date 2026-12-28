extends RefCounted

# Offsets are measured from the named sector marker. The yards occupy surveyed
# gaps between the travel arrival pads, existing colliders and the through roads.
const Cast = preload("res://world/population/cast.gd")
const Plant = preload("res://world/population/plant.gd")
const SITES := {
	"belton":[37,64,-2.53],"waco_bridge":[23,70,-2.72],"fort_hood":[8,-58,-.16],
	"capitol":[-38,-60,0.],"wattz":[102,73,-2.24],"mart":[71,1,-1.44],
	"cavern":[19,64,-2.73],"cota":[10,97,-2.96],"poseidon":[98,3,-1.42],
	"eden":[-2,-16,.28],"gruene":[19,15,-2.11],"mission":[54,5,-1.69],
	"river_walk":[-28,37,2.48],"nukees":[-63,51,2.26],"stockyards":[53,53,-2.46],
	"comanche_peak":[56,-1,-1.42],"paluxy":[-41,86,.54],"carswell":[-5,-71,.11],
	"robco":[42,48,-2.36],"dealey":[37,-65,-.58]}


static func register(catalog) -> void:
	for site: Dictionary in catalog.world.plan.sectors:
		if site.id=="stockyards":
			const Exchange = preload("res://world/population/exchange.gd")
			var at := Vector2(site.xz[0]-5.,site.xz[1])
			catalog.register("exchange",at,0.,Exchange.staff,384.)
		if not SITES.has(site.id):
			continue
		var row: Array = SITES[site.id]
		var p := Vector2(site.xz[0]+row[0],site.xz[1]+row[1])
		catalog.register("post_"+site.id,p,row[2],staff,312.)


static func staff(s,key: String) -> void:
	match key.trim_prefix("post_"):
		"belton": pump(s)
		"waco_bridge": toll(s)
		"fort_hood": armor(s)
		"capitol": issue(s)
		"wattz": substation(s)
		"mart": returns(s)
		"cavern": assay(s)
		"cota": race(s)
		"poseidon": turbine(s)
		"eden": nursery(s)
		"gruene": grist(s)
		"mission": aid(s)
		"river_walk": landing(s)
		"nukees": pit(s)
		"stockyards": auction(s)
		"comanche_peak": test_well(s)
		"paluxy": fossil(s)
		"carswell": airfield(s)
		"robco": repair(s)
		"dealey": forge(s)


static func yard(s,key: String,z: float,scale_by: float,depth: float,base: Vector3) -> void:
	var p: Vector3 = s.at(0.,z)-Vector3.UP*depth
	if Cast.place(s.body,key,p,0.,scale_by,349.):
		s.shape(p+Vector3.UP*base.y*.5,base)
	elif not s.piece("shelter",p,base.x,0.,true):
		s.shade(0.,z,base.x,base.z,3.92,"81563b")


static func pump(s) -> void:
	Plant.pump(s)
	s.truck("water",3.48,-.63,.168)
	s.piece("cistern",s.at(-3.7,-3.01),5.85,-.13,true)
	s.piece("barrels",s.at(-4.81,1.69),1.89,-.45)
	s.rail(Vector2(-6.31,3.67),Vector2(-1.72,3.67),true,.88)
	s.plank_sign(s.at(-4.,3.71)+Vector3.UP*.84,"LAKE   INTAKE",3.42,"285158")
	s.hire("porter-carbon-2","Alma Reed",-2.4,1.8,.22,
		"The waterline used to reach that rail. Now the lift takes two engines.","canteen","power")
	s.walk("porter-pecos-1","Owen Kit",[Vector2(.28,-4.3),Vector2(.13,1.5),Vector2(2.16,3.8)],
		"If the pump stutters, put a rock on the pedal. The spring's gone.","parts")
	s.walk("dog","Rope",[Vector2(-6.23,5.68),Vector2(-1.68,4.53),Vector2(3.1,5.9)],
		"Rope noses a damp print in the dirt.")


static func toll(s) -> void:
	s.vehicle(44,-3.62,-1.73,-.295)
	s.shade(2.38,-1.13,4.92,3.74,2.79,"6d503d")
	s.desk(2.52,.02,0.,"AXLE   WEIGHTS",71,true)
	s.hire("tex_bos-1","Scribe Dove",2.42,-1.13,0.,
		"One truck at a time. The middle span sings when you load it.")
	s.stack(5.7,.32,-.11,4)
	s.walk("porter-lon_star-2","Finn Call",[Vector2(-3.92,2.06),Vector2(-.38,2.62),Vector2(5.59,2.13)],
		"They weigh the driver too. I leave my lunch here on the way out.","case")
	s.rail(Vector2(-6.43,2.23),Vector2(-6.16,-5.91),true)


static func armor(s) -> void:
	yard(s,"hood",-2.41,.864,.22,Vector3(13.89,3.67,11.55))
	s.stack(-6.7,6.17,.05,3)
	s.stack(-5.07,6.23,-.084,2)
	s.piece("oil_drums",s.at(6.8,5.84),2.21,.24)
	s.hire("tex_bos-1","Knight Vela",4.53,6.86,-.54,
		"The last crew got her running for eleven minutes. Today we're aiming for twelve.")
	s.walk("porter-ironmongers-1","Squire Hays",[Vector2(-7.32,8.47),Vector2(.52,7.55),Vector2(3.44,6.11)],
		"Count the links twice. Lose a pin out there and you're walking back.","parts")
	s.rail(Vector2(8.97,4.59),Vector2(8.97,-6.51),true)
	s.rubble(-9.31,1.22,2.62,8)


static func issue(s) -> void:
	s.truck("ammo",-4.85,-.64,-.019)
	s.desk(2.44,1.01,.03,"RANGER   ISSUE",71,true)
	s.hire("patrolmen-2","Ranger Ochoa",2.38,-.11,0.,
		"Pike signed for three crates. Two came back empty.","rounds")
	s.stack(2.64,-2.36,-.39,4)
	s.stack(4.36,-1.64,.01,2)
	s.walk("porter-lon_star-2","Wes Fuller",[Vector2(1.12,-2.87),Vector2(-.93,-1.43),Vector2(-1.99,2.85)],
		"UT gets the next load. Then the radio tower if the hill's still open.","case")
	s.vehicle(45,5.16,2.46,.76)


static func substation(s) -> void:
	s.piece("transformer",s.at(-6.,-7.44),8.16,.11,true,true)
	Plant.regulator(s,-4.51,-2.18,.18)
	s.piece("transformer",s.at(4.48,-8.42),9.71,-.24,true,true)
	Plant.regulator(s,4.48,-3.18,-.23)
	s.rail(Vector2(-7.59,.51),Vector2(-2.,.88),true,.93)
	s.stack(6.68,-.85,.14,2)
	var a: Vector3 = s.at(-8.19,3.74)
	var b: Vector3 = s.at(7.04,.86)
	for p: Vector3 in [a,b]:
		s.beam(p-Vector3.UP*.42,p+Vector3.UP*6.92,.16,s.IRON)
		s.lamp(p+Vector3.UP*5.63)
		Cast.place(s.body,"coil",p+Vector3.UP*6.78,0.,1.66)
	s.wire(a+Vector3.UP*6.77,b+Vector3.UP*6.77,2.14)
	s.desk(.88,2.6,-.13,"LINE   PARTS",63,true)
	s.hire("porter-houston-1","Jackie Sparks",1.,1.51,-.13,
		"That eye reports faults before they happen. I don't ask how.","wire","power")
	s.walk("eye","Inspection 16",[Vector2(-7.1,1.96),Vector2(-1.7,2.),Vector2(.11,6.33),Vector2(6.11,3.)],
		"Voltage drop on feeder nine. Keep clear of the fence.")
	s.walk("courier","Wattz Dispatch",[Vector2(3.82,2.51),Vector2(8.32,4.91),Vector2(10.42,-4.37)],
		"Delivery to D.A.V.E. Signature pending.")


static func returns(s) -> void:
	s.piece("skip",s.at(-3.22,-3.32),4.87,.18,true)
	s.piece("shelter",s.at(2.74,-2.7),5.89,-.07,true)
	s.stack(.41,2.27,-.67,4)
	s.stack(1.93,2.41,.075,1)
	s.hire("porter-baggers-1","Vic Boone",4.1,1.34,-.6,
		"Bring me two working boards. You can keep the housings.","parts","case")
	s.walk("porter-pecos-2","Mira Booth",[Vector2(-5.74,.05),Vector2(-2.14,2.09),Vector2(.84,4.07)],
		"Everything on the left still has a price tag. That's how you tell it hasn't been sold twice.","food")
	s.rubble(-5.96,3.51,2.,8)


static func assay(s) -> void:
	s.rubble(-3.42,-1.18,2.39,13,true)
	s.rubble(-4.,2.22,1.43,5)
	s.desk(2.31,.35,-.27,"CORE   SAMPLES",61)
	s.hire("porter-carthage-1","Ida Rusk",2.59,-.78,-.27,
		"See the salt on that seam? There's a river down there somewhere.","","parts")
	s.walk("eye","Cave Survey",[Vector2(-1.72,-4.23),Vector2(.2,-1.31),Vector2(-.34,2.77),Vector2(3.21,3.74)],
		"Echo return in three seconds. Mind the drop.")
	s.piece("cans",s.at(4.82,-1.46),1.53,.62)
	s.dust.gather(s,3.24,-.28,2.48,46)
	s.vehicle(45,-.74,-4.77,.943)


static func race(s) -> void:
	s.vehicle(44,-4.74,1.5,-.264)
	s.vehicle(46,4.59,.44,.29)
	s.piece("canopy",s.at(.64,-4.91),7.42,1.51,true)
	s.stack(3.44,-2.6,-.22,2)
	s.dust.gather(s,-6.87,-1.82,3.57,69)
	s.piece("oil_drums",s.at(-7.74,-1.51),2.36,.49)
	s.desk(.47,.12,0.,"LAP   TIMES",65,true)
	s.hire("flint","Checkers Lane",.41,-1.08,0.,
		"Best time today was on three good tires. The fourth came off under the tower.","tire")
	s.walk("porter-ironmongers-1","Sol Medina",[Vector2(-2.4,-2.29),Vector2(-2.5,3.62),Vector2(1.58,3.95),Vector2(2.05,1.36)],
		"Steel rim for the outside wheel. Trust me.","parts")
	s.hire("bayou-1","Pace Car June",7.11,2.3,-.82,"If the flag drops, stay off that straight.")
	s.rail(Vector2(8.42,5.03),Vector2(8.42,-5.73),true,.92)


static func turbine(s) -> void:
	s.truck("cargo",-6.48,1.23,-.08)
	Plant.winding(s)
	s.piece("barrels",s.at(6.23,1.61),2.34,.11)
	s.piece("wire",s.at(8.16,-4.31),3.01,.78)
	s.desk(.52,2.87,.17,"WINDINGS",63,true)
	s.hire("tubeheads-2","Winder Lux",.29,1.8,.17,
		"Odessa wants the coils wound by hand. A machine can't feel the break under the cloth.","wire")
	s.walk("porter-choctaw-2","Emil Zane",[Vector2(-3.91,-4.18),Vector2(-2.09,.47),Vector2(-2.14,5.05),Vector2(-5.21,5.62)],
		"Don't follow the hum. It leads to the hot end.","power")
	s.walk("courier","Machina Tender",[Vector2(4.33,5.28),Vector2(3.56,2.37),Vector2(3.97,.29)],
		"Field stable. Rotor clear. Awaiting restart.")


static func nursery(s) -> void:
	s.shade(-.44,-2.35,5.71,3.6,2.88,"525b38")
	for x: float in [-2.56,-.84,1.1]:
		var g: Vector3 = s.at(x,-2.25)
		s.part("board",g+Vector3.UP*.281,Vector3(1.21,.558,2.64),"794632",Basis.IDENTITY,true)
		for j in 5:
			var sprout := g+Vector3(.17*pow(-1.,j),.535,.486*(j-2))
			s.beam(sprout,sprout+Vector3(.08,.44,.03),.042,"73632d","board")
			for side: float in [-1.,1.]:
				s.part("round",sprout+Vector3(.114*side,.304,0.),Vector3(.32,.108,.18),"7d813e",
					Basis(Vector3.BACK,.48*side))
	s.rail(Vector2(-4.11,.18),Vector2(-4.14,-4.46),false,.74)
	s.dust.gather(s,-2.18,-2.63,3.2,86)
	s.hire("porter-eden-2","Nell Finch",.42,.4,-.8,
		"Scarlet saved these seeds in the lining of her coat. We're on the third crop.","lunch","food")
	s.walk("eden-1","Hollis Gray",[Vector2(3.81,-4.11),Vector2(3.5,1.8),Vector2(-3.87,2.64)],
		"If you hear a bell, cover the beds. Salt blows in from the flats.")


static func grist(s) -> void:
	yard(s,"abilene",-2.64,.692,.34,Vector3(11.21,4.91,8.38))
	s.dust.gather(s,-3.62,5.12,3.51,84)
	s.dust.gather(s,6.31,3.15,3.48,65)
	s.stack(-3.71,4.89,.027,2)
	s.piece("barrels",s.at(-6.36,3.82),1.89,.32)
	s.hire("porter-bayou-1","Lou Garza",-1.92,4.2,.49,
		"Wind's good. By noon that hopper will be nothing but flour.","lunch","food")
	s.walk("porter-pecos-2","Taylor Doss",[Vector2(-6.34,7.28),Vector2(-1.12,6.83),Vector2(5.71,4.51)],
		"We cut the corn with mesquite. Makes it last.","case")
	s.walk("dog","Biscuit",[Vector2(8.47,-1.92),Vector2(7.32,4.97),Vector2(4.51,7.24)],
		"Biscuit has flour in both ears.")


static func aid(s) -> void:
	s.shade(1.27,-2.31,7.91,5.55,3.08,"874338")
	s.desk(1.6,-.34,0.,"FIRST   AID",76)
	s.hire("porter-los-1","Sister Mina",1.55,-1.43,0.,
		"Fill a cup before you stand. The heat catches you on the steps.","canteen","aid")
	s.hire("medic","Mercy Unit",-1.21,-2.2,.16,
		"Hold still for the scanner. The needle hasn't worked in years.")
	s.walk("rose-1","Sister Paloma",[Vector2(6.35,-3.26),Vector2(6.06,2.99),Vector2(.08,3.66),Vector2(-3.96,1.76)],
		"Mother Superia keeps one bed open. Even during a siege.")
	s.vehicle(41,-6.48,-.5,-.16)
	s.stack(3.92,-3.57,.026,3)


static func landing(s) -> void:
	s.shade(-4.77,.23,5.38,4.28,2.78,"3f6462")
	s.desk(-4.62,1.59,-.13,"TAMALES",68)
	s.hire("porter-pecos-2","Ceci Rios",-4.44,.38,-.13,
		"Save the husk. Ramón wraps his hooks in them.","lunch","food")
	s.rail(Vector2(6.29,-4.82),Vector2(-6.5,-4.8),false,.98)
	s.stack(.14,-2.82,-.13,1)
	s.piece("cans",s.at(1.66,-2.41),1.6,.35)
	s.piece("barrels",s.at(6.38,.08),2.44,-.22)
	s.hire("porter-houston-1","Ramón Sosa",5.28,-2.36,-.72,
		"You want the east bank, walk up to the bend. There's still a dry crossing.","planks","case")
	s.walk("porter-baggers-1","Paz Doyle",[Vector2(-6.73,3.82),Vector2(-1.31,3.54),Vector2(3.89,.34)],
		"I'm counting cans, not fish. The cans are worth more.","parts")


static func pit(s) -> void:
	for i in 3:
		s.vehicle(45,-4.83+2.07*i,2.42-.37*i,-.6+.17*i)
	s.piece("dispenser",s.at(3.18,-1.12),2.31,0.,true,true)
	s.piece("stockade",s.at(-3.61,-3.67),5.14,.071,true)
	s.dust.gather(s,-3.83,1.74,3.17,91)
	s.piece("oil_drums",s.at(4.92,-3.53),2.42,.49)
	s.hire("los-2","Fender Day",2.11,.64,-.45,
		"Rawls wants every wheel turning before the shadows hit that sign.","tire")
	s.walk("porter-los-1","May Flores",[Vector2(-5.88,-2.71),Vector2(-1.48,-1.67),Vector2(.29,.73),Vector2(.8,4.74)],
		"It's half fuel, half what you can talk the pump into giving you.","power")
	s.hire("mohawk","Scout Jett",-3.59,4.57,.78,"South lane's for the pack. Take the north lane.")
	s.rubble(5.36,2.93,2.3)


static func auction(s) -> void:
	for i in 3:
		var x := -6.+5.*i
		s.rail(Vector2(x,-5.51),Vector2(x,1.3))
		if i==2:break
		s.rail(Vector2(x,-5.51),Vector2(x+5.,-5.51))
		s.stack(x+1.84,-3.49,.083,4-i)
		s.piece("barrels",s.at(x+3.4,-1.37),1.72,.75)
	s.desk(-2.53,2.9,-.05,"LOT   36",71)
	s.hire("porter-baggers-1","Tess Hardy",-2.49,1.9,-.05,
		"Mireles has a bid in. Harkins is waiting to see what Navarro does.","planks","case")
	s.walk("porter-carbon-2","Victor Conley",[Vector2(6.52,-5.13),Vector2(6.67,2.02),Vector2(-.48,4.88)],
		"Sold lots get a red mark. Don't carry off the wrong crate.","food")
	s.vehicle(44,-8.37,.49,-.08)


static func test_well(s) -> void:
	Plant.test_well(s)
	s.rail(Vector2(-5.57,2.61),Vector2(.88,2.76),true)
	s.plank_sign(s.at(-2.66,2.78)+Vector3.UP*1.233,"HOT   WELL",3.66,"80391c")
	s.hire("shale-1","Kit Grimes",2.45,2.14,-.171,
		"Stay on this side of the rail. We've lost two meters in there already.")
	s.walk("eye","Dosimeter 4",[Vector2(-6.32,4.37),Vector2(.4,4.51),Vector2(5.58,.71),Vector2(4.4,-4.72)],
		"Sample rejected. Radiation exceeds calibration.")
	s.rubble(4.1,-2.42,1.73,8)


static func fossil(s) -> void:
	s.rubble(-3.8,-2.7,3.28,14,true)
	s.rubble(2.4,-4.28,2.38,10)
	s.piece("shelter",s.at(4.36,.91),4.32,-.22,true)
	s.stack(-4.17,3.56,-.28,2)
	s.hire("porter-carthage-1","June Shell",-2.49,2.92,.41,
		"Claw marks in the limestone. Old ones. I checked.","","case")
	s.walk("porter-choctaw-2","Clay Decker",[Vector2(.8,-1.5),Vector2(.53,2.51),Vector2(3.72,4.52)],
		"The dark pieces go in the crate. Keep the rest for the roadbed.","parts")
	s.walk("dog","Track",[Vector2(-6.56,.38),Vector2(-6.45,4.11),Vector2(-2.12,6.03)],
		"Track paws at a three-toed print.")


static func airfield(s) -> void:
	yard(s,"dyess",-2.5,.87,.35,Vector3(13.14,3.1,12.05))
	s.piece("oil_drums",s.at(-6.31,6.35),1.83,.22)
	s.vehicle(45,5.54,7.19,.788)
	s.stack(-8.94,1.92,.19,2)
	s.hire("recon","Spotter Ray",3.47,6.61,-.31,"The beacon still turns. I haven't heard a plane in years.")
	s.walk("porter-ironmongers-1","Rita Lock",[Vector2(-9.58,3.61),Vector2(-8.74,7.86),Vector2(-2.53,8.1),Vector2(1.67,6.39)],
		"Got the last fan blade out. Now to find someone with a turbine.","parts")
	s.rubble(9.65,1.04,2.5,8)


static func repair(s) -> void:
	yard(s,"fort-worth",-3.72,.986,.18,Vector3(11.83,9.34,7.71))
	s.desk(-3.5,3.24,0.,"REBUILDS",63,true)
	s.hire("porter-houston-1","Liz Gomes",-3.52,2.15,0.,"Some days the old boards remember their names.","parts","power")
	s.hire("medic","Parts Donor",4.82,2.8,-.47,"Please return my left manipulator.")
	s.walk("courier","Errand 8",[Vector2(6.23,4.92),Vector2(.39,4.29),Vector2(-.56,1.56)],
		"Warranty ticket issued. Estimated wait exceeds battery life.")
	s.walk("eye","Sorting Eye",[Vector2(-6.08,3.54),Vector2(-4.19,5.61),Vector2(2.05,6.28)],
		"Your number has not been called.")
	s.stack(-7.68,-1.87,.44,4)


static func forge(s) -> void:
	s.truck("ammo",6.82,1.78,.08)
	s.piece("crawler",s.at(-4.51,-3.46),7.75,.201,true)
	s.piece("skip",s.at(2.16,-4.87),4.88,1.62,true)
	s.rubble(-7.12,4.46,3.4,16)
	s.stack(2.02,2.77,.14,4)
	s.hire("ironmongers-1","Breaker Moss",-3.93,2.12,.52,
		"The Crucible takes the steel. We get what's left in the seats.","rounds")
	s.walk("porter-ironmongers-1","Sam Bolt",[Vector2(-1.23,1.76),Vector2(-.28,4.93),Vector2(4.2,5.67),Vector2(4.01,-1.73)],
		"The hopper's jammed again. Tell them to quit throwing chains in it.","parts")
	s.walk("dog","Ox",[Vector2(-5.04,7.38),Vector2(.73,6.91),Vector2(7.59,6.83)],
		"Ox watches your hands.")
