extends RefCounted

# Key, depot-local x/z in metres, yaw degrees and uniform source scale.
# The optional last flag tilts loose salvage to the actual ground normal.
const LOTS := {
	"Courthouse row":[
		["municipal_01",-4,3344,90,1.06],["municipal_06",-17,3345,90,1.02],
		["municipal_04",22,3344,-90,1.19],["municipal_15",32.2,3349,0,.88],
		["scree_03",-9.4,3353,-25,.74,true],["scree_04",17,3353,75,.82,true],
		["junction",13,3338,0,.94],["junction",-12.7,3353,90,.94]
	],
	"Rail hotels":[
		["municipal_07",-35,3344,90,.98],["tower_5",-71,3340,8,1.86],
		["municipal_02",-87,3347,180,1.08],["municipal_12",-70,3317,10,1.19],
		["municipal_06",-50.9,3318,-5,1.48],["municipal_03",-56,3291,180,1.45],
		["tower_1",-84,3289,90,1.9],["scree_02",-36,3354,83,.93,true]
	],
	"Exchange":[
		["municipal_09",-13,3376,90,1.12],["municipal_15",-.8,3378,0,1.13],
		["drygoods",23.3,3376,-90,1.88],["scree_01",15.8,3380.3,0,.81,true],
		["junction",2,3371,3,.94],["scree_05",-2,3384,-7,1.13,true],
		["scree_07",-19,3366.5,115,1.2,true],["junction",14,3386,90,.96]
	],
	"West warehouses":[
		["tower_2",-46,3376,-5,1.98],["municipal_13",-71,3376,-90,1.1],
		["municipal_14",-86,3376,180,1.12],["scree_02",-56.5,3373,-68,.98,true],
		["scree_08",-35,3382.7,16,1.22,true],["junction",-32,3384,2,1.],
		["tower_4",-94,3308,-24,1.4]
	],
	"Switch house":[
		["drygoods",-10.6,3397,0,1.75],["municipal_15",-.65,3399,90,.88],
		["exchange",26.45,3398,-3,.161],["scree_04",22.6,3405.6,5,.62,true],
		["municipal_08",-46,3400,180,1.17],["municipal_05",-69,3404,90,1.06],
		["scree_02",-44,3410,74,1.,true],["junction",-33,3411,90,.9]
	],
	"River picket":[
		["shelter",-13.1,3420.2,90,.84],["scree_06",-21,3421,0,.98,true],
		["stockade",-3.7,3426.4,4,1.15],["palisade",18,3425,-5,1.4],
		["wire",-20,3427.7,2,1.32],["wire",-27,3427,-4,1.26],
		["wire",-34,3426,8,1.34],["hoarding",-.02,3425,1,.79],
		["junction",14,3421,1,.99],["scree_05",24.2,3421.3,84,1.1,true],
		["scree_04",-40.5,3421.7,71,1.6,true],["scree_02",-47.3,3424,92,.84,true]
	],
	"Inspection pullout":[
		["crawler",-.3,3418,-16,.87,true],["scree_05",20,3419,50,.88,true],
		["junction",2,3491,0,1.],["wire",-4,3488,7,1.25],
		["scree_04",-9,3490,0,1.,true]
	],
	"River storefronts":[
		["municipal_10",16.04,3402,-89,.59],["lamp_8",12.33,3396,0,.9],
		["scree_03",29.7,3405.8,-86,.74,true],["skip",30.2,3390.6,5,.031],
		["municipal_07",-33.7,3374,-90,.86],["drygoods",-84,3420,96,1.09],
		["municipal_03",-66,3355,-4,.8],["tower_6",-84,3331,-7,1.17],
		["lookout",-28.5,3422,0,.96],["stockade",-20,3424.6,3,1.21],
		["wire",-67,3427,8,.97],["dispenser",-7,3403,-3,1.14],
		["railing",30,3407.35,0,1.12],["pallets",-12,3423.8,15,.014]
	],
	"West bank hotels":[
		["exchange",-48,3344,88,.194],["municipal_10",-80,3404,90,.82],
		["municipal_04",-94,3407,90,1.02],["tower_3",-73,3420,10,1.39],
		["drygoods",-34,3403,-6,1.21],["skip",-54.5,3398,90,.034],
		["pallets",-54.3,3402,85,.027],["scree_06",-32,3396,114,1.,true],
		["lamp_8",-35.4,3395,90,1.],["lamp_7",-56.4,3382,-90,.96]
	],
	"University ridge":[
		["municipal_02",27,3243,180,1.25],["municipal_13",44,3256,90,1.12],
		["municipal_07",6,3246,180,1.12],["municipal_03",-12,3246,182,1.18],
		["municipal_01",-31,3244,90,.97],["tower_4",-74,3260,-4,1.07],
		["municipal_06",-87,3265,0,1.19],["municipal_10",102,3302,86,1.24]
	],
	"Ranger intake":[
		["lookout",16.2,3422,180,1.05],["canopy",-5.9,3422,90,.78],
		["outfitter",-6.9,3422,-4,.008],["barrels",-4.6,3421.9,6,1.],
		["palisade",-8.5,3426,-1,1.31],["stockade",-14,3426,-3,1.43],
		["hoarding",14,3425,2,.97],["wire",23.6,3425,6,1.18],
		["wire",29.1,3424,6,1.],["sheet",-28.8,3426.4,-3,1.],
		["sheet",-31.3,3426.2,-4,1.],["palisade",-40,3427,-4,1.27],
		["stockade",-53,3424,6,1.26],["palisade",-58,3425,6,1.32],
		["lamp_5",-24.8,3423,0,.92],["lamp_8",12.4,3423,2,1.]
	],
	"Exchange loading lane":[
		["canopy",16.34,3373,0,.99],["pallets",16.23,3371,2,.023],
		["outfitter",16.24,3373.5,5,.007],["dispenser",16.47,3375.4,90,1.1],
		["feeder",-38,3414,0,.99],["lamp_8",2.6,3395,90,.94],
		["lamp_8",13.6,3365,90,1.],["lamp_6",-6,3383.5,0,.89],
		["lookout",26,3330,0,1.08],["palisade",17,3330,2,1.16],
		["palisade",-7,3330,1,1.31],["stockade",-12,3330,2,1.24],
		["hoarding",21.4,3330,0,1.1]
	],
	"I-35 breakdown":[
		["lamp_8",52.5,3373,90,1.03],["lamp_8",53,3387,90,.97],
		["lamp_6",54.6,3429,90,1.],["lamp_8",56.6,3460,90,1.],
		["railing",54,3417,87,1.12,true],["railing",54.25,3421.55,87,1.11,true],
		["separator",55,3437,87,1.,true],["separator",55.15,3439.26,85,.98,true],
		["scree_07",53.4,3441,9,.72,true],["scree_08",50.1,3380,5,.75,true]
	],
	"East freight":[
		["tower_6",120,3391,10,1.67],["municipal_08",141,3393,-90,1.33],
		["municipal_06",119,3428,90,1.41],["scree_03",108,3435,-17,1.,true],
		["municipal_11",126,3405,-90,1.1]
	]
}

# Staggered stops leave the centre and the entire rail crossing unrestricted.
const CONTROL := [
	["concrete",1.75,3424,8],["concrete",3.45,3423.8,7],
	["concrete_right",12.7,3422,-19],["barrier",13.8,3422,-4],
	["barrier",2.8,3417,15],["cone",4.4,3415,0],["cone",11.8,3419,8],
	["rail_long",-46,3427,-4],["guardrail",-54.5,3428,3],
	["barrier",3.8,3488,-9],["concrete_left",12.6,3488,15],
	["cone",54,3376,0],["cone",54.2,3374.5,10],
	["cone",56.6,3455,22],["barrier",56,3457,67],
	["cone",4.35,3366,-7],["cone",4.25,3364,67],
	["concrete",-.3,3333,5],["barrier",13.5,3334,-6]
]
