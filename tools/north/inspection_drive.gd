extends "drive.gd"

# Drive from the moving lane, through the inspection road and back.
# Use --rinse for the hill gate. Compare both merges with --reverse.
const SCALE_LANE := [
	[606.48,10208.6], [601.082,10251.221], [597.461,10280.017], [595.467,10294.912],
	[595.555,10308.102], [597.842,10320.669], [600.095,10331.293], [600.799,10343.832],
	[599.89,10356.147], [597.605,10367.218], [595.187,10375.098], [592.576,10385.07],
	[589.051,10395.937], [584.688,10405.45], [579.064,10414.489], [571.485,10424.875],
	[563.754,10436.081], [558.259,10445.837], [552.177,10459.672], [545.661,10473.318],
	[538.683,10486.735], [531.216,10499.878]]
const RINSE_LANE := [
	[-1834.991,11133.431], [-1857.587,11129.044], [-1887.003,11123.039], [-1910.49,11117.997],
	[-1922.237,11115.502], [-1935.522,11115.222], [-1949.28,11116.803], [-1958.741,11117.505],
	[-1971.134,11117.466], [-1980.981,11115.259], [-1989.838,11113.33], [-1999.226,11109.44],
	[-2006.43,11105.158], [-2015.963,11098.031], [-2025.693,11091.735], [-2035.861,11087.16],
	[-2049.299,11083.185], [-2068.511,11077.549], [-2087.681,11071.776], [-2104.884,11066.416],
	[-2122.988,11060.589], [-2138.191,11055.542], [-2155.242,11049.712]]


func run() -> void:
	var stage = load("res://main.tscn").instantiate()
	root.add_child(stage)
	for i in 16:
		await physics_frame
	game = stage.get_node("Game")
	world = game.corridor
	car = game.car
	for node in game.player.get_children():
		if node.get_script()==preload("res://gameplay/player_input.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var csv := OS.get_environment("NORTH_TRACE")
	if not csv.is_empty():
		trace = FileAccess.open(csv,FileAccess.WRITE)
		trace.store_line("tick,lane,x,y,z")
	var rinse := "--rinse" in OS.get_cmdline_user_args()
	if rinse:
		wanted["rinse_head"] = Vector2(-1985.971,-11128.411)
		wanted["rinse_sentry"] = Vector2(-1983.624,-11083.605)
		turnoff(RINSE_LANE, "rinse", "chalk", 5.)
	else:
		wanted["abbott_carrier"] = Vector2(600.311,-10384.209)
		turnoff(SCALE_LANE, "abbott", "i35", 8.)
	if "--reverse" in OS.get_cmdline_user_args():
		route.reverse()
		labels.reverse()
	if not cold_start():
		printerr("Cannot enter the truck")
		quit(1)
		return
	observe_contacts()
	var ok := await drive()
	if trace:
		trace.close()
	quit(0 if ok else 1)


func turnoff(path: Array, label: String, road: String, width: float) -> void:
	var points := PackedVector2Array()
	for pair in path:
		points.append(Vector2(pair[0],pair[1]))
	var curve := Curve2D.new()
	for i in points.size():
		var a := points[maxi(0,i-1)]
		var b := points[mini(points.size()-1,i+1)]
		var t := a.direction_to(b)/3.
		curve.add_point(points[i],-t*points[i].distance_to(a),t*points[i].distance_to(b))
	var samples: PackedVector3Array = world.get_node(road).samples
	for sample in ceili(curve.get_baked_length()):
		var at := curve.sample_baked(sample,true)
		var paved := false
		for p in samples:
			if at.distance_squared_to(Vector2(p.x,-p.z))<width*width:
				paved = true
				break
		var y: float = world.relief.deck(at.x,-at.y) if paved else world.relief.grade(at.x,-at.y)
		route.append(Vector3(at.x,y+.18,-at.y)+world.position)
		labels.append(road if paved else label)


func lane_speed(at: Vector3, limit: float) -> float:
	var q: Vector3 = at-world.position
	var gap := Vector2(q.x,q.z).distance_to(wanted.values()[0])
	return minf(limit,lerpf(6.7,16.,smoothstep(66.,126.,gap)))
