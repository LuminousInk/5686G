extends RefCounted

# Houston Street has a public face and a service side. These addresses
# abut the OUTSIDE of the existing terraces. Neither arches, sluices,
# mail route nor the six footbridges are part of this assembly.
const ROWS := {
	"BakeryPassage":[
		# Narrow rear wings face the wagon entrance. Keep a pedestrian
		# cut back to Commerce on the south side of the bakery.
		["store",-957.66,7408.06,180,1.,-.038],
		["burned_end",-986.43,7408.23,180,1.,-.074],
		["skein",-982.9,7413.1,54,1.02,-.21],
		["bough",-964.24,7408.71,33,1.14,-.14],
		["rail",-980.74,7409.52,-6],["broken_rail",-977.8,7409.14,13],
		["work_sign",-977.8,7410.41,41,.84],["rut",-978.11,7413.7,-32,.94,-.072],
		["papers",-961.19,7411.34,-3,.8,.02],
		["sliver",-951.64,7398.1,0,1.,-.075],["alley_shop",-950.39,7371.63,0,.94,-.015],
		["bakery_sign",-953.42,7384,90,.88,5.65],
		["printshop",-950.71,7359.76,0,.91,-.09],
		["sliver",-951.71,7349.21,0,.99,-.05],
		["lean_tree",-951.67,7365.4,-34,.87,-.22],
		["charred",-952.21,7389.1,-8,.83,-.095],
		["pallet",-951.66,7386.4,7,.95],["boxes",-951.84,7386.43,21,.72,.566],
		["cans",-952.72,7383.2,-19,.185],["coffee",-952.11,7385.02,-79,1.,.002],
		["skip",-950.85,7377.21,17,.026],["scab",-949.41,7391.38,-12,1.,-.044],
		["lamp_6",-950.03,7410.47,90,.81],["no_entry",-946.18,7411.2,166]
	],
	"WashHouse":[
		# The cleaners' yard fell back into use after the landing was
		# evacuated. The old sign is above a dry tap and the queue.
		["scorched",-993.64,7326.68,90,.94,-.11],
		["dry_store",-993.84,7337.17,90,.83,-.046],
		["sliver",-992.32,7349.18,180,1.08,-.045],
		["cleaners_sign",-990.64,7363,-90,.94,4.44],
		["forked",-992.45,7358.46,65,1.,-.18],
		["cistern",-992.3,7366.06,193,.93],
		["chain",-992.7,7355.96,-13],["chain_end",-995.88,7355.32,-9],
		["sliver",-992.36,7373,180,.98,-.056],
		["sunshade",-995.99,7375.88,13,.97],["cafe_chair",-997.34,7375.7,94,.93],
		["yard_chair",-995.88,7377.32,166,.89],["gouge",-995.21,7369.4,27,1.,-.052],
		["collapsed",-993.9,7400.65,90,.88,-.15],
		["sapling",-991.48,7384.15,-32,.96,-.135],
		["trash",-992.43,7386.51,4,.53],["chain",-992.18,7380.55,6],
		["travel_sign",-990.58,7388.4,-90,.78,3.25]
	],
	"RiverHotel":[
		# The evacuees had a short walk from the landing to the hotel.
		# The service door opens onto the cut left by the power line.
		["court_wing",-933.5,7318.62,0,.925,-.077],
		["lodging",-1005.95,7305.18,-90,.86,-.082],
		["hotel_sign",-953.41,7339.29,90,.81,6.18],
		["charred",-944.4,7351.83,148,.99,-.16],
		["snag",-943.84,7322.1,45,.93,-.18],
		["dumpster",-931.42,7330.21,165,.82],["tyres",-933.86,7330.5,26,.43],
		["shambles",-983.21,7313.83,-90,.91,-.21],
		["wall",-993.48,7314,7,.408,-.32],
		["forked",-993.8,7309.88,45,1.19,-.3],["boxes",-991.13,7316.58,4,.82]
	]
}
