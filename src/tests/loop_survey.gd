extends "res://tests/reach_audit.gd"
# Can the truck pass every one of Pilar's poles?
const Sites := preload("res://story/sites.gd")


func press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func top(x: float, z: float) -> float:
	var hit: Dictionary = game.ray(Vector3(x,40,z),Vector3(x,-5,z),[game.player.get_rid(),game.car.get_rid()])
	return hit.position.y if hit else -99.0


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for i in 20:
		await physics_frame
	game.player.position = Vector3(45,.3,55)
	game.corridor.refresh(game.player.position)
	for i in 240:
		await physics_frame
	for z in range(60,92,2):
		var line := "LOOP top z=%3d " % z
		for x in range(14,64,2):
			line += "%5.1f" % top(x,z)
		print(line)
	survey()
	var gates := []
	for p in Sites.POLES:
		gates.append(Vector3(p[0],top(p[0],p[1]),p[1]))
	for i in gates.size():
		var best := INF
		var where := Vector3.ZERO
		for dz in range(-24,25):
			for dx in range(-24,25):
				var c := cell(Vector2(gates[i].x+dx*.5,gates[i].z+dz*.5))
				if not wide.is_in_boundsv(c) or wide.is_point_solid(c):
					continue
				var at := Vector3(gates[i].x+dx*.5,high[c],gates[i].z+dz*.5)
				if at.distance_to(gates[i])<best:
					best = at.distance_to(gates[i])
					where = at
		print("LOOP pole %d at %s, closest flat place for the truck %.1f m away at %s, needs under %.1f" % [i+1,gates[i],best,where,RoadRun.REACH])
	# And by driving at the second pole flat out from several sides.
	var car = game.car
	game.player.position = car.position+Vector3(2,0,0)
	for from in [Vector3(10,0,62),Vector3(22,0,66),Vector3(30,0,64),Vector3(34,0,60),Vector3(40,0,64),Vector3(26,0,72)]:
		var gate: Vector3 = gates[1]
		var way: Vector3 = (gate-from)*Vector3(1,0,1)
		car.global_transform = Transform3D(Basis(Vector3.UP,atan2(way.x,way.z)),from+Vector3.UP*.3)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		if not car.driving:
			car.enter_vehicle()
		for i in 30:
			await physics_frame
		var best := INF
		var where := Vector3.ZERO
		press(KEY_W,true)
		press(KEY_SHIFT,true)
		for i in 60*12:
			var to: Vector3 = gate-car.position
			var off := angle_difference(car.global_rotation.y,atan2(to.x,to.z))
			press(KEY_A,off>.06)
			press(KEY_D,off<-.06)
			await physics_frame
			if car.position.distance_to(gate)<best:
				best = car.position.distance_to(gate)
				where = car.position
		for code in [KEY_W,KEY_SHIFT,KEY_A,KEY_D]:
			press(code,false)
		print("LOOP drive from %s: driving %s, closest %.1f m at %s, hull %d" % [from,car.driving,best,where,car.hp])
	quit()
