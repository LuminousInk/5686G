extends SceneTree

# Each independent walk starts at surveyed ground outside the stop. No
# position, velocity or collision edits are permitted once walking begins.
var game
var world
var actor
var ticks := 0
var walked := 0.
var report: FileAccess


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var base: String = get_script().resource_path.get_base_dir()
	var file := OS.get_environment("NORTH_WALKS")
	if file.is_empty():
		file = base.path_join("walks.json")
	var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var trace := OS.get_environment("NORTH_TRACE")
	if not trace.is_empty():
		report = FileAccess.open(trace,FileAccess.WRITE)
		report.store_line("site,tick,x,north,height")
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	for i in 12:
		await physics_frame
	game = scene.get_node("Game")
	world = game.corridor
	actor = game.player
	for node in actor.get_children():
		if node.get_script()==preload("res://gameplay/player_input.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var failed := []
	var passed := 0
	for id: String in paths:
		if not OS.get_cmdline_user_args().is_empty() and not id in OS.get_cmdline_user_args():
			continue
		var path: Dictionary = paths[id]
		if not await enter(id,path.points[0],path.part):
			printerr("FAIL approach ",id)
			failed.append(id)
			continue
		var start := walked
		for j in range(1,path.points.size()):
			var goal := target(path.points[j])
			if not await travel(id,goal):
				printerr("FAIL ",id," point ",j," at ",local_point()," goal ",path.points[j]," ",contacts())
				failed.append(id)
				break
		if id not in failed:
			print("PASS ",id," ",snappedf(walked-start,.1)," m, return ",local_point())
			passed+=1
	if report:
		report.close()
	print("Walks ",passed," failures ",failed," distance ",snappedf(walked,.1)," m over ",ticks," ticks")
	quit(0 if failed.is_empty() and passed>0 else 1)


func local_point() -> Vector3:
	return (actor.position-world.position)*Vector3(1.,1.,-1.)


func target(p: Array) -> Vector2:
	return Vector2(p[0]+world.position.x,-p[1]+world.position.z)


func contacts() -> Array:
	var hits := []
	for i in actor.get_slide_collision_count():
		var contact: KinematicCollision3D = actor.get_slide_collision(i)
		var body := contact.get_collider()
		if body:
			hits.append([body.get_meta("placement_id",String(body.name)),contact.get_normal()])
	return hits


func enter(id: String, p: Array, placed: String) -> bool:
	var xy := target(p)
	actor.move(Vector2.ZERO)
	actor.velocity = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	actor.position = Vector3(xy.x,world.relief.grade(p[0],-p[1])+.45,xy.y)
	world.refresh(actor.position)
	var start: Vector3 = actor.position
	for tick in 1200:
		await physics_frame
		if tick<28 or not actor.is_on_floor():
			continue
		for piece in get_nodes_in_group("north_placements"):
			if piece.get_meta("placement_id")==placed and not piece.is_queued_for_deletion():
				print("Start ",id," ",local_point())
				return actor.position.distance_to(start)<1. and game.hp>0
	printerr("Missing placement or floor ",placed," at ",local_point())
	return false


func travel(id: String, goal: Vector2) -> bool:
	var stuck := 0
	var last := INF
	for i in 4000:
		var p: Vector3 = actor.position
		var delta := goal-Vector2(p.x,p.z)
		var distance := delta.length()
		if distance<.095:
			actor.move(Vector2.ZERO)
			for j in 18:
				await physics_frame
				if actor.is_on_floor():
					return game.hp>0
			return false
		stuck = stuck+1 if distance>last-.002 else 0
		if stuck>38 or game.hp<=0:
			actor.move(Vector2.ZERO)
			return false
		last = distance
		actor.move(delta.normalized())
		if report and ticks%3==0:
			var at := local_point()
			report.store_csv_line([id,str(ticks),str(at.x),str(at.z),str(at.y)])
		await physics_frame
		var step := p.distance_to(actor.position)
		if step>.65:
			return false
		walked+=step
		ticks+=1
	return false
