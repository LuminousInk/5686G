extends RefCounted

# Source widths measured at import. Walk from the leading edge in local +X,
# with the curb lip on -Z. Half and quarter flags end short of the alleys.
# Leave driveways free at the filling station, the bays and the clinic.
const SHOULDER := {
	"walk":-.038, "walk_half":-.04, "walk_square":-.04,
	"walk_bad":-.048, "walk_end":-.122, "walk_smash":-.19,
	"walk_cove":-.086, "walk_fan":-.042, "walk_wide":-.037,
	"walk_worn":-.093, "walk_broad":-.071, "walk_round":-.188,
	"walk_curve":-.199, "walk_bare":-.042,
}
const EDGES := {
	"FloresWalk":[
		[-1115.307,7601.947,207.072,["walk_wide","walk_worn","walk_wide","walk_wide","walk_worn","walk_wide","walk_worn","walk_wide","walk_wide","walk_worn","walk_wide","walk_wide","walk_end"]],
		[-1155.135,7637.732,27.072,["walk_wide","walk_worn","walk_wide","walk_wide","walk_worn","walk_wide","walk_wide","walk_end"]],
		[-1075.432,7649.268,179.591,["walk_end","walk","walk_half","walk","walk_bad","walk","walk_smash","walk","walk_end"]],
		[-1097.102,7608.479,54.46,["walk_half","walk","walk_bad","walk","walk","walk_end"]],
		[-1043.218,7640.35,51.37,["walk_square","walk","walk","walk_half","walk_bad","walk_smash","walk","walk_end"]],
		[-1037.275,7611.906,231.37,["walk_end","walk","walk_bare","walk_half","walk_end"]]
	],
	"LavacaWalk":[
		[-957.695,7646.281,181.56,["walk_wide","walk_worn","walk_wide","walk_wide","walk_wide","walk_worn","walk_worn","walk_wide","walk_end"]],
		[-900.946,7644.738,181.56,["walk_wide","walk_worn","walk_wide","walk_wide","walk_worn","walk_end"]],
		[-1051.522,7662.355,1.56,["walk_square","walk","walk_bad","walk","walk_smash","walk","walk","walk_bad","walk","walk_end"]],
		[-939.236,7659.216,1.56,["walk_end","walk_half","walk_bad","walk","walk_bare","walk_end"]],
		[-957.524,7580.973,271.56,["walk_end","walk_wide","walk_wide","walk_worn","walk_wide","walk_worn","walk_wide","walk_wide"]],
		[-942.236,7642.95,91.56,["walk_wide","walk_worn","walk_wide","walk_wide","walk_wide","walk_worn","walk_wide","walk_wide","walk_end"]],
		[-1204.724,7661.618,-0.409,["walk_half","walk","walk_bad","walk","walk","walk_smash","walk","walk_half","walk_end"]],
		[-1143.425,7662.017,-0.409,["walk_half","walk_bad","walk","walk","walk_bad","walk","walk","walk_end"]]
	],
	"WaterworksPath":[
		[-900.011,7577.874,271.56,["walk_half","walk_bad","walk","walk","walk_smash","walk","walk","walk_bad","walk","walk_end"]],
		[-885.128,7642.673,91.56,["walk_end","walk_bad","walk","walk","walk_smash","walk","walk_end"]]
	],
	"MotorSteps":[
		[-1004.573,7610.361,1.56,["walk_end","walk_bad","walk_half"]]
	],
	"QuarryPath":[
		[-938.887,7694.029,1.56,["walk_wide","walk_worn","walk_wide","walk_wide","walk_end"]],
		[-898.967,7678.89,181.56,["walk_end","walk","walk_bad","walk","walk_smash","walk_end"]]
	],
	"ScalesApron":[
		[-1003.44,7695.625,1.56,["walk_half","walk_bad","walk","walk","walk_smash","walk","walk","walk_end"]]
	],
	"EastCurb":[
		[-851.853,7691.614,1.56,["walk_end","walk_bad","walk","walk_smash","walk","walk","walk","walk","walk","walk_bad","walk_end"]]
	],
	"BaggageWalk":[
		[-827.086,7677.56,181.56,["walk_end","walk","walk_bad","walk","walk_end"]],
		[-763.629,7675.769,181.56,["walk_end","walk_bad","walk","walk","walk","walk_end"]]
	],
	"TransferWalk":[
		[-830.956,7597.73,-85.651,["walk_end","walk_wide","walk_worn","walk_wide","walk_wide","walk_wide","walk_worn","walk_wide","walk_wide","walk_wide","walk_end"]],
		[-805.529,7661.753,94.349,["walk_worn","walk_wide","walk_wide","walk_wide","walk_worn","walk_wide","walk_wide","walk_wide","walk_wide","walk_worn"]]
	],
	"HotelWalk":[
		[-950.23,7057.62,180,["walk_half","walk","walk_bad","walk_half","walk","walk","walk_bad","walk","walk_end"]],
		[-1000.52,7070.42,0,["walk_half","walk_bad","walk","walk_end"]],
		[-948.44,7008.87,-90,["walk_bad","walk","walk_smash","walk","walk","walk_bad","walk_half"]],
		[-935.62,7043.19,90,["walk_half","walk_bad","walk","walk_smash","walk"]],
		[-881.24,7057.61,180,["walk_smash","walk_half","walk_end"]],
		[-1001.6,7054.28,90,["walk_square","walk","walk_bad","walk_half","walk_end"]]
	],
	"WarehouseWalk":[
		[-1078.61,7030.23,-90,["walk","walk_half","walk_bad","walk","walk_half"]],
		[-1065.82,7032.45,90,["walk_bad","walk","walk_end"]],
		[-1081.03,7057.39,180,["walk","walk_bad","walk_square","walk","walk_smash","walk","walk_end"]],
		[-1108.91,7070.58,0,["walk_half","walk","walk_bad","walk","walk_square"]],
		[-1041,7057.28,180,["walk_bad","walk_half","walk","walk","walk_half"]],
		[-1120.54,7162.7,0,["walk_smash","walk","walk_bad","walk","walk_end"]]
	],
	"SquareWalk":[
		[-761.89,7057.56,180,["walk","walk_bad","walk","walk_end"]],
		[-794.63,7057.54,180,["walk_half","walk","walk","walk_bad","walk","walk_half"]],
		[-760.41,7010.04,-90,["walk","walk_bad","walk","walk","walk_half","walk_bad","walk"]],
		[-747.57,7055.64,90,["walk","walk_bad","walk_half","walk","walk_smash","walk_end"]],
		[-715.34,7057.59,180,["walk_smash","walk_bad","walk","walk_half","walk","walk_end"]],
		[-823.12,7070.63,0,["walk_half","walk","walk","walk_bad","walk_half"]],
		[-791.87,7070.62,0,["walk_smash","walk","walk_half","walk_bad","walk_end"]],
		[-746.12,7070.48,0,["walk_half","walk","walk_bad","walk_half","walk_end"]],
		[-747.44,7095.94,90,["walk_end","walk","walk","walk_half","walk_square"]],
		[-760.47,7073.32,-90,["walk_half","walk_smash","walk","walk_bad","walk_end"]],
		# Rear access to the boarding houses, with a broken turn-in
		# and a gap for the entrance to the back stairs.
		[-805.92,7023.23,0,["walk_end","walk_bad","walk_half","walk"]],
		[-782.37,7024.04,0,["walk_bad","walk_half","walk","walk_end"]]
	],
	"CafePavement":[
		[-1133.39,7503.32,180,["walk_worn","walk_wide","walk_wide","walk_wide","walk_bad","walk_half"]],
		[-1175.03,7516.44,0,["walk","walk_bad","walk","walk_end"]],
		[-1144.37,7516.83,0,["walk_broad","walk_worn","walk_bad","walk","walk_half"]],
		[-1128.97,7503.51,180,["walk_end"]],
		[-1016.65,7503.43,180,["walk_smash","walk","walk_half","walk","walk_bad","walk","walk_half","walk_end"]],
		[-1060,7516.44,0,["walk_bad","walk_half","walk","walk","walk_bad","walk_end"]]
	],
	"RiverPavement":[
		[-927.61,7362.32,-90,["walk","walk_bad","walk","walk_half","walk","walk_smash","walk_end"]],
		[-927.64,7407.36,-90,["walk_bad","walk_square"]],
		[-914.59,7413.45,90,["walk","walk_half","walk_bad","walk","walk_bad","walk_half","walk_end"]],
		[-932.2,7416.53,180,["walk_half","walk_bad","walk_end"]],
		[-884.01,7416.62,180,["walk_smash","walk","walk_bad","walk","walk_half"]],
		[-1007.86,7416.65,0,["walk","walk_bad","walk_bad","walk","walk_end"]],
		[-997.11,7429.44,0,["walk_half","walk_bad","walk","walk_half","walk_end"]],
		[-1009.58,7407.83,90,["walk","walk_bad","walk","walk_half","walk_end"]]
	],
	"EastPavement":[
		[-774.43,7213.18,-90,["walk","walk_half","walk_bad","walk","walk_end"]],
		[-761.56,7262.76,90,["walk","walk_bad","walk","walk_smash","walk_half","walk_bad","walk"]],
		[-761.49,7447.42,90,["walk_half","walk","walk_bad"]],
		[-817.08,7429.41,0,["walk_half","walk","walk_bad","walk","walk_end"]],
		[-750.94,7429.48,0,["walk_smash","walk_bad","walk_half","walk_end"]],
		[-738.52,7476.76,-90,["walk_bad","walk","walk_end"]],
		[-725.51,7524.92,90,["walk","walk_half","walk","walk_bad","walk","walk_half"]],
		[-688.71,7343.52,0,["walk","walk","walk_bad","walk_end"]],
		[-591.74,7330.87,180,["walk_half","walk_bad","walk","walk_bad","walk","walk","walk_end"]],
		[-703.43,7352.98,-90,["walk","walk_bad","walk_half","walk_smash","walk_end"]]
	]
}


static func build(district) -> void:
	for block: String in EDGES:
		for run in EDGES[block]:
			var yaw := deg_to_rad(float(run[2]))
			var direction := Vector2(cos(yaw),-sin(yaw))
			var at := Vector2(run[0],run[1])
			for key: String in run[3]:
				var bounds: Dictionary = district.depot.models[key]
				var half := .5*float(bounds.maximum[0]-bounds.minimum[0])
				var step := direction*half
				panel(district,block,key,at+step,yaw)
				at += 2.*step + .006*direction


static func panel(city,block: String,key: String,at: Vector2,yaw: float) -> void:
	var x := at.x
	var z := at.y
	var n := Vector3(city.grade(x-3.,z)-city.grade(x+3.,z),6.,
			city.grade(x,z-3.)-city.grade(x,z+3.))
	var axis := Basis(Quaternion(Vector3.UP,n.normalized()))*Basis(Vector3.UP,yaw)
	var p := Vector3(x,city.grade(x,z)+float(SHOULDER[key]),z)
	city.place(block,key,Transform3D(axis,p))
