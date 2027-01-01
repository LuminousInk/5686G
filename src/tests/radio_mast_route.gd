extends "res://tests/reach_audit.gd"
# Hollis's crystal by ordinary play: walk from where the game starts you to the mast, look at it, press E.
# The story is set to the step before by its own transitions. The player is never moved by the test.
# LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 godot --headless --path src --fixed-fps 60 -s res://tests/radio_mast_route.gd
const Legacy := preload("res://gameplay/yard_layout_legacy.gd")


func run() -> void:
	var zone = load("res://main.tscn").instantiate()
	root.add_child(zone)
	game = zone.get_node("Game")
	await wait(60)
	# Title, then the morning paper, each put away with Enter.
	for i in 12:
		if not paused and game.modal.is_empty() and not game.news.reading() and (not game.front or game.front.state.is_empty()):
			break
		await tap(KEY_ENTER)
		await wait(30)
	game.bag.exchange({"circuitry":4})
	report(game.story.apply("air_accept") and game.story.apply("air_parts"),"Hollis hands over the crystal","")
	await wait(10)
	var mast: StaticBody3D = game.fixtures.here.get("radio_mast")
	report(is_instance_valid(mast),"the mast is up","")
	if not is_instance_valid(mast):
		finish()
		return
	var row: Dictionary = game.fixtures.rows.filter(func(r): return r.id=="radio_mast")[0]
	# The newer yard keeps its own place for the mast, whatever else is missing.
	var layout: String = game.plots.plan.yard_layout
	game.plots.plan.yard_layout = Legacy.DRESSED
	var modern: StaticBody3D = game.fixtures.raise(row)
	report(modern.position.is_equal_approx(Vector3(row.at[0],row.at[1],row.at[2])),"the newer layout keeps the authored mast",str(modern.position))
	modern.free()
	game.plots.plan.yard_layout = layout
	await wait(2)

	survey()
	# Keep to flat ground, and round anybody standing about.
	for c: Vector2i in high:
		if absf(high[c])>.25 and absf(LO.x+c.x*STEP)<60 and absf(LO.y+c.y*STEP)<60:
			grid.set_point_solid(c)
	for body in game.people.here.values():
		if is_instance_valid(body) and body.visible:
			var mid := cell(Vector2(body.global_position.x,body.global_position.z))
			for dz in range(-1,2):
				for dx in range(-1,2):
					if grid.is_in_boundsv(mid+Vector2i(dx,dz)):
						grid.set_point_solid(mid+Vector2i(dx,dz))
	var center: Vector3 = mast.find_children("*","CollisionShape3D",true,false)[0].global_position
	var from := nearest_free(grid,cell(Vector2(game.player.position.x,game.player.position.z)))
	var spot := stand(flood(grid,from),mast,center)
	report(spot.x>=0,"somewhere to stand with the mast in view","")
	if spot.x<0:
		finish()
		return
	var began: Vector3 = game.player.position
	report(await walk(from,spot),"walk there on foot","from %s to %s" % [began,game.player.position])
	var eye: Camera3D = game.player.camera
	var way := center-eye.global_position
	game.player.rotation.y = atan2(-way.x,-way.z)
	eye.rotation.x = atan2(way.y,Vector2(way.x,way.z).length())
	await wait(3)
	report(game.aim(3.5)==mast,"the crosshair is on the mast itself",str(game.aim(3.5)))
	report("Fit the crystal" in game.focus(),"the prompt is the mast's own",game.focus())
	await tap(KEY_E)
	await wait(10)
	report(game.story.has("mast_live") and game.story.at("side_dead_air","choose"),"pressing E fits the crystal",game.story.quests["side_dead_air"].stage)
	finish()


func finish() -> void:
	print("RESULT passed=%d failed=%d" % [good,bad])
	quit(int(bad>0))


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	press(code,true)
	await wait(2)
	press(code,false)


# The closest reachable cell that sees the mast within arm's length.
func stand(seen: Dictionary, body: Node3D, center: Vector3) -> Vector2i:
	var best := Vector2i(-1,-1)
	var least := 2.9
	for n: Vector2i in seen:
		var p := LO+Vector2(n)*STEP
		var eye := Vector3(p.x,high[n]+1.65,p.y)
		var far := eye.distance_to(center)
		if far<least and game.ray(eye,eye+eye.direction_to(center)*3.5,[game.player.get_rid()]).get("collider")==body:
			least = far
			best = n
	return best


func walk(from: Vector2i, to: Vector2i) -> bool:
	var p = game.player
	press(KEY_W,true)
	for q: Vector2 in grid.get_point_path(from,to):
		var t := 0
		while Vector2(q.x-p.position.x,q.y-p.position.z).length()>.3:
			p.rotation.y = atan2(-(q.x-p.position.x),-(q.y-p.position.z))
			await physics_frame
			t += 1
			if t%80==0:
				# In somebody's way: step aside, as a player would.
				var side: Key = KEY_A if t%160 else KEY_D
				press(side,true)
				await wait(20)
				press(side,false)
			if t>400:
				press(KEY_W,false)
				var met := []
				for n in p.get_slide_collision_count():
					met.append(str(p.get_slide_collision(n).get_collider().name))
				print("blocked at ",p.position," by ",met)
				return false
	press(KEY_W,false)
	await wait(20)
	return true
