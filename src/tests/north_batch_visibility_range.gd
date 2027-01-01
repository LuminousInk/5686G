extends SceneTree

# Public test geometry only. Real authored repeated road-placement coordinates
# exercise the renderer-facing range math without loading owner original art.
const Site = preload("res://world/north/site.gd")
const Stops := "res://world/north/stops.json"
const REACH := 75.
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("NORTH_BATCH_FAIL ",label)


func authored_poses(stops: Array, name: String, key: String) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for entry: Dictionary in stops:
		if entry.id!=name:
			continue
		var base: Array = entry.items[0]
		# Reuse actual authored X/Z, yaw and support slopes, with the public
		# fixture's flat grade. No private source-model shape assumed here.
		for row: Array in entry.items:
			if row[1]!=key:
				continue
			var up := Vector3(-row[6],1.,row[7]).normalized()
			var tilt := Basis(Quaternion(Vector3.UP,up))
			poses.append(Transform3D(tilt*Basis(Vector3.UP,deg_to_rad(row[4])),
				Vector3(row[2]-base[2],row[5],base[3]-row[3])))
	return poses


func check_group(site: Site, part: MeshInstance3D, poses: Array[Transform3D], label: String, least_span: float) -> void:
	check(poses.size()>=2,label+" authored repeat")
	if poses.size()<2:
		return
	# Independent CPU witness of the member and merged bounds, not a
	# claim that headless dummy rendering actually displayed the geometry.
	var bounds := part.mesh.get_aabb()
	var union := (poses[0]*part.transform)*bounds
	var points: Array[Vector3] = []
	for pose: Transform3D in poses:
		var box := (pose*part.transform)*bounds
		union = union.merge(box)
		points.append(box.get_center())
	var center := union.get_center()
	var max_member_distance := 0.
	for point: Vector3 in points:
		max_member_distance = maxf(max_member_distance,point.distance_to(center))
	check(poses[0].origin.distance_to(poses[-1].origin)>least_span,label+" real authored spread")
	check(max_member_distance>1.,label+" nontrivial batch center offset")
	var batch: MultiMeshInstance3D = site.repeat(part,poses,REACH)
	check(batch.multimesh.mesh==part.mesh and batch.multimesh.instance_count==poses.size(),label+" unchanged native mesh/count")
	check(is_equal_approx(batch.visibility_range_end,REACH+max_member_distance),label+" exact protected batch range")
	check(is_equal_approx(batch.visibility_range_end_margin,REACH*.07),label+" unchanged hysteresis")
	var old_gap := false
	for point: Vector3 in points:
		var axis := (point-center).normalized()
		if max_member_distance<1. or axis==Vector3.ZERO:
			continue
		var camera := point+axis*(REACH-.25)
		if camera.distance_to(center)>REACH+REACH*.07:
			old_gap = true
		check(camera.distance_to(point)<REACH and camera.distance_to(center)<batch.visibility_range_end,label+" member reach protected")
	check(old_gap,label+" old range would cull an in-range member beyond hysteresis")
	batch.free()


func run() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(Stops))
	if not raw is Array:
		check(false,"actual authored stops file")
		quit(1)
		return
	var stops: Array = raw
	var site := Site.new()
	var part := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(3.,2.,8.)
	part.mesh = cube
	# Deliberate asymmetric child origin and rotation exercise full
	# composed transforms, not simply the spread of placement origins.
	part.position = Vector3(1.2,.3,-2.)
	part.rotation.y = .37
	check(cube.get_aabb().size.is_equal_approx(cube.size),"real native visible shape dimensions")
	check_group(site,part,authored_poses(stops,"abbott","thin_base"),"Abbott apron",47.)
	check_group(site,part,authored_poses(stops,"rinse","cap"),"Rinse apron",44.)
	check_group(site,part,authored_poses(stops,"crossbuck","rr"),"Crossbuck signs",96.)
	check_group(site,part,authored_poses(stops,"grid_trinity_01","tower"),"Trinity paired towers",231.)
	site.finish(part,REACH)
	check(is_equal_approx(part.visibility_range_end,REACH) and is_equal_approx(part.visibility_range_end_margin,REACH*.07),"unchanged singleton range/margin")
	var same: Array[Transform3D] = [Transform3D.IDENTITY,Transform3D.IDENTITY]
	check(is_zero_approx(Site.batch_padding(part,same)),"coincident poses do not inflate range")
	part.free()
	site.free()
	print("NORTH_BATCH_SOURCE_FIXTURE checks=",checks," failures=",failures,"; public shape, authored rows, no private assets")
	quit(1 if failures else 0)
