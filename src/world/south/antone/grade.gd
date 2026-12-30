extends RefCounted

# Depot-relative survey, metres. Cut the downtown benches BEFORE relief.gd
# applies the blast profile. Every lane, wheel, rail and terrain tile reads
# the same 8 m triangle lattice. The original canal and cloister pads win.
const IMPACTS := [[-942,7136,60],[-1125,7353,40],[-667,7217,36]]
const STREETS := [
	# Follow the two diagonal approaches in the old street survey. The
	# western service alley joins San Saba where the old paving runs out.
	[-868,7685,-814,7684,-816,7660],[-814,7684,-765,7683],
	[-1007,7689,-948,7687,-890,7686,-867,7685,-868,7670],[-894,7576,-891,7652,-890,7686],
	[-951,7574,-949,7653,-947,7697],[-1183,7514,-1183,7611,-1176,7638],
	[-1091,7588,-1060,7610,-1035,7618],[-1109,7615,-1084,7631,-1064,7656],
	# Commerce and the south service roads.
	[-1255,7448,-1210,7448],[-586,7448,-526,7448],
	[-1210,7471,-1105,7471,-1032,7471,-929,7471,-838,7471,-767,7471,-702,7471,-600,7471],
	[-1210,7423,-1084,7423,-1000,7423,-930,7423,-842,7423,-767,7423,-675,7423,-574,7423],
	# Street ends meet the source curbs. No new road through the cloister.
	[-768,7198,-768,7407,-768,7484,-788,7496,-814,7515],
	[-809,7255,-809,7310],[-809,7366,-809,7509,-800,7565,-771,7573,-733,7573],
	[-732,7448,-732,7533,-714,7570,-646,7570],
	[-771,7561,-771,7610],[-719,7511,-677,7511,-604,7525],
	[-635,7495,-635,7469,-648,7448,-648,7368],
	[-767,7338,-585,7338],[-697,7288,-697,7423],[-662,7302,-662,7402],
	[-830,7298,-750,7298],[-836,7386,-726,7386,-658,7400,-589,7400],
	# Rail terminus, the old market and the west bank.
	[-935,7232,-931,7271,-923,7324,-922,7361,-921,7412,-921,7471,-913,7548],
	[-931,7271,-843,7271,-708,7271],[-1218,7339,-1177,7339],
	[-1062,7339,-1028,7339,-1002,7354],[-1016,7282,-1016,7423],
	[-972,7410,-972,7423,-1006,7472,-1010,7534],[-948,7311,-948,7371,-948,7423],
	[-1081,7220,-1081,7416,-1081,7471,-1086,7540],
	[-1169,7295,-1081,7295,-1016,7295,-972,7313],
	[-1140,7260,-1166,7300,-1183,7360,-1183,7514],[-1164,7406,-1100,7406,-1081,7416],
	[-1060,7371,-1016,7371,-988,7371],[-948,7371,-852,7371,-809,7371],
	[-919,7405,-884,7405,-819,7405],[-877,7500,-873,7580],
	[-1194,7510,-1008,7510,-902,7510],[-1120,7471,-1113,7552],
	# Old northern approaches stop on either side of the primary strike.
	[-942,6940,-942,7066],[-991,7064,-881,7064,-754,7064,-713,7064],
	[-994,7205,-908,7205,-823,7205,-766,7205],
	[-1138,7156,-1054,7156,-1011,7156],[-1011,7093,-1011,7198],
	[-822,7138,-754,7138,-631,7138],[-794,7091,-794,7205],
	[-1128,7064,-1072,7064,-994,7064],[-1072,6981,-1072,7110,-1061,7156,-1081,7220],
	[-1007,6979,-1007,7052,-1011,7093],[-1091,6997,-1011,6997,-942,6997,-870,6997],
	[-818,6997,-750,6997,-713,7026],[-754,6997,-754,7064,-754,7114],
	[-800,7205,-751,7205,-716,7205],[-735,7139,-719,7207]
]


static func reserved(p: Vector2) -> bool:
	# Reserve the actual rows, highway supports and their landing clearances.
	# North of the railhead the old brick wards run up to the three severed roads.
	if Rect2(-1168,6966,470,220).has_point(p):
		return true
	if Rect2(-879,7592,154,138).has_point(p):
		return true
	if Rect2(-1226,7578,392,156).has_point(p):
		return true
	if Rect2(-1224,7186,666,395).has_point(p):
		return true
	if p.y>=7095. and p.y<7186. and absf(p.x+1132.-.49*(p.y-7288.))<32.:
		return true
	if absf(p.y-7448.)<32. and p.x>-1266. and p.x< -512.:
		return true
	if absf(p.x+885.-.075*(p.y-7448.))<29. and p.y>6800. and p.y<7694.:
		return true
	if absf(p.y-7142.-.28*(p.x+942.))<32. and p.x> -1310. and p.x< -532.:
		return true
	return false


static func ground(p: Vector2, original: float) -> float:
	var x := p.x
	var z := p.y
	var fade := smoothstep(-1376.,-1248.,x)*(1.-smoothstep(-536.,-416.,x))
	# The county road follows a shallow crossfall behind the south shops.
	# Continue both sides of its crown through the loading entrances. Keep
	# the undulating prairie beyond the last lots and outside the fork.
	var fork := smoothstep(-1312.,-1216.,x)*(1.-smoothstep(-909.,-827.,x))
	var runout := lerpf(7584.,7680.,fork)
	fade *= smoothstep(6856.,7016.,z)*(1.-smoothstep(runout,7776.,z))
	# Shallow shoulders to the north retain the relief of the Blackland prairie.
	var downtown := -7.+13.5*(1.-smoothstep(7096.,7232.,z))
	downtown += 2.5*(1.-smoothstep(-1184.,-1088.,x))
	downtown += 2.5*smoothstep(-700.,-620.,x)
	downtown += 2.5*smoothstep(7408.,7496.,z)*smoothstep(-864.,-808.,x)
	downtown = lerpf(downtown,-4.5,smoothstep(7408.,7456.,z)*smoothstep(-820.,-760.,x))
	# West and east landings rest at -4.5 m. Give the road a short runout
	# before rejoining the regional terrain. Keep the I-35 cut slightly lower.
	downtown = lerpf(downtown,-4.5,1.-smoothstep(-1200.,-1104.,x))
	var gutter := (1.-smoothstep(11.,31.,absf(x+847.-.096*(z-7411.))))
	downtown -= gutter*1.1*smoothstep(7240.,7336.,z)*(1.-smoothstep(7464.,7552.,z))
	# Lose the height of the western river landing over two blocks.
	var approach := smoothstep(7512.,7630.,z)*(1.-smoothstep(-1144.,-1080.,x))
	downtown = lerpf(downtown,-6.65,approach)
	downtown -= .83*fork*smoothstep(7592.,7720.,z)
	# The old station slab backs onto the prairie. Let the foundations
	# step along the frontage beyond the end of the elevated structure.
	var service := smoothstep(-1040.,-1006.,x)*(1.-smoothstep(-880.,-849.,x))
	service *= smoothstep(7686.,7699.,z)*(1.-smoothstep(7718.,7752.,z))
	var bench := -7.96+.0022*(x+944.)+.46*smoothstep(-916.,-864.,x)
	var grade := lerpf(lerpf(original,downtown,fade),bench,service)
	# The hotel forecourt ends the approach from I-35. Keep the terminal
	# level at its entrances. Recover the hill beyond the coach sheds.
	var court := smoothstep(-867.,-847.,x)*(1.-smoothstep(-761.,-730.,x))
	court *= smoothstep(7688.,7697.,z)*(1.-smoothstep(7719.,7762.,z))
	var terrace := -3.73+clampf(x+822.,-32.,0.)*.062
	terrace += 1.08*smoothstep(-810.,-786.,x)
	return lerpf(grade,terrace,court)
