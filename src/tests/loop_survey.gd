extends "res://tests/reach_audit.gd"
# Is Pilar's loop open to the truck, and how long is it by the clearest way?
const Sites := preload("res://story/sites.gd")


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
	survey()
	for z in range(0,91,1):
		var line := "LOOP z=%3d " % z
		for x in range(-14,111):
			var c := cell(Vector2(x,z))
			var mark := "#" if wide.is_point_solid(c) else "."
			for i in Sites.POLES.size():
				if Sites.POLES[i][0]==x and Sites.POLES[i][1]==z:
					mark = str(i+1)
			line += mark
		print(line)
	var total := 0.0
	for i in Sites.POLES.size():
		var b := Vector2(Sites.POLES[i][0],Sites.POLES[i][1])
		print("LOOP pole %d solid=%s" % [i+1,wide.is_point_solid(cell(b))])
		if i==0:
			continue
		var a := Vector2(Sites.POLES[i-1][0],Sites.POLES[i-1][1])
		var path := wide.get_point_path(nearest_free(wide,cell(a)),nearest_free(wide,cell(b)))
		var far := 0.0
		for k in range(1,path.size()):
			far += path[k].distance_to(path[k-1])
		total += far
		var hits := {}
		for k in 200:
			var p := a.lerp(b,k/200.0)
			if wide.is_point_solid(cell(p)):
				var q := query(1.15,2.3)
				q.transform.origin = Vector3(p.x,high[cell(p)]+1.55,p.y)
				for h in game.get_world_3d().direct_space_state.intersect_shape(q,4):
					hits[str(h.collider.get_path()).right(50)] = p.round()
		print("LOOP leg %d to %d straight=%.0f way round=%.0f blocked by %s" % [i,i+1,a.distance_to(b),far,hits])
	print("LOOP total %.0f m in 90 s" % total)
	quit()
