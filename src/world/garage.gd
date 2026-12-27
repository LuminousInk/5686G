extends RefCounted

# The original StaticBody3Ds own the prompts, collision and saved state.
# These local visuals start on the floor inside each body's VisualRoot.
const Stock = preload("res://world/model_stock.gd")
const Kit = preload("res://world/civic.gd")
const IRON := "373938"
const ENAMEL := "285555"
const BRASS := "b38448"


static func fit(root: Node3D,kind: String) -> String:
	match kind:
		"prop.vehicle_terminal":
			return kiosk(root)
		"prop.weapon_bench":
			return worktop(root)
	return ""


static func kiosk(root: Node3D) -> String:
	# The screen and keyboard face local +X. Turn them toward the car.
	var display := Stock.place(root,66,Vector3.UP*.798,-PI*.5,.496,97.)
	if not display:
		return ""
	var kit := Kit.new()
	root.rotation.y = -.61*PI
	kit.place("steel",Vector3(0.,.072,0.),Vector3(.592,.144,.571),IRON)
	kit.place("steel",Vector3(0.,.417,0.),Vector3(.478,.596,.483),ENAMEL)
	kit.place("steel",Vector3(0.,.74,0.),Vector3(.64,.116,.595),BRASS)
	kit.place("steel",Vector3(0.,.419,.246),Vector3(.407,.495,.025),"635451")
	for i in 6:
		kit.place("steel",Vector3(0.,.235+i*.044,.266),Vector3(.29,.019,.044),IRON)
	for side: float in [-1.,1.]:
		kit.place("drum",Vector3(.253*side,.426,0.),Vector3(.056,.59,.056),"5a3424")
		for level: float in [.16,.61]:
			kit.place("patinated",Vector3(side*.253,level,0.),Vector3(.085,.039,.085),BRASS)
	kit.place("lamp",Vector3(.1,.607,.26),Vector3(.075,.027,.018),"99cf91")
	kit.place("steel",Vector3(-.075,.6,.26),Vector3(.145,.059,.02),"d4b475")
	kit.publish(root,"wayfinding",Vector3.ONE)
	return Stock.records[66].path


static func worktop(root: Node3D) -> String:
	var active := ""
	for prop: Array in [
			[18,Vector3(.42,.93,-.12),-1.71,.38],
			[61,Vector3(-.69,.93,.085),-.21,.33],
			[67,Vector3(-.23,.93,-.09),.47,.249],
			[63,Vector3(.68,.16,.015),-.14,.382]]:
		var asset := Stock.place(root,prop[0],prop[1],prop[2],prop[3],70.)
		if asset and active.is_empty():
			active = asset.get_meta("resolved_path")
	if active.is_empty():
		return ""
	var kit := Kit.new()
	kit.place("steel",Vector3(0.,.875,0.),Vector3(2.,.11,.85),"674b36")
	kit.place("steel",Vector3(0.,.122,0.),Vector3(1.92,.076,.76),IRON)
	for side: float in [-1.,1.]:
		for end: float in [-1.,1.]:
			kit.place("steel",Vector3(side*.915,.434,end*.355),Vector3(.104,.868,.108),IRON)
			kit.place("steel",Vector3(side*.915,.027,end*.355),Vector3(.152,.054,.16),BRASS)
		kit.place("steel",Vector3(side*.927,.424,0.),Vector3(.066,.671,.646),ENAMEL)
	kit.place("steel",Vector3(-.55,.495,.023),Vector3(.631,.655,.723),IRON)
	for i in 4:
		var p := Vector3(-.55,.25+i*.158,-.349)
		kit.place("steel",p,Vector3(.58,.142,.051),ENAMEL)
		kit.place("steel",p+Vector3(0.,.004,-.041),Vector3(.168,.032,.047),BRASS)
		kit.place("steel",p+Vector3(.195,.004,-.031),Vector3(.106,.052,.022),"dbbe88")
	# A low lip behind the parts and a shaded task lamp facing the bench.
	kit.place("steel",Vector3(0.,.98,.398),Vector3(1.997,.103,.053),IRON)
	kit.place("patinated",Vector3(.852,1.14,.252),Vector3(.052,.47,.052),ENAMEL)
	kit.place("steel",Vector3(.706,1.376,.254),Vector3(.35,.051,.054),BRASS)
	kit.place("calotte",Vector3(.529,1.308,.25),Vector3(.283,.245,.252),IRON)
	kit.place("beacon",Vector3(.528,1.302,.25),Vector3(.166,.078,.133),"ffe5a7")
	kit.publish(root,"wayfinding",Vector3.ONE)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 1.52
	lamp.light_energy = .71
	lamp.light_color = Color("ffe4ba")
	lamp.position = Vector3(.528,1.211,.197)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 23.
	root.add_child(lamp)
	return active
