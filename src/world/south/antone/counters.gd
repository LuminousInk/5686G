extends RefCounted

# Additional, already imported owner kit pieces. Use the native submeshes
# and materials, including the individual fittings on the cooler and radio.
const Kit = preload("res://world/south/stock.gd")
# Original kit key, x, z, longest dimension, yaw, support offset, optional note.
const FIXTURES := {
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
	"incoming":["Read the receiving log","PRODUCE EXCHANGE   /   RECEIVING\n\nCanned peaches, two jars. Leave them for the children.\n\nCopper relays, none. Lucio has the old compressor apart by the blue locomotive. Send both relays to Paz."],
	"roll":["Listen to the clinic radio","SAN JOSÉ   /   AFTERNOON ROLL\n\nMina, the last family from the coach made it in. Keep the west cot free. Paloma's bringing the driver up on foot.\n\nSave a bottle for him."],
	"dispatch":["Listen to the dispatch radio","WEST SIDING   /   FINAL MOVE\n\nHold that switch. The tank's still shedding sparks.\n\nCut the reefer loose, get everybody off the belt and send them south by the river. The lower road still holds."]
}
var shapes := {}


func schedule(city,steps: Array) -> void:
	if Kit.mount():
		for block in FIXTURES:
			steps.append(publish.bind(city,block))


func publish(city,block: String) -> void:
	var district := Marker3D.new()
	district.name = block
	city.area.add_child(district)
	var stock := Kit.new()
	var notes := {}
	for r in FIXTURES[block]:
		var key: String = r[0]
		var p := Vector3(r[1],city.grade(r[1],r[2])+(r[5] if r.size()>5 else -.016),r[2])
		var distance := clampf(54.+r[3]*17.,57.,243.)
		if stock.place(key,block,p,r[3],r[4],distance)==Vector3.ZERO:
			push_error("Missing counter source "+key)
		if r.size()>6:
			notes[key] = NOTES[r[6]]
	for key: String in stock.batches:
		var body := StaticBody3D.new()
		body.name = block+"_"+key
		body.set_meta("module",key)
		if notes.has(key):
			body.set_meta("san_antonio_note",notes[key])
		if not shapes.has(key):
			var faces := PackedVector3Array()
			for piece: Array in Kit.read(key).parts:
				faces.append_array(piece[1]*piece[0].get_faces())
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			shapes[key] = shape
		for pose: Transform3D in stock.batches[key].poses:
			var hit := CollisionShape3D.new()
			hit.shape = shapes[key]
			hit.transform = pose
			body.add_child(hit)
		district.add_child(body)
	stock.publish(district)
