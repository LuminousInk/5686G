extends Node

# Explicit standalone sandbox. No gameplay input, quest progression or save actions.
const ROADS := [0,1,5,6,7,8]
const START := Vector3(-331.,0.,1689.)
const LIFT := 1.35
var game
var world
var car
var eye := Camera3D.new()
var flying := false
var settle := 0
var atlas := {}
var stops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://ui/debug_stops.json"))
var arrival := Vector2.INF
var area := ""
var window
var axes := Vector2.ZERO
var rise := 0.
var brake := false
var boost := false
var weather := "auto"
var parked := false
var last_stream := Vector3.INF
var action := ""
var tilt := Vector2.ZERO
var announced := false
var tour := preload("res://ui/range_tour.gd").new()


func prepare(session) -> void:
	game = session
	world = game.corridor
	car = game.car
	game.invincible = true
	# No boss battle runs in free roam. Keep the placed commander on his post.
	if world.sectors.instantiated.is_connected(game.story.retire_proxy):
		world.sectors.instantiated.disconnect(game.story.retire_proxy)
	for node: Node in [game,game.story,game.player,game.yard,world,game.armory,game.shell]:
		node.set_physics_process(false)
		node.set_process_input(false)
		node.set_process_unhandled_input(false)
	game.hud.hide()
	game.armory.set_process(false)
	game.armory.view.hide()
	game.player.hide()
	game.player.collision_layer = 0
	game.player.collision_mask = 0
	game.shell.hide()
	process_priority = 20
	process_physics_priority = -10
	get_tree().paused = false
	eye.name = "SurveyCamera"
	eye.near = .08
	eye.far = 5000.
	eye.set_cull_mask_value(9,false)
	add_child(eye)
	eye.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	atlas["sunset"] = ["Sunset Service · I-35",START.x,START.z]
	for entry: Dictionary in world.plan.sectors:
		atlas[entry.id] = [entry.title,entry.xz[0],entry.xz[1]]
		if entry.id=="capitol":
			atlas.merge(stops.posts)
	if OS.has_feature("web"):
		window = JavaScriptBridge.get_interface("window")
		window.loneAtlas(JSON.stringify(atlas))
	var requested := ""
	for flag: String in OS.get_cmdline_user_args():
		if flag.begins_with("--stop="):
			requested = flag.trim_prefix("--stop=")
	if "--visit" in OS.get_cmdline_user_args():
		tour.play(self,requested if requested else "mission",true)
	elif "--tour" in OS.get_cmdline_user_args():
		tour.play(self,requested if requested else "sunset")
	elif atlas.has(requested):
		if "--fly" in OS.get_cmdline_user_args():
			take_off()
		jump(requested)
	else:
		park(START,Vector3.FORWARD)
	if DisplayServer.get_name()!="headless":
		game.get_parent().garden.apply_quality(false)


func _input(event: InputEvent) -> void:
	if window:
		return
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		tilt += event.relative
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F: action = "mode"
			KEY_C: action = "camera"
			KEY_T: action = "tour"
			KEY_R: action = "reset"
			KEY_P: action = "pause"
			KEY_M: action = "sound"
			KEY_HOME: action = "jump:sunset"
			KEY_PAGEUP,KEY_PAGEDOWN:
				var keys := atlas.keys()
				var index := keys.find(area)+(1 if event.physical_keycode==KEY_PAGEDOWN else -1)
				action = "jump:"+str(keys[posmod(index,keys.size())])


func key(code: Key,other := KEY_NONE) -> float:
	return float(Input.is_physical_key_pressed(code) or (other!=KEY_NONE and Input.is_physical_key_pressed(other)))


func grade(point: Vector3) -> float:
	var local: Vector3 = point-world.position
	return world.relief.grade(local.x,local.z)


func controls() -> void:
	if not window:
		axes = Vector2(key(KEY_A,KEY_LEFT)-key(KEY_D,KEY_RIGHT),key(KEY_W,KEY_UP)-key(KEY_S,KEY_DOWN))
		rise = key(KEY_E)-key(KEY_Q)
		brake = key(KEY_SPACE)>0.
		boost = key(KEY_SHIFT)>0.
		return
	var p: Vector3 = eye.global_position if flying else car.global_position
	var value := p.y-grade(p) if flying else absf(car.feel.pace())*2.23694
	var yaw := wrapf(-rad_to_deg(eye.rotation.y),0.,360.)
	var raw: String = window.loneControl(flying,p.x,p.z,value,yaw,area,settle==0,car.hood,parked,tour.active)
	if raw.is_empty():
		return
	var state: Array = JSON.parse_string(raw)
	axes = Vector2(state[0],state[1])
	rise = state[2]
	brake = state[3]
	boost = state[4]
	tilt += Vector2(state[5],state[6])
	if not str(state[7]).is_empty():
		action = state[7]


func navigate() -> void:
	if action=="pause":
		parked = not parked
		if not flying:
			car.freeze = parked or settle>0
		axes = Vector2.ZERO
		tilt = Vector2.ZERO
		action = ""
		return
	if parked:
		tilt = Vector2.ZERO
		action = ""
		return
	if not axes.is_zero_approx() or not tilt.is_zero_approx() or not is_zero_approx(rise) or brake:
		tour.active = false
	if action.begins_with("visit:"):
		tour.play(self,action.trim_prefix("visit:"),true)
	elif action=="tour" or action.begins_with("tour:"):
		tour.play(self,area if action=="tour" else action.trim_prefix("tour:"))
	elif action=="sound":
		AudioServer.set_bus_mute(0,not AudioServer.is_bus_mute(0))
	elif action.begins_with("sky:"):
		weather = action.trim_prefix("sky:")
	elif action.begins_with("jump:"):
		jump(action.trim_prefix("jump:"))
	elif action=="mode" and not flying:
		take_off()
	elif action=="mode" and arrival.is_finite() and stops.gates.has(area):
		# Let a passenger take the wheel at the entrance visible from the shot.
		flying = false
		jump(area)
	elif action=="reset" or action=="mode":
		park(eye.position if flying else car.position,-eye.basis.z)
	elif action=="camera" and not flying:
		car.hood = not car.hood
		car.feel.gaze = Vector2.ZERO
	if flying:
		eye.rotation.y -= tilt.x*.0038
		eye.rotation.x = clampf(eye.rotation.x-tilt.y*.0038,-1.53,1.53)
	else:
		car.look(tilt*.0038)
	tilt = Vector2.ZERO
	action = ""


func take_off() -> void:
	car.drive(Vector2.ZERO,true)
	car.driving = false
	car.freeze = true
	flying = true
	eye.position.y += 4.
	eye.fov = 68.
	eye.rotation = Vector3(-.23,eye.rotation.y,0.)
	settle = 0


func jump(id: String) -> void:
	if not atlas.has(id):
		return
	tour.active = false
	eye.fov = 68.
	var point := Vector3(atlas[id][1],0.,atlas[id][2])
	if flying:
		# Both endpoints follow their own terrain height, even over ravines.
		var pose: Array = stops.arrivals.get(id,[point.x+47.,51.,point.z+93.,point.x,4.,point.z])
		var start := Vector3(pose[0],pose[1],pose[2])
		point = Vector3(pose[3],pose[4],pose[5])
		start.y += grade(start)
		point.y += grade(point)
		eye.position = start
		eye.look_at(point)
		stream(start,true)
	elif stops.gates.has(id):
		var gate: Array = stops.gates[id]
		var spot := Vector3(gate[0],0.,gate[1])
		var v := spot.direction_to(Vector3(gate[2],0.,gate[3]))
		spot.y = grade(spot)+1.05
		if id=="waco_bridge":
			spot = world.roads[0].drape(spot-world.position)+world.position+Vector3.UP*.86
		spawn_at(spot,v)
	else:
		park(point,Vector3.FORWARD)
	area = id
	arrival = Vector2(last_stream.x,last_stream.z)


func park(point: Vector3,facing: Vector3) -> void:
	# Recover on pavement. The nearest railway and depot driveway are excluded.
	var origin: Vector3 = (point-world.position)*Vector3(1,0,1)
	var road
	var offset := 0.
	var best := INF
	for index: int in ROADS:
		var path: Curve3D = world.roads[index].curve
		var d := clampf(path.get_closest_offset(origin),21.,path.get_baked_length()-21.)
		var distance := origin.distance_squared_to(path.sample_baked(d))
		if distance<best:
			road = world.roads[index]
			best = distance
			offset = d
	var curve: Curve3D = road.curve
	var v := curve.sample_baked(offset-1.).direction_to(curve.sample_baked(offset+1.))
	if (v.dot(facing)<0. and offset>70.) or offset>curve.get_baked_length()-70.:
		v = -v
	var road_point := curve.sample_baked(offset)+v.cross(Vector3.UP)*minf(road.half*.43,2.87)
	var spot: Vector3 = road.drape(road_point)+world.position+Vector3.UP*.86
	spawn_at(spot,v)


func spawn_at(spot: Vector3,v: Vector3) -> void:
	tour.active = false
	arrival = Vector2.INF
	car.freeze = true
	car.driving = true
	flying = false
	car.drive(Vector2.ZERO,true)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.steering = 0.
	car.global_transform = Transform3D(Basis.looking_at(v,Vector3.UP,true),spot)
	car.reset_physics_interpolation()
	settle = 6
	car.feel.start()
	chase()
	stream(spot,true)


func stream(at: Vector3,warp := false) -> void:
	game.player.position = at
	eye.make_current()
	if warp or last_stream.distance_squared_to(at)>16.:
		last_stream = at
		world.refresh(at,true)
		var current := Vector2(at.x,at.z)
		# Do not jump back to the neighboring sector while cycling stops.
		if arrival.distance_squared_to(current)>=33.*33.:
			arrival = Vector2.INF
			var best := INF
			for id: String in atlas:
				var p := Vector2(atlas[id][1],atlas[id][2])
				var d := p.distance_squared_to(current)
				if d<best:
					best = d
					area = id
	if warp:
		world.director.update(at,4.,true)
		world.terrain.set_camera(eye)
		world.terrain.set_clipmap_target(eye)
		world.terrain.snap()
		eye.reset_physics_interpolation()


func fly(dt: float) -> void:
	if tour.advance(self,dt):
		return
	eye.fov = move_toward(eye.fov,68.,dt*28.)
	var move := -eye.basis.z*axes.y-eye.basis.x*axes.x+Vector3.UP*rise
	var p := eye.position+move.limit_length()*(154. if boost else (6. if brake else 33.))*dt
	var half := float(world.plan.width)*.5
	p.x = clampf(p.x,world.position.x-half+8.,world.position.x+half-8.)
	p.z = clampf(p.z,world.position.z-world.plan.length-168.,world.position.z+374.)
	p.y = clampf(p.y,grade(p)+LIFT,850.)
	eye.position = p


func chase() -> void:
	var rig: Node3D = car.cameras[int(car.hood)]
	eye.global_transform = rig.global_transform
	eye.fov = rig.fov


func _physics_process(dt: float) -> void:
	navigate()
	if parked:
		return
	if flying:
		fly(dt)
	elif settle:
		settle -= 1
		if not settle:
			car.freeze = false
			car.sleeping = false
	elif car.position.y<grade(car.position)-3.:
		park(car.position,-eye.basis.z)
	else:
		car.hp = car.max_hull()
		car.drive(axes,brake)
	var at: Vector3 = eye.position if flying else car.position
	stream(at)
	if weather!="auto":
		world.director.clock = 400. if weather=="dust" else 2.
	world.director.update(at,dt,true)
	world.population.advance(dt,at,true)
	world.encounters.elapsed += dt
	for route: String in world.encounters.RUNS:
		world.encounters.patrol(route,at)


func _process(delta: float) -> void:
	tour.prepare(self,delta)
	if not flying and not parked:
		chase()
	if not eye.current:
		eye.make_current()
	controls()
	if not announced and not settle:
		announced = true
		print("Lone Star • Drive and flight ready at ",area)
