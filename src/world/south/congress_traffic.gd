extends RefCounted

const Stock = preload("res://world/south/stock.gd")
const REVIEWED_COUNTS := {"highwayman":4,"corvega":5,"bike":1}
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


# The ordinary caller retains the existing legacy provider. A reviewed caller
# must explicitly supply its own qualified provider; there is no fallback.
static func install(district: Node3D, grade: Callable) -> void:
	if district.has_node("CongressTraffic") or not Stock.mount():
		return
	_install(district,grade,Stock.new(),Stock.read,false)


static func install_reviewed(district: Node3D, grade: Callable, ready: Callable, create: Callable, read: Callable) -> bool:
	if district.has_node("CongressTraffic") or not grade.is_valid() or not ready.is_valid() or not create.is_valid() or not read.is_valid():
		return false
	if ready.call()!=true:
		return false
	var batch = create.call()
	if not batch is RefCounted or not batch.has_method("place") or not batch.has_method("publish"):
		return false
	return _install(district,grade,batch,read,true)


static func _install(district: Node3D, grade: Callable, batch, read: Callable, scoped: bool) -> bool:
	var body := StaticBody3D.new()
	body.name = "CongressTraffic"
	var shapes := {}
	for row: Array in STOPS:
		var key: String = row[0]
		if scoped and not REVIEWED_COUNTS.has(key):
			continue
		var x: float = row[2]
		var z: float = row[3]
		var up := Vector3(grade.call(x-1.,z)-grade.call(x+1.,z),2.,
			grade.call(x,z-1.)-grade.call(x,z+1.)).normalized()
		# Stock uses the imported bounds. The bike tires sit 54 mm above that box.
		var foot := Vector3(x,grade.call(x,z)-(.079 if key=="bike" else .025),z)
		if batch.place(key,row[1],foot,SPANS[key],row[4],315.,up)==Vector3.ZERO:
			if scoped:
				body.free()
				return false
			continue
		if scoped:
			var entries = batch.get("batches")
			if not entries is Dictionary or not entries.get(key) is Dictionary:
				body.free()
				return false
			var poses = entries[key].get("poses")
			if not poses is Array or poses.is_empty() or not poses.back() is Transform3D or not poses.back().is_finite():
				body.free()
				return false
		var pose: Transform3D = batch.batches[key].poses.back()
		if not shapes.has(key):
			# Bake uniform scale once per source. All instances use these
			# same transformed triangles, including windows and wheel gaps.
			var faces := PackedVector3Array()
			var source = read.call(key)
			if scoped and (not source is Dictionary or not source.get("parts") is Array):
				body.free()
				return false
			for part in source.parts:
				if scoped and (not part is Array or part.size()!=2 or not part[0] is Mesh or not part[1] is Transform3D):
					body.free()
					return false
				faces.append_array(part[1]*part[0].get_faces())
			if scoped and (faces.is_empty() or faces.size()%3!=0):
				body.free()
				return false
			var hull := ConcavePolygonShape3D.new()
			hull.backface_collision = true
			hull.set_faces(Transform3D(Basis.from_scale(pose.basis.get_scale()),Vector3.ZERO)*faces)
			shapes[key] = hull
		var hit := CollisionShape3D.new()
		hit.name = row[1]
		hit.shape = shapes[key]
		hit.transform = pose.orthonormalized()
		body.add_child(hit)
	if scoped and body.get_child_count()!=10:
		body.free()
		return false
	batch.publish(body)
	if scoped and not reviewed_groups(body):
		body.free()
		return false
	district.add_child(body)
	return true


# The qualified provider uses the same batch publication contract as Stock.
# Validate all three groups before attaching the body to the live district.
static func reviewed_groups(body: Node3D) -> bool:
	for key: String in REVIEWED_COUNTS:
		var group := body.get_node_or_null("Source_"+key)
		var expected: int = REVIEWED_COUNTS[key]
		if not group or not group.get_meta("roles",null) is Array or not group.get_meta("placements",null) is Array:
			return false
		if group.get_meta("roles").size()!=expected or group.get_meta("placements").size()!=expected or group.get_child_count()==0:
			return false
		for visual in group.get_children():
			if visual is MeshInstance3D:
				if expected!=1 or not visual.mesh:
					return false
			elif visual is MultiMeshInstance3D:
				if not visual.multimesh or not visual.multimesh.mesh or visual.multimesh.instance_count!=expected:
					return false
			else:
				return false
	return body.get_child_count()==13
