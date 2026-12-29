extends "../waco_exchange/start.gd"

# Drive the actual junctions on steering and throttle. The route comes from the
# live lane samples. A quick run sets up on I-35; --yard starts in the depot.
var route := PackedVector3Array()
var turns := PackedInt32Array()
var labels := PackedStringArray()
var world
var car
var chalk := false
var contacts := []
var wanted := {}
var visited := {}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	chalk = "--chalk" in args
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
	var yard := "--yard" in args
	var metro := "--metro" in args
	if metro and chalk:
		printerr("Choose either --metro or --chalk")
		quit(1)
		return
	var first = world.get_node("nw")
	var spur = world.get_node("chalk")
	var begin := 8225. if yard else (9560. if metro else 10567.)
	plan(world.get_node("i35"),Vector3.INF if metro else first.samples[0],begin)
	if not metro:
		turns.append(route.size())
		plan(first,spur.samples[0] if chalk else Vector3.INF)
	if chalk:
		turns.append(route.size())
		plan(spur,Vector3.INF)
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://world/north/stops.json"))
	var destination := "i35" if metro else ("chalk" if chalk else "nw")
	for site in data:
		if site.route==destination and not site.id.begins_with("grid_"):
			var item: Array = site.items[0]
			if item[3]>=begin:
				wanted[site.id+"_"+item[0]] = Vector2(item[2],-item[3])
	var csv := OS.get_environment("NORTH_TRACE")
	if not csv.is_empty():
		trace = FileAccess.open(csv,FileAccess.WRITE)
		trace.store_line("tick,lane,x,y,z")
	if yard:
		if not await roundhouse_start():
			printerr("Roundhouse exit failed")
			quit(1)
			return
	elif not cold_start():
		printerr("Vehicle setup failed")
		quit(1)
		return
	observe_contacts()
	var passed := await drive()
	if trace:
		trace.close()
	quit(0 if passed else 1)


func plan(lane, junction: Vector3, begin := -INF) -> void:
	var path: PackedVector3Array = lane.samples
	var end := path.size()-2
	if junction.is_finite():
		for i in path.size():
			if path[i].distance_squared_to(junction)<.2:
				end = i
				break
	else:
		while path[end].distance_to(path[-1])<68.:
			end-=1
	for i in range(1,end):
		var p := path[i]
		if -p.z<begin:
			continue
		var axis := (path[i+1]-path[i-1]).slide(Vector3.UP).normalized()
		var bias := 2.12
		if lane.name==&"i35":
			bias = lerpf(2.12,3.5,smoothstep(12.,90.,p.distance_to(junction)))
		var right := axis.cross(Vector3.UP)
		var at: Vector3 = p+right*bias
		at.y = world.relief.deck(at.x,at.z)+.18
		route.append(at+world.position)
		labels.append(lane.name)


func cold_start() -> bool:
	game.player.position = car.position+Vector3(1.6,-.52,0)
	if not car.enter_vehicle():
		return false
	var delta := route[4]-route[0]
	car.position = route[0]+Vector3.UP*.68
	car.rotation = Vector3(0,atan2(delta.x,delta.z),0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	world.refresh(car.position)
	return true


func observe_contacts() -> void:
	car.body_entered.connect(func(hit): contacts.append(str(hit.get_path())))
	car.crashed.connect(func(force: float, _way: Vector3, body: Node):
		contacts.append("Impact %.2f against %s" % [force,str(body.get_path()) if body else "surface"]))


# Keep roadside attacks visible in the receipt without muting live enemies.
func report_hull(tick: int, previous: int, at: Vector3) -> void:
	var nearby := []
	for enemy in game.targets:
		if not is_instance_valid(enemy):
			continue
		var gap: float = enemy.global_position.distance_to(at)
		if gap<8.:
			var brain = enemy.get_node_or_null("Brain")
			nearby.append([enemy.name,enemy.get_meta("unique_sector",""),gap,brain.cooldown if brain else null])
	print("Hull ",previous," -> ",car.hp," tick ",tick," at ",at," contacts ",contacts," nearby ",nearby)


func drive() -> bool:
	var hull: int = car.hp
	var prev: Vector3 = car.position
	var lane := ""
	var drift := 0.
	var distance := 0.
	var step_peak := 0.
	var nearest := 0
	var closest := INF
	var stalled := 0
	for i in mini(65,route.size()):
		var gap := route[i].distance_to(prev)
		if gap<closest:
			nearest = i
			closest = gap
	for tick in 34000:
		await physics_frame
		var p: Vector3 = car.position
		if hull!=car.hp:
			report_hull(tick,hull,p)
			hull = car.hp
		var delta := p.distance_to(prev)
		var speed: float = car.pace()
		distance+=delta
		step_peak=maxf(step_peak,delta)
		prev = p
		while nearest+1<route.size() and p.distance_squared_to(route[nearest+1])<=p.distance_squared_to(route[nearest]):
			nearest+=1
		if lane!=labels[nearest]:
			lane = labels[nearest]
			print("Entered ",lane," tick ",tick," speed ",speed," position ",p)
		sample_route(lane,p)
		var a := route[maxi(0,nearest-1)]
		var b := route[mini(route.size()-1,nearest+1)]
		var target := Geometry3D.get_closest_point_to_segment(p,a,b)
		var error := (target-p).slide(Vector3.UP).length()
		drift = maxf(drift,error)
		var y_error := absf(p.y-target.y)
		stalled=stalled+1 if absf(speed)<.3 else 0
		if tick%24==0 and not streamed(p):
			return false
		if not car.driving or world.sectors.failed or world.chunks.size()>5 or not world.chunks.has(world.cell):
			printerr("Inactive car or stream gap at ",p)
			return false
		if not contacts.is_empty() or error>3.35 or delta>.85 or y_error>1.95 or stalled>165 or car.hp<=0:
			printerr("Drive stopped ",tick," at ",p," lane ",lane," error ",error," step ",delta,
					" height ",y_error," speed ",speed," hull ",car.hp," collisions ",contacts)
			return false
		if nearest>=route.size()-4:
			car.drive(Vector2.ZERO,true)
			print("Complete ",lane," tick ",tick," m ",distance," max drift ",drift,
					" max step ",step_peak," hull ",car.hp," seen ",visited.keys())
			return visited.size()==wanted.size() and not visited.is_empty()
		var limit := 18.
		for turn in turns:
			var gap := route[turn].distance_to(p)
			if gap<60.:
				limit = minf(limit,lerpf(8.1,18.,smoothstep(16.,60.,gap)))
		limit = lane_speed(p,limit)
		var look := nearest
		while look+1<route.size() and p.distance_to(route[look])<clampf(speed*.77,5.2,15.):
			look+=1
		var heading: Vector3 = car.global_basis.inverse()*(route[look]-p)
		var gain := lerpf(2.5,4.5,clampf(speed/18.,0.,1.))
		var steer := clampf(atan2(heading.x,heading.z)*gain,-1.,1.)
		car.drive(Vector2(steer,clampf((limit-speed)*.25,-.6,.82)))
	printerr("Drive timed out")
	return false


func lane_speed(_at: Vector3, limit: float) -> float:
	return limit


func streamed(pos: Vector3) -> bool:
	var p: Vector3 = pos-world.position
	var at := Vector2(p.x,p.z)
	for key: String in wanted:
		if visited.has(key) or at.distance_to(wanted[key])>125.:
			continue
		for obj in get_nodes_in_group("north_placements"):
			if obj.get_meta("placement_id")==key and not obj.is_queued_for_deletion():
				visited[key] = true
				break
		if not visited.has(key):
			printerr("Missed ",key," near ",at)
			return false
	return true
