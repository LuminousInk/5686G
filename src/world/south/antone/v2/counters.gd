extends RefCounted

# Additional, already imported owner kit pieces. Use the native submeshes
# and materials, including the individual fittings on the cooler and radio.
const ReviewGate = preload("res://world/south/antone/v2/review_gate.gd")
# Original kit key, x, z, longest dimension, yaw, support offset, optional note.
const FIXTURES := {
	"LastFare":[
		["terminal",-806.3399,7692.2095,0.57,82.56,0.856,"coach14"],
		["case",-808.6782,7692.3449,0.872,13.56,-0.02],
		["case",-808.2745,7692.9522,0.817,-1.44,-0.02],
		["case",-804.677,7692.0029,0.722,-14.44,-0.019]
	],
	"BellDesk":[
		["radio",-893.0094,7707.2871,0.518,357.16,0.881,"bell"],
		["tyre",-896.9877,7704.5312,0.772,44.16,0.028],
		["tyre",-897.0765,7707.4504,0.731,-13.84,0.035],
		["case",-891.046,7704.4026,0.857,-2.84,-0.018]
	],
	"Deliveries":[
		["terminal",-982.8409,7598.7501,0.529,91.56,0.835,"handover"],
		["cell",-982.7143,7598.4036,0.143,-77.44,0.835],
		["bike",-985.6538,7600.4591,2.206,-36.44,-0.05],
		["case",-986.1511,7598.4339,0.744,32.56,-0.024],
		["case",-986.7931,7598.0363,0.696,-6.44,-0.023]
	],
	"DayWard":[
		["radio",-907.1891,7635.3446,0.425,361.56,0.993,"sats"],
		["stim",-913.6597,7631.9528,0.31,225.56,0.838],
		["case",-915.8659,7639.1548,0.61,358.56,1.081]
	],
	"Vela":[
		["radio",-1136.887,7603.4969,0.462,-62.928,1.023,"ringside"],
		["soda",-1136.4905,7604.2088,0.29,-36.928,1.032],
		["cup",-1136.8119,7604.0005,0.158,-73.928,1.03]
	],
	"LunchWindow":[
		["radio",-1204.513,7636.507,.42,-62.928,.826,"orders"],
		["cup",-1204.768,7635.986,.162,48.072,.826],
		["soda",-1204.079,7637.004,.289,76.072,.826],
		["soda",-1203.93,7644.612,.268,62.072,.733],
		["cup",-1204.9,7645.218,.16,15.072,.705],
		["case",-1205.063,7634.924,.713,48.072,-.024],
		["red",-1205.161,7633.919,1.074,-29.928,-.043],
		["blue",-1205.166,7632.922,1.018,41.072,-.023],
		["bike",-1208.203,7647.793,2.2,95.072,-.038]
	],
	"Warranty":[
		["terminal",-1038.026,7596.419,.642,53.37,.809,"invoice"],
		["cell",-1038.259,7596.975,.178,-25.63,.809],
		["cup",-1037.636,7595.923,.151,58.37,.809],
		["tyre",-1035.864,7596.188,.853,58.37,-.02],
		["case",-1035.062,7596.867,.74,113.37,-.012],
		["blue",-1037.565,7598.029,1,39.37,-.02],
		["service",-1036.065,7604.591,2.2,72.37,-.046],
		["tyre",-1036.194,7605.563,.935,12.37,-.04],
		["red",-1047.967,7604.59,1.04,87.37,-.04]
	],
	"NightClass":[
		["radio",-717.46,7095.92,.454,4,.93,"school"],
		["cup",-718.19,7095.79,.16,53,.93],["cell",-716.88,7096.08,.162,-28,.93],
		["case",-715.88,7095.68,.672,79,.044],["soda",-711.89,7095.92,.273,11,.055]
	],
	"PorchWatch":[
		["radio",-805.39,7073.64,.48,181,.857,"missing"],["cell",-804.67,7073.59,.181,-7,.856],
		["case",-806.87,7073.79,.75,71],["blue",-808.83,7076.34,1.01,-6],
		["blue",-808.08,7076.58,1.04,24],["cup",-805.99,7073.63,.151,166,.858],
		["bike",-822.37,7074.46,2.18,-64,-.063]
	],
	"BayDoor":[
		["tyre",-1078.62,7031.65,.98,67],["red",-1078.83,7032.64,1.093,-44],
		["blue",-1078.48,7051.32,.989,35],["case",-1078.52,7052.27,.786,-23]
	],
	"BoxOffice":[
		["radio",-772.04,7286.06,.43,5,.857,"names"],["cell",-771.64,7285.95,.166,24,.86],
		["case",-773.16,7285.94,.71,-7],["red",-761.72,7287,1.07,50],
		["blue",-760.79,7287.26,1.04,5],["chair",-763.7,7287.68,1.18,114],
		["sign",-780.9,7289.1,2.71,-12,-.17]
	],
	"Baggage":[
		["terminal",-971.61,7441.05,.62,-179,.855,"fares"],
		["cell",-971,7441.28,.23,-11,.855],["cell",-970.99,7440.97,.18,32,.855],
		["red",-965.3,7437.6,1.02,8],["red",-966.26,7437.55,1.03,-47],
		["panel",-977.12,7440.18,2.86,87],["tyre",-955,7439.83,.87,46],
		["blue",-966.98,7452.49,1.04,11],["blue",-965.94,7452.48,1.13,65],
		["stand",-962.4,7449.5,1.19,-12],["cup",-962.1,7449.72,.14,0,.866],
		["cup",-962.58,7449.73,.134,170,.866],["soda",-962.73,7449.24,.28,-33,.866],
		["chair",-963.85,7449.64,1.17,90],["chair",-961.06,7449.44,1.29,-90],
		["case",-952.65,7465.89,.83,-29],["case",-953.66,7465.78,.74,8],
		["bike",-971.33,7462.5,2.15,88,-.04]
	],
	"FirstResponse":[
		["radio",-683.2,7289.26,.493,169,.856,"stretcher"],
		["case",-684.42,7290.02,.69,34],["stim",-684.43,7290.09,.27,-29,.484],
		["blue",-686,7290,1.11,1],["blue",-686.66,7290.64,1.08,35],
		["corvega",-672.4,7300.3,4.94,-17,-.13],["wire",-694.2,7271.8,4.13,54,-.32]
	],
	"GasBay":[
		["bench",-712.17,7520.14,2.06,91],["rig",-709.68,7516.59,2.64,-35],
		["tyre",-708.21,7516.1,.79,76],["red",-712.7,7517.5,1.18,-8],
		["service",-709.02,7521.98,2.46,62],["tyre",-708,7522.3,.81,4]
	],
	"Tamales":[
		["cup",-1003.69,7371.12,.118,12,.858],["soda",-1003.75,7370.5,.298,-21,.858],
		["case",-1003.67,7371.83,.49,-89,.858],["blue",-1005.45,7368.7,1.13,72],
		["stand",-1000.96,7374.28,1.12,3],["chair",-1002.19,7374.4,1.26,16],
		["chair",-999.66,7374.63,1.2,188],["cup",-1000.8,7374.56,.138,-74,.813],
		["soda",-1001.27,7374.09,.294,11,.813],["tyre",-1008.56,7364.28,.76,17],
		["bike",-998.78,7380.88,2.16,93,-.066]
	],
	"RepairShop":[
		["bench",-1008.4,7360.5,2.07,90],["panel",-1010.05,7362.8,3.06,4],
		["red",-1009.82,7359.2,1.08,6],["tyre",-1007.2,7359.8,.81,14],
		["coupe",-1023.6,7359.4,5.89,135,-.14],["service",-1023.7,7365.2,2.61,107],
		["corvega",-1009.05,7339.3,4.83,-23]
	],
	"Receiver":[
		["terminal",-1111.18,7271.56,.63,-177,.853,"incoming"],
		["cell",-1112.21,7271.64,.216,77,.853],["cell",-1111.91,7271.67,.181,44,.853],
		["red",-1108.8,7270.3,1.1,-2],["blue",-1107.85,7270.3,1.,16],
		["panel",-1117.3,7270.5,2.74,148],["rig",-1095.6,7277.6,2.8,38],
		["coupe",-1095.55,7284.8,5.56,12,-.19]
	],
	"Clinic":[
		["radio",-767.37,7564.2,.48,-16,.857,"roll"],
		["case",-765.32,7564.76,.76,81],["stim",-765.29,7564.84,.31,12,.526],
		["blue",-757.91,7565.6,1.14,0],["blue",-756.96,7565.7,1.13,45],
		["red",-795.25,7552,1.04,60],["sign",-787.7,7579.91,3.82,14,-.14],
		["panel",-797.66,7568.85,3.09,39],["wire",-798.57,7565.68,3.08,3],
		["highwayman",-806.93,7545.6,5.02,27],["bike",-750.86,7561.25,2.27,-3,-.066]
	],
	"RailOffice":[
		["stand",-1040.72,7247.65,1.16,31],["radio",-1040.59,7247.61,.412,6,.843,"dispatch"],
		["chair",-1041.2,7246.36,1.17,24],["panel",-1042.1,7247.65,3.18,171],
		["case",-1034.17,7243.1,.596,28],["blue",-1034.98,7243.2,1.13,17],
		["red",-1035.84,7243.1,1.04,64],["tyre",-1036.83,7243.53,.74,38],
		["shed",-1055.91,7244.9,9.54,179,-.21]
	],
	"Backlot":[
		["rig",-1158.6,7429.7,2.97,96,-.1],["tyre",-1160.28,7428.63,.83,14],
		["soda",-1159.4,7424.3,.31,0],["bike",-1140,7420.56,2.2,160,-.07],
		["service",-1193.5,7370,2.73,104],["bus",-1198,7288.7,9.,32,-.16]
	]
}
const NOTES := {
	"coach14":["Read the hotel register","DEVINE   /   LEFT LUGGAGE\n\nGarza, F.   One blue day bag. Driver has both claim checks.\n\nA second hand, in block letters.\n\nDad, I got your message. Sol at the picture house says I can read the names on the radio tomorrow. Listen at six.\n\nJune"],
	"bell":["Play the shop recording","RED ROCKET   /   ANSWERING SERVICE\n\nThose three rings on the air line? That's my little brother coming in with the water cart. Open the side doors. He still likes to ride clean through the shop.\n\nOne ring means a paying customer. I've forgotten what that sounds like."],
	"handover":["Read the return list","LOCAL DISPATCH   /   LAST RUN\n\nOUT     Water to the blue house past the cleaners. Drop the case at the desk.\nBACK    One red toy truck from the ward. Wrap it up so the wheels don't rattle.\n\nThe girl at San José thinks her daddy drove it there."],
	"sats":["Play the ward message","LAVACA   /   NIGHT RELIEF\n\nPilar, it's Mina. They brought your driver in through the south arch. He keeps asking who took the little red truck.\n\nWill you bring it when you come up? His daughter won't sleep without it."],
	"ringside":["Tune in to fight night","FLORES TV & RADIO   /   FRIDAY NIGHTS\n\nLeave the front door open. Mr. Vela calls the fights off that little radio and the whole block turns up.\n\nHe paid for the chair by the window. Quit trying to sell it."],
	"orders":["Listen to the lunch order","BUCK'S   /   LATE DELIVERY\n\nTwo plates, no salt. Turn at the bank. Last garage on the uphill road.\n\nChayo, if he tries to pay you again, tell him to look up our account."],
	"invoice":["Read the till","SAM'S AUTO PARTS   /   TREVIÑO, E.\n\nFour tires. One pump. Labor. Paid in full, 486 suppers.\n\nMrs. Treviño, your truck was ready last May. I keep the keys here in case you're ever ready to leave."],
	"school":["Check the school receiver","TRAVIS   /   NIGHT REGISTER\n\nMarta, they all came in. You can take down the sheet now.\n\nTell the man from the bus his boy kept count the whole way here. Even knew to count himself.\n\nJunior"],
	"missing":["Check the porch receiver","TRAVIS   /   PORCH NET\n\nJunior, quit giving out the street numbers. Nobody can read them now.\n\nTell them the blue house across from the swings. Tell them we'll be on the porch till the last kid gets home."],
	"names":["Check the theater broadcast","TRAVIS   /   REUNIONS AT SIX\n\nGarza, June. Blue coat. Baggage office under Commerce.\n\nCorrection in pencil. She made me cross out 'missing' after her father's name. She says he's working."],
	"fares":["Read the last waybill","COACH 14   /   WESTBOUND\n\nThirty seats. Thirty-one passengers.\n\nHalf a ticket for the girl in the blue coat. Half a ticket for the stuffed dog. Balance to driver, F. Garza."],
	"stretcher":["Check the emergency channel","ENGINE TWO   /   HANDOVER\n\nF. Garza, conscious. Would not leave until we checked the bus twice.\n\nWalked south with Paloma. Tell the kid her dad kept the other half of the ticket."],
	"incoming":["Read the receiving log","PRODUCE EXCHANGE   /   RECEIVING\n\nCanned peaches, two jars. Leave them for the children.\n\nCopper relays, none. Lucio has the old compressor apart by the blue locomotive. Send both relays to Paz."],
	"roll":["Listen to the clinic radio","SAN JOSÉ   /   AFTERNOON ROLL\n\nMina, the last family from the coach made it in. Keep the west cot free. Paloma's bringing the driver up on foot.\n\nSave a bottle for him."],
	"dispatch":["Listen to the dispatch radio","WEST SIDING   /   FINAL MOVE\n\nHold that switch. The tank's still shedding sparks.\n\nCut the reefer loose, get everybody off the belt and send them south by the river. The lower road still holds."]
}
const Surfaces = preload("res://world/south/antone/surfaces.gd")


func schedule(city,steps: Array) -> void:
	var kit = ReviewGate.kit()
	if not kit.mount():
		return
	# Group by kit first. All workstations in town share the very same
	# strips of collision, even when they have different interaction text.
	var by_model := {}
	for block: String in FIXTURES:
		var district := Marker3D.new()
		district.name = block
		city.area.add_child(district)
		for row: Array in FIXTURES[block]:
			var key: String = row[0]
			if not by_model.has(key):
				by_model[key] = {}
			if not by_model[key].has(district):
				by_model[key][district] = []
			by_model[key][district].append(row)
	for key: String in by_model:
		steps.append(publish.bind(city,key,by_model[key]))


func publish(city,key: String,by_block: Dictionary) -> void:
	var kit = ReviewGate.kit()
	var data: Dictionary = kit.read(key)
	if data.is_empty():
		city.failed = true
		push_error("Missing counter source "+key)
		return
	var strips := Surfaces.new()
	for piece: Array in data.parts:
		strips.triangles.append_array(piece[1]*piece[0].get_faces())
	var first := strips.take()
	for district: Marker3D in by_block:
		var block: String = district.name
		var stock = kit.new()
		var body := StaticBody3D.new()
		body.name = block+"_"+key
		body.set_meta("module",key)
		for r: Array in by_block[district]:
			var ground: float = city.grade(r[1],r[2])
			var p := Vector3(r[1],ground+(r[5] if r.size()>5 else -.016),r[2])
			var distance := clampf(54.+r[3]*17.,57.,243.)
			stock.place(key,block,p,r[3],r[4],distance)
			if r.size()>6:
				body.set_meta("san_antonio_note",NOTES[r[6]])
				if DisplayServer.get_name()!="headless":
					work_light(district,r,ground)
		for pose: Transform3D in stock.batches[key].poses:
			var hit := CollisionShape3D.new()
			hit.shape = first
			hit.transform = pose
			body.add_child(hit)
		strips.attach(body,district)
		stock.publish(district)
		var source: Node3D = district.get_node("Source_"+key)
		source.visible = false
		strips.sources.append(source)
		for part: GeometryInstance3D in source.get_children():
			part.lod_bias = .48
			if part.visibility_range_end<64.:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	city.strips = strips
	if strips.cursor==strips.triangles.size():
		city.finish_page()


# A small pool of light local to each live radio or recorder. Keep the
# original shaders. Fade local shadows first, then the light itself.
func work_light(district: Marker3D, fixture: Array, ground: float) -> void:
	var screen: bool = fixture[0]=="terminal"
	var light := OmniLight3D.new()
	light.name = "ConsoleLight"
	light.position = Vector3(fixture[1],ground+1.63,fixture[2])
	light.light_color = Color("93edcb") if screen else Color("ffbf74")
	light.light_energy = 3.2 if screen else 5.4
	light.omni_range = 4.6
	light.omni_attenuation = 1.36
	light.shadow_enabled = true
	light.distance_fade_shadow = 16.
	light.distance_fade_enabled = true
	light.distance_fade_begin = 34.
	light.distance_fade_length = 17.
	district.add_child(light)
