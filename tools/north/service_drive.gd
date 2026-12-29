extends "drive.gd"

# Start on the Stockyards road. Leave the paved lane under steering,
# take the broken service road to the pump, park, and rejoin traffic.
const WAY_IN := [
	[-1034,12109], [-1041,12114], [-1051,12114], [-1066,12108], [-1082,12107],
	[-1096,12112], [-1106,12119], [-1112,12125], [-1117,12128], [-1119.5,12129.2]]
const WAY_OUT := [
	[-1125,12129.5], [-1132,12127], [-1135,12122], [-1133,12116], [-1128,12113],
	[-1119,12111], [-1108,12112.7], [-1099.2,12108.8], [-1082,12103.3],
	[-1065.2,12104.3], [-1051,12110.2], [-1043,12115], [-1039,12122]]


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
	wanted["wingstop_starboard"] = Vector2(-1104.852,-12141.645)
	var ok := await drive_to_pump()
	if trace:
		trace.close()
	quit(0 if ok else 1)


func drive_to_pump() -> bool:
	make_route(false)
	if not cold_start():
		return false
	observe_contacts()
	if not await drive():
		return false
	for frame in 255:
		car.drive(Vector2.ZERO,true)
		await physics_frame
		if car.linear_velocity.length()<.24:
			break
	if not car.exit_vehicle():
		printerr("Failed to disembark at the fill stand")
		return false
	for frame in 45:
		await physics_frame
	print("Station parking ",car.position-world.position," exit ",game.player.position-world.position)
	if not game.player.is_on_floor() or not car.enter_vehicle():
		printerr("Cannot return to the cab")
		return false
	make_route(true)
	return await drive()


func make_route(leave: bool) -> void:
	route.clear()
	turns.clear()
	labels.clear()
	visited.clear()
	var curve := Curve2D.new()
	var points := PackedVector2Array()
	var lane = world.get_node("nw")
	var samples: PackedVector3Array = lane.samples
	if leave:
		var now: Vector3 = car.position-world.position
		points.append(Vector2(now.x,-now.z))
		for pair in WAY_OUT:
			points.append(Vector2(pair[0],pair[1]))
	var low := 12130. if leave else 11850.
	var high := 12320. if leave else 12100.
	for i in range(1,samples.size()-1):
		var p := samples[i]
		if -p.z<low or -p.z>high:
			continue
		var dir := (samples[i+1]-samples[i-1]).slide(Vector3.UP).normalized()
		p += dir.cross(Vector3.UP)*2.12
		points.append(Vector2(p.x,-p.z))
	if not leave:
		for pair in WAY_IN:
			points.append(Vector2(pair[0],pair[1]))
	for i in points.size():
		var a := points[maxi(0,i-1)]
		var b := points[mini(points.size()-1,i+1)]
		var t := a.direction_to(b)/3.
		curve.add_point(points[i],-t*points[i].distance_to(a),t*points[i].distance_to(b))
	for sample in ceili(curve.get_baked_length()):
		var at := curve.sample_baked(sample,true)
		var paved := (at.x> -1038. and at.y<12110.) or (leave and at.y>12128. and at.x> -1050.)
		var y: float = world.relief.deck(at.x,-at.y) if paved else world.relief.grade(at.x,-at.y)
		route.append(Vector3(at.x,y+.18,-at.y)+world.position)
		labels.append("departure" if leave else "pull_in")


func lane_speed(at: Vector3, limit: float) -> float:
	var q: Vector3 = at-world.position
	return minf(limit,lerpf(5.2,17.,smoothstep(28.,80.,absf(q.z+12115.))))
