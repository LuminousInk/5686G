extends RefCounted

# Atlas centre, half extents, upper chain rise (m), seed, chain
# bearing (degrees), habitat. Bounds follow complete 128 m collision
# fields. Deliberately leave the developed sides of each district alone.
enum { PRAIRIE, HILLS, BRUSH }

const WINDOWS := [
	[Vector2(936,-11704),Vector2(128,192),5.2,31,0,PRAIRIE],
	[Vector2(1040,-11296),Vector2(80,184),4.8,47,0,PRAIRIE],
	[Vector2(912,-10648),Vector2(80,112),5.6,51,0,PRAIRIE],
	[Vector2(320,-5744),Vector2(144,208),12.8,67,0,HILLS],
	[Vector2(304,-5264),Vector2(144,192),15.2,73,0,HILLS],
	[Vector2(608,-2744),Vector2(152,120),11.4,89,0,HILLS],
	[Vector2(448,-2440),Vector2(128,112),9.8,97,0,HILLS],
	# North approaches, Waco margins and the western chalk road.
	[Vector2(2240,-13824),Vector2(128,192),3.9,8889,-15,PRAIRIE],
	[Vector2(1728,-13696),Vector2(128,192),4.5,6722,-1,PRAIRIE],
	[Vector2(2240,-13312),Vector2(128,192),4.6,1574,-6,PRAIRIE],
	[Vector2(1728,-13184),Vector2(128,192),3.4,3720,147,PRAIRIE],
	[Vector2(2240,-12800),Vector2(128,192),5.0,5880,207,PRAIRIE],
	[Vector2(1728,-12672),Vector2(128,192),5.4,7681,-28,PRAIRIE],
	[Vector2(2240,-12288),Vector2(128,192),5.0,1112,165,PRAIRIE],
	[Vector2(1728,-12160),Vector2(128,192),4.3,381,-25,PRAIRIE],
	[Vector2(64,-11776),Vector2(128,192),5.3,5769,216,PRAIRIE],
	[Vector2(2240,-11776),Vector2(128,192),4.2,8094,220,PRAIRIE],
	[Vector2(-1984,-11648),Vector2(128,192),5.1,3764,29,PRAIRIE],
	[Vector2(1472,-11392),Vector2(128,192),3.4,5094,183,PRAIRIE],
	[Vector2(1984,-11264),Vector2(128,192),5.0,6547,-37,PRAIRIE],
	[Vector2(-1344,-10752),Vector2(128,192),4.5,8928,143,PRAIRIE],
	[Vector2(-576,-10752),Vector2(128,192),5.6,4100,-39,PRAIRIE],
	[Vector2(2112,-10752),Vector2(128,192),4.5,7039,205,PRAIRIE],
	[Vector2(1600,-10368),Vector2(128,192),4.2,8599,-32,PRAIRIE],
	[Vector2(-832,-10304),Vector2(128,128),5.1,3261,118,PRAIRIE],
	[Vector2(-1600,-10240),Vector2(128,192),4.6,1089,216,PRAIRIE],
	[Vector2(2112,-9984),Vector2(128,192),5.5,4975,1,PRAIRIE],
	[Vector2(-1472,-9792),Vector2(128,128),3.7,1889,-58,PRAIRIE],
	[Vector2(-320,-9600),Vector2(128,192),3.8,4288,159,PRAIRIE],
	[Vector2(2112,-9472),Vector2(128,192),3.4,971,207,PRAIRIE],
	[Vector2(-1728,-9344),Vector2(128,192),4.0,1496,163,PRAIRIE],
	[Vector2(-1216,-9152),Vector2(128,128),3.7,6296,-25,PRAIRIE],
	[Vector2(2112,-8960),Vector2(128,192),4.0,5381,155,PRAIRIE],
	[Vector2(-448,-8896),Vector2(128,128),3.7,3070,235,PRAIRIE],
	[Vector2(-960,-8704),Vector2(128,192),5.3,8503,159,PRAIRIE],
	[Vector2(-1600,-8448),Vector2(128,192),5.0,5706,188,PRAIRIE],
	[Vector2(-320,-8448),Vector2(128,192),4.3,5041,40,PRAIRIE],
	[Vector2(2240,-8448),Vector2(128,192),4.3,8601,217,PRAIRIE],
]
