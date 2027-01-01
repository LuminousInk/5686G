extends "res://tests/reach_audit.gd"
# Walk the real player body to the mast and drive the real truck out of the front, along the audited cells.


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	for i in 60:
		await physics_frame
	survey()
	print("WALK step ",FPSController.HOME_STEP)
	for z in range(12,24):
		var line := "WALK z=%4.1f " % (z*1.0)
		for half in 2:
			line = "WALK z=%4.1f " % (z+half*.5)
			for x in range(-20,13):
				var c := cell(Vector2(x*.5,z+half*.5))
				line += "  ##" if grid.is_point_solid(c) else "%4d" % roundi(high[c]*100)
			print(line)
	print("WALK truck grid")
	for z in range(0,110):
		var line := "WALK z=%5.1f " % (z*.5)
		for x in range(-30,61):
			line += "#" if wide.is_point_solid(cell(Vector2(x*.5,z*.5))) else "."
		print(line)
	var starts := [Vector2(-1,11),Vector2(3,12),Vector2(0,16),Vector2(-1,20)]
	for from in starts:
		for goal in [Vector2(-6.5,18.5),Vector2(-1.4,20.5)]:
			await walk(from,goal)
	var home := nearest_free(wide,cell(Vector2(game.car.HOME.x,game.car.HOME.z)))
	for goal in [Vector2(0,45),Vector2(10,62)]:
		var path := wide.get_point_path(home,nearest_free(wide,cell(goal)))
		var slim := []
		for i in path.size():
			if i%4==0 or i==path.size()-1:
				slim.append(path[i])
		print("WALK truck path ",slim)
	quit()


func press(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func walk(from: Vector2, goal: Vector2) -> void:
	var p = game.player
	var a := nearest_free(grid,cell(from))
	var b := nearest_free(grid,cell(goal))
	var at := LO+Vector2(a)*STEP
	p.position = Vector3(at.x,high[a]+.1,at.y)
	p.velocity = Vector3.ZERO
	for i in 20:
		await physics_frame
	var path := grid.get_point_path(a,b)
	press(KEY_W,true)
	var stuck := ""
	for q in path:
		var t := 0
		while Vector2(q.x-p.position.x,q.y-p.position.z).length()>.4:
			p.rotation.y = atan2(-(q.x-p.position.x),-(q.y-p.position.z))
			await physics_frame
			t += 1
			if t==50:
				press(KEY_SPACE,true)
			if t==54:
				press(KEY_SPACE,false)
			if t>160:
				var hits := []
				for n in p.get_slide_collision_count():
					var k = p.get_slide_collision(n)
					hits.append("%s n=%s at=%s" % [k.get_collider().name,k.get_normal(),k.get_position()])
				stuck = "stuck at %s for cell %s: %s" % [p.position,q,hits]
				break
		if stuck:
			break
	press(KEY_W,false)
	print("WALK ",from," to ",goal," cells=",path.size()," ended ",p.position," ",stuck)
	for i in 10:
		await physics_frame
