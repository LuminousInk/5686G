extends RefCounted

# Each plaza is aligned with its existing shop sign. Leave the landing,
# stairs and both handrails open, including the long descent at Dry Goods.
const SHOPS := {
	"goods":[-117,3298,-1.8675],"grain":[-7,-2060,4.7298],
	"freight":[-362,-2010,.7679],"seed":[79,-2104,.7854],
	"hotel":[-1423,-6213,-1.2566],"packing":[-2606,-5799,2.6529],
	"posada":[-925,7215,-4.6775],"mercado":[-958,7241,3.1765],"botica":[-911,7181,-4.6775],
	"sunset":[-299,1598,0],"quarry":[-2992,-3629,2.3562]}
const AVENUES := {
	"laredo":[-440.025,6749.587,2.2395],"freight_row":[-593.678,-1435.987,-1.6253],
	"indigo":[334.918,3607.139,2.1708],"scrap_row":[-217.64,-6527.23,-1.6099]}


static func register(catalog) -> void:
	for key: String in SHOPS:
		var row: Array = SHOPS[key]
		catalog.register(key,Vector2(row[0],row[1]),row[2],outfit)
	for key: String in AVENUES:
		var row: Array = AVENUES[key]
		catalog.register(key,Vector2(row[0],row[1]),row[2],avenue)


static func outfit(s,key: String) -> void:
	match key:
		"goods": goods(s)
		"sunset": service(s)
		"packing","hotel": metro(s,key)
		"grain","freight","seed": waco(s,key)
		"quarry": quarry(s)
		_: mission(s,key)


static func goods(s) -> void:
	s.desk(-6.477,10.476,.406,"MENDING",65)
	s.hire("porter-carthage-1","Nell Flores",-6.92,9.44,.398,
		"I mend harness and patch tires. Same needles, mostly.","tire","parts")
	s.stack(-9.283,11.347,.208,4)
	s.vehicle(47,5.727,11.762,.05)
	s.hire("flint","Lena Vale",3.687,10.724,-.708,
		"See that mast? Ada’s on the other end. Take the road south.|Every dress in that window was once a parachute.")
	s.walk("porter-pecos-2","Marin Bell",[Vector2(-6.144,14.343),Vector2(.64,14.011),Vector2(4.503,13.856)],
		"Nell wants the saddlebags by sundown.","case")
	s.walk("dog","Biscuit",[Vector2(-3.021,12.247),Vector2(-8.563,12.625)],
		"Biscuit knows exactly which pocket you keep food in.")
	s.rubble(8.613,10.1,1.974,7)
	s.piece("pallets",s.at(7.837,12.562),1.415,.49)


static func service(s) -> void:
	s.truck("water",-8.11,4.827,-1.351)
	s.hire("porter-ironmongers-1","Jax Holloway",-5.879,2.174,-2.349,
		"The pump takes a minute. Have any wire?","wire","power")
	s.hire("porter-baggers-1","Dee Parsons",-11.137,2.005,2.351,
		"The hoses went brittle last winter. I can fill a canteen for you.","canteen","parts")
	s.walk("porter-pecos-1","Tex Hays",[Vector2(-1.71,-12.48),Vector2(-2.185,-8.797),
		Vector2(-1.887,.833),Vector2(-4.112,6.481)],"Hauling dry cells down to the river. You headed that way?","power")
	s.walk("dog","Wrench",[Vector2(-10.461,-2.087),Vector2(-2.051,-2.368)],
		"Wrench noses a rag underneath the pump.")
	s.vehicle(45,4.118,6.239,-.411)
	s.stack(6.541,5.9,.161,2)
	s.hire("bayou-1","Chuy Barrera",2.683,5.583,-1.695,
		"A man left that bike here three days ago. He took off on foot toward Wattz.")
	s.piece("barrels",s.at(5.611,2.651),1.97,-.293)
	s.rubble(5.467,12.557,3.114,8)
	s.rubble(-16.91,10.704,2.347,7)


static func waco(s,key: String) -> void:
	match key:
		"grain":
			s.truck("cargo",-5.82,14.351,.959,.711)
			s.stack(-2.711,12.19,-.216,4)
			s.hire("porter-pecos-1","Red Chandler",3.716,10.113,.896,
				"Fort Hood takes the first load. I can let you have two tins.","lunch","food")
			s.walk("porter-choctaw-2","Lorna Cruz",[Vector2(-4.293,17.077),Vector2(1.119,15.491),Vector2(5.316,12.687)],
				"They put me on the scales last week. First time I ever had a key to anything.","case")
			s.hire("tex_bos-1","Sergeant Bell",6.045,9.096,-.812,
				"See those silos on the horizon? We had to build the stairs twice.")
			s.piece("oil_drums",s.at(7.729,9.424),1.758,.136)
			s.rubble(8.731,14.388,2.31,9)
		"seed":
			s.shade(-5.112,10.41,5.11,3.442,2.92,"9c7439")
			s.desk(-5.21,10.789,.116,"SEED  CORN",68)
			s.hire("porter-houston-1","Rita Banks",-5.348,9.584,.262,
				"One ear in ten goes in the seed bin. That's how you make next year happen.","","food")
			s.walk("porter-bayou-1","Lewis Taft",[Vector2(-1.203,12.881),Vector2(7.121,13.117)],
				"Water comes up the hill in the blue tank.","parts")
			s.vehicle(41,4.628,10.179,.895)
			s.stack(-8.548,11.066,.49)
		"freight":
			s.truck("ammo",6.818,13.474,.273)
			s.stack(3.786,12.347,-.32,4)
			s.hire("recon","Sentry Boone",2.587,11.277,-.582,"Keep clear of the loading bay.")
			s.walk("porter-carbon-2","Paz Ryan",[Vector2(2.744,14.298),Vector2(-6.729,14.773)],
				"These go in the safe. The loose rounds are for sale.","parts",0.,"rounds")
			s.piece("pallets",s.at(-4.72,10.655),2.521,.146)


static func metro(s,key: String) -> void:
	if key=="packing":
		s.desk(3.895,10.052,-.609,"HIDE  BUYER",71,true)
		s.hire("porter-carbon-2","Len Navarro",4.862,9.215,-.485,
			"I sell hides by the yard and rubber by the pound.","tire","case")
		s.hire("duelist","Vega",1.702,10.636,-.302,
			"Quiet place when the cutters are off. You can hear the wind in the hooks.")
		s.walk("porter-ironmongers-1","Otis Sharp",[Vector2(-8.936,14.159),Vector2(-3.674,14.211),Vector2(2.52,13.663)],
			"The Mireles boys get the blue crates. Nobody opens the red ones.","parts")
		s.truck("cargo",-6.898,9.965,-.97,.701)
		s.stack(-3.516,11.69,.378,3)
		s.stack(-5.722,12.329,-.153,4)
		s.piece("scrap_tiles",s.at(6.942,13.997),3.745,-.202)
	else:
		s.vehicle(44,5.736,12.728,.171)
		s.walk("porter-lon_star-2","Jules Kay",[Vector2(-6.124,14.48),Vector2(-2.,14.648),Vector2(2.996,12.966)],
			"Don't take the lift. It still runs, but it never stops at the lobby.","case")
		s.hire("warden","Mara Locke",-1.36,10.337,-.187,
			"Rooms on the first three floors only. Stairs are gone above that.|If you see green sparks, leave the key and run.")
		s.hire("guardbot","Bellhop 4",1.729,9.759,-.403,
			"Your bags are safe with us. Your bags are exceptionally safe with us.")
		s.rubble(-6.33,11.845,2.065,7)
		s.stack(3.084,11.114,.698,1)
		s.piece("lamp_7",s.at(7.579,9.882),5.26,.46,false,true)


static func mission(s,key: String) -> void:
	match key:
		"posada":
			s.hire("los-2","Elena Reyes",-3.859,10.573,-.385,
				"The room facing east gets sun through the whole wall. I charge extra.")
			s.walk("porter-bayou-1","Pio Montes",[Vector2(-7.568,13.205),Vector2(1.233,14.179),Vector2(6.142,13.344)],
				"These sheets dry in twenty minutes on the roof.","case")
			s.hire("porter-pecos-2","Juanita Crow",3.068,10.832,-.77,"There's enough for seconds.","lunch","food")
			s.vehicle(47,6.778,11.231,-.538)
			s.stack(-5.816,10.622,.174,2)
		"mercado":
			s.shade(-4.884,11.492,5.147,3.474,2.846,"884437")
			s.desk(-4.996,12.333,.043,"COCINA",68)
			s.hire("porter-carthage-1","Lupe Vega",-5.02,11.174,.128,"Pot's still on.","lunch","food")
			s.walk("porter-houston-1","Ramón Méndez",[Vector2(-7.716,15.288),Vector2(4.943,14.061)],
				"Two trips a day for clean water. More if the wind gets up.","parts")
			s.walk("dog","Chile",[Vector2(2.474,10.985),Vector2(8.261,12.)],"Chile smells your boots, then sneezes.")
			s.stack(5.017,10.639,-.61,4)
			s.piece("pallets",s.at(4.669,12.348),1.963,.62)
		"botica":
			s.hire("porter-los-1","Inés King",4.933,10.227,-.223,
				"Everyone here owes someone else a bandage.","","aid")
			s.hire("medic","Nurse 10",-2.659,11.515,.707,"Please leave any empty vials with the pharmacist.")
			s.desk(4.319,11.443,-.359,"FARMACIA",76)
			s.walk("rose-1","Sister Vera",[Vector2(-6.459,14.054),Vector2(6.228,14.327)],
				"Stay with the lamps and you'll find your way back to the Mission.")
			s.piece("cycle",s.at(-5.941,9.378),2.122,1.473)


static func quarry(s) -> void:
	s.truck("cargo",7.653,22.063,.777,.747)
	s.hire("porter-ironmongers-1","Pablo Winn",3.569,23.17,-1.084,
		"Big plates of limestone split clean here. Good for walls.","planks","parts")
	s.walk("porter-baggers-1","Dotty Flynn",[Vector2(4.629,25.236),Vector2(-3.541,27.671)],
		"The drill hit a pocket of air at dawn. We heard the echo all morning.","power")
	s.stack(2.167,21.681,.47,4)
	s.piece("barrels",s.at(-6.54,23.59),2.037,-.32)
	s.rubble(-9.521,28.561,4.277,13,true)
	s.rubble(9.43,31.517,3.249,11)


static func avenue(s,key: String) -> void:
	match key:
		"indigo":
			s.vehicle(39,6.924,6.011,-.246)
			s.hire("patrolmen-2","Ranger Jones",5.271,4.038,-.797,
				"Speedway's east. Watch for wrecks on the approach.")
			s.walk("porter-baggers-1","Ira Hill",[Vector2(-5.941,-11.),Vector2(-6.366,3.),Vector2(-5.926,18.)],
				"On my way to Congress with a spare coil.","power")
		"laredo":
			s.truck("water",-6.987,-4.208,.146)
			s.walk("porter-choctaw-2","Nora Castor",[Vector2(5.725,-15.),Vector2(5.711,6.),Vector2(6.073,21.)],
				"They used to drag the floats down this street for the parade.","case")
			s.hire("alamo-1","Guard Ramos",-5.021,-.94,.553,"Half the pavement's gone just past the tanks.")
		"freight_row":
			s.vehicle(46,-6.72,3.204,.213)
			s.walk("tex_bos-1","Sergeant Ellis",[Vector2(5.791,13.2),Vector2(5.535,-8.139)],
				"Your boots will last longer if you stay off the hot pitch.")
			s.stack(7.51,-1.694,-.164,4)
		"scrap_row":
			s.vehicle(41,6.559,2.704,-.558)
			s.walk("courier","Parcel 17",[Vector2(-5.576,-14.522),Vector2(-5.95,11.878)],
				"No parcels for this address. No address at this address.")
			s.hire("tubeheads-2","Antenna Jack",4.726,3.44,-.702,"I need clean boards.","parts")
			s.rubble(7.993,-6.58,3.11,12)
