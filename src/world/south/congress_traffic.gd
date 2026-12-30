extends RefCounted

const Stock = preload("res://world/south/stock.gd")
# Drive key, curb, depot-local x/z and yaw. Keep the line of sight from the
# south inspection point to the steps clear of vehicles.
const STOPS := [
	["highwayman","Records office",-16.4,3355.45,87.],
	["corvega","Abandoned right turn",1.2,3353.86,-12.],
	["bus","Last crosstown run",-9.5,3366.75,-89.],
	["wreck","Dry goods pickup",22.7,3384.7,-88.],
	["corvega","Meter row",2.58,3377.9,0.],
	["wreck","Bank loading curb",-10.2,3384.55,93.],
	["bike","Switchman",15.24,3396.65,81.],
	["highwayman","Signal crew",-18.4,3397.1,182.],
	["wreck","Shoulder fire",52.92,3379.73,2.],
	["corvega","Southbound queue",53.53,3384.86,8.],
	["highwayman","Disabled at the river",57.7,3489.,-2.],
	["wreck","Flood debris",-31.,3482.4,64.],
	["corvega","Washed off the bank",-49.7,3481.7,-114.],
	["highwayman","Approach queue",2.02,3495.25,-7.],
	["corvega","Inspection refusal",14.5,3493.1,163.]
]
# The rotated wreck node's imported bounds overstate the actual length.
# Source vertices span 672.17 along z within the 867.13-unit box.
const SPANS := {"highwayman":5.02,"corvega":4.8,"wreck":4.82*867.13/672.17,"bus":9.,"bike":2.5}


static func install(district: Node3D, grade: Callable) -> void:
	if not Stock.mount():
		return
	var batch := Stock.new()
	var body := StaticBody3D.new()
	body.name = "CongressTraffic"
	var shapes := {}
	for row: Array in STOPS:
		var key: String = row[0]
		var x: float = row[2]
		var z: float = row[3]
		var up := Vector3(grade.call(x-1.,z)-grade.call(x+1.,z),2.,
			grade.call(x,z-1.)-grade.call(x,z+1.)).normalized()
		# Stock uses the imported bounds. The bike tires sit 54 mm above that box.
		var foot := Vector3(x,grade.call(x,z)-(.079 if key=="bike" else .025),z)
		if batch.place(key,row[1],foot,SPANS[key],row[4],315.,up)==Vector3.ZERO:
			continue
		var pose: Transform3D = batch.batches[key].poses.back()
		if not shapes.has(key):
			# Bake uniform scale once per source. All instances use these
			# same transformed triangles, including windows and wheel gaps.
			var faces := PackedVector3Array()
			for part: Array in Stock.read(key).parts:
				faces.append_array(part[1]*part[0].get_faces())
			var hull := ConcavePolygonShape3D.new()
			hull.backface_collision = true
			hull.set_faces(Transform3D(Basis.from_scale(pose.basis.get_scale()),Vector3.ZERO)*faces)
			shapes[key] = hull
		var hit := CollisionShape3D.new()
		hit.name = row[1]
		hit.shape = shapes[key]
		hit.transform = pose.orthonormalized()
		body.add_child(hit)
	batch.publish(body)
	district.add_child(body)
