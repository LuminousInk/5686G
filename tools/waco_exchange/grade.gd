extends SceneTree

# Run this file against the prior checkout first, then against the new one.
# Compare the single-precision positions used by Godot and their support grid.
const LANES := ["i35","sh130","access","rail_south","rail_north","nw","chalk","se","sw"]
var pavement := PackedVector3Array()
var supports := {}
var relief


func _initialize() -> void:
	var folder := OS.get_environment("RELOAD_DIR")
	if not folder.is_absolute_path() or not DirAccess.dir_exists_absolute(folder):
		printerr("Set RELOAD_DIR to an absolute path to a scratch directory")
		quit(2)
		return
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://../content/zones/i35_corridor.json"))
	relief = preload("res://world/relief.gd").new(plan)
	relief.prepare_pads(JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json")))
	var origin: Vector3 = Vector3(-713,0,-3533)+relief.depot
	for lane in LANES:
		var road = preload("res://world/railway.gd").new() if lane.begins_with("rail") else preload("res://world/highway.gd").new()
		if lane=="rail_north":
			road.tracks=2
		road.build(plan[lane],16 if lane=="i35" else 10,relief)
		measure(road,origin)
		road.free()
	print("Plaza road samples ",pavement.size()," supporting lattice points ",supports.size())
	if pavement.size()<4905 or supports.size()<270:
		printerr("Incomplete survey")
		quit(1)
		return
	var path := folder.path_join("plaza-ground.bin")
	if OS.get_environment("WRITE_PRIOR")=="1":
		if FileAccess.file_exists(path):
			printerr("Choose an empty scratch directory")
			quit(2)
			return
		var out := FileAccess.open(path,FileAccess.WRITE)
		out.store_var(pavement)
		out.store_var(supports)
		out.close()
		quit()
		return
	var prior := FileAccess.open(path,FileAccess.READ)
	if not prior:
		printerr("Missing baseline")
		quit(2)
		return
	var same: bool = pavement==prior.get_var() and supports==prior.get_var()
	print("Road, edge, shoulder and support elevations unchanged ",same)
	quit(0 if same else 1)


func measure(road,origin:Vector3) -> void:
	var length:float=road.curve.get_baked_length()
	for i in ceili(length*2):
		var at:Vector3=road.curve.sample_baked(i*.5)
		var delta:=at-origin
		if absf(delta.z)>155 or absf(delta.x-80)>195:
			continue
		var right:Vector3=(road.curve.sample_baked(i*.5+.1)-at).normalized().cross(Vector3.UP)
		for offset in [-road.half-1.,-road.half,0,road.half,road.half+1.]:
			var edge:Vector3=at+right*offset
			var lattice:={}
			edge.y=relief.grade(edge.x,edge.z,lattice)
			pavement.append(edge)
			for p in lattice:
				supports[p]=Vector3(p.x,lattice[p],p.y)
