extends "../north/drive.gd"

# Use the actual spur grade, steering, suspension and exit search. The test
# starts on the spur once. It doesn't turn the truck by moving its transform.
var seen_works := false
var first_sample := 0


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
	approach()
	wanted["Eden"] = Vector2(-722,5409)
	if not cold_start():
		push_error("Vehicle setup failed")
		quit(1)
		return
	observe_contacts()
	if not await drive():
		quit(1)
		return
	for frame in 255:
		car.drive(Vector2.ZERO,true)
		await physics_frame
		if car.linear_velocity.length()<.24:
			break
	if not car.exit_vehicle():
		printerr("Unable to park and get out at ",car.position)
		quit(1)
		return
	for frame in 45:
		await physics_frame
	print("Eden parked ",car.position,". Disembarked ",game.player.position,
			". Grounded ",game.player.is_on_floor(),". Waterworks ",seen_works)
	var need := "--works" in OS.get_cmdline_user_args()
	var ok: bool = game.player.is_on_floor() and game.hp>0 and contacts.is_empty() and (seen_works or not need)
	if not ok or not car.enter_vehicle():
		printerr("Could not step out and return to the cab")
		quit(1)
		return
	depart()
	ok = await drive()
	if trace:
		trace.close()
	quit(0 if ok else 1)


func point(local: Vector3, label: String, deck: bool) -> void:
	local.y = (world.relief.deck(local.x,local.z) if deck else world.relief.grade(local.x,local.z))+.18
	route.append(local+world.position)
	labels.append(label)


func approach() -> void:
	var lane = world.get_node("sw")
	var path: PackedVector3Array = lane.samples
	var end := path.size()-2
	while path[end].distance_to(path[-1])<8.6:
		end-=1
	var forward := Vector3.ZERO
	var start := 16
	if "--short" in OS.get_cmdline_user_args():
		while path[start].distance_to(path[-1])>455.:
			start+=1
	first_sample = start
	for i in range(start,end+1):
		forward = (path[i+1]-path[i-1]).slide(Vector3.UP).normalized()
		point(path[i]+forward.cross(Vector3.UP)*2.12,"sw",true)
	turns.append(route.size()-1)
	var radius := 7.45
	var side := forward.cross(Vector3.UP)
	var centre: Vector3 = route[-1]-world.position+side*radius
	for i in range(1,25):
		var angle := PI*i/24.
		point(centre+radius*(sin(angle)*forward-cos(angle)*side),"forecourt",false)
	var finish: Vector3 = route[-1]-world.position
	for i in range(1,6):
		point(finish-forward*float(i),"parking",false)


func depart() -> void:
	route.clear()
	turns.clear()
	labels.clear()
	visited.clear()
	var lane = world.get_node("sw")
	var path: PackedVector3Array = lane.samples
	var distance := 0.
	for i in range(path.size()-2,first_sample-1,-1):
		distance += (path[i]-path[i+1]).slide(Vector3.UP).length()
		if distance<13.:
			continue
		var outward := (path[i-1]-path[i+1]).slide(Vector3.UP).normalized()
		var merge := lerpf(-17.02,2.12,smoothstep(14.,52.,distance))
		var paved := absf(merge)<4.7
		point(path[i]+outward.cross(Vector3.UP)*merge,"return" if paved else "exit",paved)


func lane_speed(at: Vector3, limit: float) -> float:
	# Take the surveyed service road at cruising speed. Slow to manoeuvre
	# only on the last bend into the apron, then accelerate after rejoining.
	var d := Vector2(at.x,at.z).distance_to(wanted.Eden)
	return minf(limit,lerpf(5.3,18.,smoothstep(23.,80.,d)))


func streamed(pos: Vector3) -> bool:
	if Vector2(pos.x,pos.z).distance_to(wanted.Eden)>145.:
		return true
	if "--bare" in OS.get_cmdline_user_args():
		if world.sectors.loaded.has("eden") and not get_first_node_in_group("eden_canopy"):
			visited.Eden = true
			return true
		return false
	var grove = get_first_node_in_group("eden_canopy")
	if not grove or not grove.ready_to_visit or grove.trunks.swapped!=10:
		printerr("Missed the canopy on approach at ",pos)
		return false
	var dam = get_first_node_in_group("eden_works")
	if dam and dam.finished:
		seen_works = true
	visited.Eden = true
	return true
