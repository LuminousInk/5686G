extends RefCounted

# A shortcut from the main street behind the old bank. The outside stairs
# stop at a shut upper door. The lane continues past the woodshed to the
# emergency water queue on the service road.
const ROWS := {
	"BoardingLane":[
		["outside_stairs",-781.703,7030.65,1,1.36,-.236,0,2.5],
		["lean_to",-796.91,7034.37,178,1.,-.058],
		["chain_end",-797.04,7030.74,-2],["sag",-800.43,7030.62,-4],
		["junk",-796.63,7027.75,41,.493,-.144],
		["bough",-795.93,7024.38,51,.77,-.33],
		["panel_van",-805.47,7019.77,89,.86,-.075],
		["detritus",-783.21,7020,35,.82,-.006],
		["spall",-784.65,7022.05,-7,.84,-.06],
		["charred",-771.4,7020.37,39,.95,-.23],
		["drift",-769.78,7021.97,58,.566,-.113],
		["sag",-787.43,7017.6,4],["chain_end",-784,7017.45,-2],
		["open_link",-780.52,7017.44,-7,.95,-.172],
		["stump",-812.79,7030.63,28,.651,-.42],
		["streetlight",-803.46,7021.68,72,.89,-.109],
		["sweepings",-805.68,7023.43,44,.81,.05]
	],
	"SettlingTanks":[
		# The fenced service lane predates the impact. A hauler left
		# the water tank in place after losing a wheel on the turn.
		["guard_annex",-820.68,7114.68,0,.974,-.207],
		["tank",-804.31,7124.06,-2,1.013,-.315],
		["flatbed",-812.71,7127.42,-15,.901,-.064,-1.4,5.74],
		["tyres",-807.78,7127.71,17,.631,-.132],
		["sandbags",-804.27,7129.27,6,.934,-.095],["sandbags",-806.27,7129.8,14,.94,-.114],
		["chain",-831.9,7120.46,90],["chain",-831.9,7117,90],["chain_end",-831.9,7113.54,90],
		["sag",-831.95,7123.92,88],["short_link",-831.94,7126.56,89],
		["gate",-821.81,7129.94,-13,1.,-.16],["open_link",-825.94,7129.02,-9,.981,-.32],
		["short_link",-829.12,7128.04,12],["post",-830.06,7127.98,-1],
		["warning",-818.95,7130.04,222,1.04,-.16],["detritus_b",-817.46,7128.32,33,.81,-.057],
		["maple",-801.05,7118.37,16,.914,-.24],["taper",-795.7,7111.57,72,.951,-.083],
		["drift",-800.98,7113.21,-98,1.,-.106],
		["pallet",-829.34,7122.14,1,.65,-.126]
	],
	"SchoolRelay":[
		# The entry room floor is 6.554 m. Keep the radio away from the
		# window, an aisle to the west room and a bed by the outer door.
		["desk",-717.52,7095.88,179,1.,.05],
		["yard_chair",-718.97,7095.74,-163,.87,.05],
		["bedroll",-711.58,7097.23,1,.79,.056],
		["bowl",-712.43,7098.13,19,.71,.09]
	],
	"SchoolShelter":[
		# The last house to go down took out its own wire fence, exposing
		# a concrete shelter at the back of the schoolyard.
		["school_bunker",-716.14,7099.03,179,1.12,-.104],
		["skein",-710.06,7091.83,57,.91,-.214],["spall",-717.83,7091.42,116,1.09,-.054],
		["chain_end",-725.9,7095.16,90],["sag",-725.91,7098.63,90],
		["lean",-725.72,7102.02,83,.968,-.117],
		["broken_rail",-721.62,7090.03,4,.968,-.076],
		["stripped",-733.27,7094.72,39,.88,-.086],
		["detritus",-730.26,7097.36,127,.82,-.011],
		["dispenser",-728.17,7088.45,82,.85,-.033],
		["stump",-725.2,7110.81,-27,1.32,-.56],["scree_01",-715.33,7108.79,6,.997,-.39],
		["broken_rail",-722.15,7106.33,16],["yard_chair",-724.94,7092.31,-9,.94],
		["planter",-740.76,7095.92,17,1.,-.15],
		["bough",-747.86,7088.72,-2,1.06,-.25],["snag",-745.71,7068.17,-83,.63,-.24],
		["short_link",-740.86,7076,93],["open_link",-742.56,7074.77,-22,.94,-.15],
		["sag",-741.16,7086.36,31,.84,-.186],
		["bowl",-742.47,7083.49,-7,.954,-.031],
		["siding_heap",-707,7073.53,15,1.1,-.182],
		["detritus_b",-717.7,7070.25,7,.918,.041]
	]
}
