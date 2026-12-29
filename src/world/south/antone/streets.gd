extends RefCounted

# Surviving Road City curb assemblies. The original street atlas continues
# across the missing sections and dips. Do not pave over the canal or I-35.
const ROWS := {
	"WestService":[
		["four_way",-1183,7406,0],["cracked",-1197.8,7406,0],["stub",-1207.92,7406,0],
		["asphalt",-1168.2,7406,0],["cut",-1157.77,7406,0],
		["bay",-1183,7420.8,90],["alley",-1183,7431.23,90],
		["asphalt",-1183,7391.2,90],["cracked",-1183,7377.32,90],
		["bay",-1183,7363.44,90],["cut",-1183,7352.98,90],
		["parking",-1168,7430,7,.98],["apron",-1154,7429,11,.98]
	],
	"WalkApproach":[
		["four_way",-921,7423,90],["asphalt",-921,7408.2,90],
		["bay",-921,7394.32,90],["cracked",-921,7380.44,90],
		["asphalt",-921,7366.56,90],
		["cracked",-935.8,7423,180],["alley",-946.23,7423,180],
		["bay",-906.2,7423,0],["asphalt",-892.32,7423,0],["stub",-882.2,7423,180],
		["asphalt",-921,7437.8,90],["cracked",-921,7451.68,90],
		["alley",-921,7462.11,90],["asphalt",-973,7423,0],["cut",-962.54,7423,180],
		["cracked",-986.88,7423,0],["bay",-1000.76,7423,0],["stub",-1010.86,7423,0],
		["asphalt",-1016,7384,90],["cracked",-1016,7397.88,90],["cut",-1016,7408.34,-90],
		["asphalt",-1016,7357,90],["alley",-1016,7346.57,90],
		["cracked",-1016,7336.14,90],["stub",-1016,7326.05,90]
	],
	"FreightRoad":[
		["four_way",-1081,7295,0],["bay",-1081,7280.2,-90],
		["asphalt",-1081,7266.32,90],["cracked",-1081,7252.44,90],
		["alley",-1081,7242.01,90],["cut",-1081,7235.04,90],
		["cracked",-1095.8,7295,0],["stub",-1105.88,7295,0],
		["asphalt",-1066.2,7295,180],["cracked",-1052.32,7295,180],
		["loading",-1112,7274,0],["loading",-1105.04,7274,0],
		["stop_left",-1118.08,7274,0],["stop_right",-1098.96,7274,0],
		["parking",-1036,7262,1],["apron",-1035.8,7272.64,0]
	],
	"Procession":[
		["four_way",-768,7423,90],["cracked",-768,7408.2,-90],["alley",-768,7397.77,90],
		["asphalt",-768,7437.8,-90],["bay",-768,7451.68,-90],
		["asphalt",-768,7465.56,-90],["cut",-768,7476.02,-90],
		["asphalt",-782.8,7423,0],["cracked",-796.68,7423,180],
		["alley",-807.11,7423,180],["stub",-813.68,7423,0],
		["bay",-753.2,7423,180],["asphalt",-739.32,7423,0],
		["alley",-728.89,7423,180],["stub",-722.32,7423,180],
		["cracked",-809,7463.5,90],["bay",-809,7477.38,90],["asphalt",-809,7491.26,90],
		["cut",-809,7501.72,-90],
		["asphalt",-732,7470,90],["cracked",-732,7483.88,90],["bay",-732,7497.76,90],
		["cracked",-732,7511.64,90],["alley",-732,7522.07,90],["stub",-732,7528.64,-90],
		["alley",-732,7459.57,90],["cut",-732,7452.6,90],
		["cracked",-697,7352,90],["asphalt",-697,7365.88,90],["alley",-697,7376.31,90],
		["four_way",-697,7337.2,90],["asphalt",-697,7322.4,90],["bay",-697,7308.52,-90],
		["cut",-697,7298.06,90],["cracked",-682.2,7337.2,0],
		["bay",-668.32,7337.2,0],["cut",-657.86,7337.2,180],
		["alley",-708.32,7337.2,180]
	]
}


# Keep the original dimensions when matching small variations in street grade.
# Paving is seated from the measured road bed published with each mesh.
static func build(owner) -> void:
	for id in ROWS:
		for row in ROWS[id]:
			var x: float = row[1]
			var z: float = row[2]
			var d := 4.
			var rise := Vector3(owner.grade(x-d,z)-owner.grade(x+d,z),d*2.,
					owner.grade(x,z-d)-owner.grade(x,z+d))
			var axis := Basis(Quaternion(Vector3.UP,rise.normalized()))*Basis(Vector3.UP,deg_to_rad(row[3]))
			var at := Vector3(x,owner.grade(x,z)+.018,z)
			var scale: float = row[4] if row.size()>4 else 1.
			owner.place(id,row[0],Transform3D(axis.scaled(Vector3.ONE*scale),at))
