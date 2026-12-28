extends RefCounted

# Keep the middle of each gate drive clear for the player's vehicle. Local
# coordinates and positive Z follow the existing Ranger land survey.
static func staff(s,id: String) -> void:
	match id:
		"elgin_switch": exchange(s)
		"buda_crossing": clinic(s)
		"ut","radio","east": duty(s,id)
		_: fields(s,id)


static func exchange(s) -> void:
	s.truck("cargo",8.47,18.39,-.195)
	s.stack(6.63,13.57,.078)
	s.stack(8.71,13.11,.08,4)
	s.piece("barrels",s.at(11.57,12.12),1.675,.649)
	s.hire("porter-pecos-1","Roy Herrera",5.24,15.13,-1.91,
		"Grain goes south. Empty tins come back for seed.|Last time the axles sank, even the Marshal had to push.","","case")
	s.walk("porter-choctaw-2","Bess Vega",[Vector2(5.12,10.82),Vector2(-4.,5.),Vector2(-5.21,1.32)],
		"The next load goes to Brushy. Their corn's late.","food")
	s.walk("dog","Pepper",[Vector2(-3.54,25.),Vector2(-4.5,14.),Vector2(-9.,8.)],
		"Pepper sniffs your boots and goes back to watching the sacks.")
	s.desk(-10.74,13.495,.22,"CANTEENS",73)
	s.hire("porter-carbon-2","Silas Poe",-10.963,12.38,.22,"Two full canteens.","canteen","power")
	s.vehicle(45,-7.51,15.39,-.58)
	s.walk("patrolmen-2","Ranger West",[Vector2(2.292,-12.24),Vector2(3.,-5.),Vector2(3.51,5.32)],
		"The wind can take a whole roof off here. We tie down everything.")
	s.hire("porter-lon_star-2","Rufus Wall",-6.77,1.448,2.93,"Alma keeps a true scale. I check it myself.","","food")
	s.stack(-9.53,1.63,-.43,2)
	s.rubble(-14.32,35.8,4.5)
	s.vehicle(44,-9.12,37.3,2.44)


static func clinic(s) -> void:
	s.truck("water",-8.49,22.17,-.148)
	s.stack(-6.51,17.91,.26,2)
	s.hire("porter-ironmongers-1","Don Finley",-5.283,20.4,.984,
		"We boil the well water before we fill the truck. Costs us a lot of wood.","planks","parts")
	s.walk("porter-los-1","Molly Ford",[Vector2(-6.19,15.74),Vector2(-4.11,10.),Vector2(-4.61,2.51)],
		"Clean bandages for Doc Moss. Watch the red dust.","aid")
	s.hire("medic","Orderly Six",-4.74,-3.92,.516,
		"Clinic open. Surgical blades accounted for. Please return the basin.")
	s.hire("porter-houston-1","Tomás Bell",-6.45,1.437,3.033,
		"I walked down here with a busted wrist. Going home with a job.","","case")
	s.shade(10.255,5.72,5.1,3.64,2.793,"5a655b")
	s.desk(10.255,6.35,-.14,"HOT  MEALS",68)
	s.hire("porter-pecos-2","Elsie King",10.42,5.21,-.14,"Fresh cakes.","lunch","food")
	s.walk("dog","Beans",[Vector2(6.38,5.05),Vector2(6.46,10.32),Vector2(14.31,11.324)],
		"Beans looks between you and the food counter.")
	s.walk("lon_star-1","Deputy Long",[Vector2(2.72,20.953),Vector2(3.01,8.),Vector2(2.686,-7.59)],
		"Keep the lane open for the clinic truck. Good folks ride in the back.")
	s.piece("oil_drums",s.at(13.7,7.36),1.456,.42)
	s.vehicle(47,9.21,11.28,.849)
	s.stack(14.21,5.47,.086,4)
	s.rubble(13.72,37.08,5.5,12)
	s.vehicle(41,8.715,36.474,2.734)


static func fields(s,id: String) -> void:
	match id:
		"brushy_wells":
			s.walk("porter-baggers-1","Val Cruz",[Vector2(-4.42,-6.955),Vector2(-2.337,1.744),Vector2(-2.12,7.68)],
				"One pump for us, one for the road. We've got spare cells again.","power")
			s.hire("porter-carbon-2","Perry Wynn",3.859,6.297,-1.407,
				"Wind out of the west. We'll fill the tank before supper.","","parts")
			s.truck("water",-8.779,26.247,.245,.733)
			s.stack(-4.99,23.029,.127,3)
			s.walk("dog","Moss",[Vector2(1.03,5.114),Vector2(1.58,19.84),Vector2(6.632,23.124)],
				"Moss tries to shake water off one muddy paw.")
		"bee_cave":
			s.walk("porter-bayou-1","Patsy Lake",[Vector2(-8.44,3.425),Vector2(-2.724,4.138),Vector2(2.04,-2.92)],
				"Leave the red ones for Nico. He's taking them to market.","food")
			s.hire("porter-pecos-2","Aaron Gil",3.62,-10.52,-.81,"We carried every stone on that wall up here.","","case")
			s.vehicle(47,-10.619,2.439,-1.2)
			s.piece("cycle",s.at(-12.17,2.865),2.221,2.28)
			s.stack(2.99,9.835,-.363,2)
			s.piece("pallets",s.at(-7.966,6.058),2.066,-.392)
		"creedmoor":
			s.walk("porter-carthage-1","Willa Day",[Vector2(3.187,-8.894),Vector2(3.031,4.832),Vector2(.901,10.263)],
				"Watch the ends of the rows. We laid the new pipe yesterday.","food")
			s.walk("porter-pecos-1","Eddie Wes",[Vector2(-9.384,2.218),Vector2(-3.208,-.598),Vector2(-1.44,-8.72)],
				"First cut's already gone to Buda. Second cut pays for powder.","case")
			s.hire("porter-ironmongers-1","Wade Kane",3.932,-3.21,-1.508,"Wire work keeps the pump running.","wire","parts")
			s.vehicle(46,9.837,24.116,-.489)
			s.stack(6.03,23.856,-.11)
	s.piece("barrels",s.at(-10.548,5.318),1.667,-.637)
	s.stack(-2.559,-4.622,.278,2)
	s.rubble(21.78,24.01,3.478)
	s.rubble(-18.96,-26.92,6.798,13,true)


static func duty(s,id: String) -> void:
	match id:
		"ut":
			s.truck("ammo",8.036,15.342,1.312,.735)
			s.hire("recon","Sergeant Pratt",4.291,13.446,-.737,
				"Count the tins twice. Pike wants the returns signed before dusk.")
			s.walk("porter-baggers-1","Jo Field",[Vector2(3.385,16.264),Vector2(-2.737,14.682),Vector2(-2.915,8.527)],
				"The cartridges with blue paint are for training.","parts")
			s.stack(-2.337,10.155,.146,4)
		"radio":
			s.hire("porter-carbon-2","Tess Grant",2.021,12.452,2.436,
				"The east antenna came down last week. We can still reach the farms.","","power")
			s.walk("lon_star-1","Corporal Ward",[Vector2(-4.711,10.73),Vector2(-3.761,15.402),Vector2(1.24,16.104)],
				"Turn that dial slow and you'll catch the noon reports.")
			s.stack(5.322,11.861,.117,2)
		"east":
			s.walk("patrolmen-1","Deputy Cole",[Vector2(-8.76,13.826),Vector2(-2.85,14.072),Vector2(4.546,14.156)],
				"We follow the water trucks as far as the speedway.")
			s.hire("porter-houston-1","Anita Crow",1.086,10.954,.613,
				"Clean relays for Cal. You hear the whole valley from here.","","power")
			s.vehicle(45,7.724,13.427,-.748)
			s.piece("barrels",s.at(-2.11,11.42),1.32,.277)
