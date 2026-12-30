extends "res://world/south/antone/downtown.gd"

# Reuse the actual V1 publisher, exact source triangle collision strips,
# batch geometry and culling; selected authored V2 rows only.
const Pages = preload("res://world/south/antone/review/flores_exact_pages.gd")
var proof: Dictionary

func layout_subset(profile,sources: Pages) -> void:
	relief=profile
	depot=sources
	proof=sources.proof
	for block: String in proof.building_rows:
		for row: Array in proof.building_rows[block]:
			street(block,row)
	for row: Array in proof.road_rows:
		var x: float=row[1]
		var z: float=row[2]
		var d := 4.
		var rise := Vector3(grade(x-d,z)-grade(x+d,z),d*2.,grade(x,z-d)-grade(x,z+d))
		var axis := Basis(Quaternion(Vector3.UP,rise.normalized()))*Basis(Vector3.UP,deg_to_rad(row[3]))
		var at := Vector3(x,grade(x,z)+.018,z)
		var scale: float = row[4] if row.size()>4 else 1.
		if row.size()>6:
			at.y += float(row[5])
			axis=axis*Basis(Vector3.BACK,deg_to_rad(row[6]))
		place("FloresRoad",row[0],Transform3D(axis.scaled(Vector3.ONE*scale),at))
	for run: Array in proof.walk_runs:
		var yaw := deg_to_rad(float(run[2]))
		var direction := Vector2(cos(yaw),-sin(yaw))
		var at := Vector2(run[0],run[1])
		for key: String in run[3]:
			var bounds: Dictionary = depot.models[key]
			var half := .5*float(bounds.maximum[0]-bounds.minimum[0])
			var step := direction*half
			var middle := at+step
			var x := middle.x
			var z := middle.y
			var n := Vector3(grade(x-3.,z)-grade(x+3.,z),6.,grade(x,z-3.)-grade(x,z+3.))
			var axis := Basis(Quaternion(Vector3.UP,n.normalized()))*Basis(Vector3.UP,yaw)
			var p := Vector3(x,grade(x,z)+float(proof.walk_shoulder[key]),z)
			place("FloresWalk",key,Transform3D(axis,p))
			at += 2.*step+.006*direction

func schedule_subset(root: Node3D,steps: Array) -> void:
	area=Marker3D.new()
	area.name="FloresExactSourceReview"
	area.set_meta("source_generation",Pages.GENERATION)
	root.add_child(area)
	area.global_position=Vector3.ZERO
	steps.append(depot.upload)
	var runs := {}
	for batch: String in batches:
		var key: String=batches[batch].model
		if not runs.has(key):
			runs[key]=[]
		runs[key].append(batch)
	for key: String in runs:
		for page: Dictionary in depot.models[key].pages:
			steps.append(stream_page.bind(runs[key],page.key))
	# These exact three primary blocks have no owner-issued trade/note/actor
	# entries; don't invent them or load full city's counters/cast.
