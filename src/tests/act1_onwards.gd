extends "res://tests/campaign_opening.gd"
# Carries on where campaign_opening.gd stops: Temple, the 9:15, the travel stops, Milepost 9 and the 4:10.
# Real key presses, real walking and real shots. Anything the driver had to help along is printed as ASSIST.
# LONESTAR_FIRST_WATCH=0 LONESTAR_FRONT=1 LONESTAR_TOUCH=1 godot --headless --path src --fixed-fps 60 -s res://tests/act1_onwards.gd
const STRIDE := 1.5
var beta
var notes := []
var deaths := 0


func note(text: String) -> void:
	notes.append(text)
	print("PLAY_NOTE ",text)


func step(ok: bool, text: String) -> bool:
	print("PLAY_PASS " if ok else "PLAY_FAIL ",text)
	return ok


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func run() -> void:
	seed(int(OS.get_environment("PLAY_SEED")) if OS.get_environment("PLAY_SEED") else 5)
	if change_scene_to_file("res://beta/start.tscn")!=OK:
		quit(2)
		return
	await scene_changed
	beta = current_scene
	await process_frame
	await keycode(KEY_ENTER)
	for i in 18000:
		if is_instance_valid(beta.game) and beta.game.news.reading() and not beta.menu.loading:
			break
		await process_frame
	var game = beta.game
	if not step(is_instance_valid(game) and game.news.reading(),"a new story opens on its first page"):
		quit(2)
		return
	for i in 12:
		if not game.news.reading():
			break
		await ticks(40)
		await keycode(KEY_ENTER)
	arrival = game.player.global_position
	await ticks(60)
	for go_no in 4:
		if game.story.at("act1_timetable","meet"):
			break
		await go(game,game.story.locate("gate"),9.0,"the gate")
		for i in 240:
			if game.yard.defense.active:
				break
			await physics_frame
		if await battle(game,func(): return game.story.at("act1_timetable","meet"),3600)=="died":
			if not await die_and_retry(game,"in the first fight"):
				break
	if not step(game.story.at("act1_timetable","meet"),"the first fight is won"):
		quit(2)
		return
	if not await journey(game) or not await next_raid_and_lead(game):
		print("PLAY_SUMMARY stopped early")
		quit(2)
		return
	await ticks(30)
	await beta.shutdown()


# The older driver fires from one spot and gives up after 25 seconds.
func completion_input(game, _limit: int) -> bool:
	for go_no in 3:
		if await battle(game,func(): return game.story.at("act1_timetable","waybill"),5400)!="died":
			break
		if not await die_and_retry(game,"in the 6:40"):
			return false
		await keycode(KEY_V)
		await ticks(60)
	return game.story.at("act1_timetable","waybill")


# From the quartermaster to the ring of the first bell.
func journey(game) -> bool:
	if not step(await talk(game,"ticket",["Settlers.","Randy check No. 6"]),"take the first job"):
		return false
	var randy = game.corridor.sectors.loaded.boneyard.get_node_or_null("mr_handy_randy_00")
	for n in 2:
		if not await use(game,randy,"Randy"):
			return step(false,"repair Randy")
	await use(game,randy,"Randy")
	if not step(game.story.has("randy_diagnosed"),"Randy is repaired and has looked at No. 6"):
		return false
	if not step(await talk(game,"ticket",["The report says","Clinic first"]),"report to the quartermaster"):
		return false
	if not step(await use(game,game.plots.bodies[0],"the Plot 1 sign",2.2),"use the Plot 1 sign"):
		return false
	for tries in 3:
		if game.plots.sites[0].building:
			break
		await keycode(KEY_ENTER)
		await ticks(4)
	await keycode(KEY_ESCAPE)
	if not step(game.story.at("act1_timetable","first_bell"),"the first building brings the bell"):
		return false
	await kept(game,"the yard, before the 6:40")
	return step(await talk(game,"deacon",["Ring it. I'm ready."]),"tell Deacon to ring it")


func next_raid_and_lead(game) -> bool:
	if not await super(game):
		return false
	print("PLAY_START after the Dealer's lead")
	var chapters := [temple,second_bell,tour,north,last_call]
	for chapter in chapters:
		print("PLAY_CHAPTER ",chapter.get_method()," stage=",game.story.quests["act1_timetable"].stage," hp=",game.hp," ammo=",game.rounds,"+",game.bag.count(game.weapon.ammo_id))
		if not await chapter.call(game):
			step(false,"chapter stopped: "+chapter.get_method())
			break
	print("PLAY_SUMMARY deaths=",deaths," notes=",notes.size())
	for line in notes:
		print("PLAY_SUMMARY_NOTE ",line)
	return true


# ---- getting about

# A walkable map of whatever is loaded between two points, felt out the way the field fights do it.
func chart(game, a: Vector3, b: Vector3, margin := 28.0) -> PackedVector3Array:
	if maxf(absf(a.x),absf(a.z))<90 and maxf(absf(b.x),absf(b.z))<90:
		# The yard keeps its own map of open ground, the one raiders use.
		return NavigationServer3D.map_get_path(game.get_world_3d().navigation_map,a,Vector3(b.x,0,b.z),true,2)
	var lo := Vector2(minf(a.x,b.x)-margin,minf(a.z,b.z)-margin)
	var hi := Vector2(maxf(a.x,b.x)+margin,maxf(a.z,b.z)+margin)
	var nx := ceili((hi.x-lo.x)/STRIDE)+1
	var nz := ceili((hi.y-lo.y)/STRIDE)+1
	var high := PackedFloat32Array()
	for z in nz:
		for x in nx:
			var px := lo.x+x*STRIDE
			var pz := lo.y+z*STRIDE
			var plan := 0.0 if absf(px)<90 and absf(pz)<90 else float(game.town.streets.height(px,pz))
			var hit: Dictionary = game.ray(Vector3(px,plan+1.2,pz),Vector3(px,plan-3,pz),[game.player.get_rid(),game.car.get_rid()])
			high.append(hit.position.y if hit and not hit.collider is CharacterBody3D else plan)
	var faces := PackedVector3Array()
	var at := func(x: int, z: int) -> Vector3: return Vector3(lo.x+x*STRIDE,high[z*nx+x],lo.y+z*STRIDE)
	for z in nz-1:
		for x in nx-1:
			faces.append_array([at.call(x,z),at.call(x+1,z),at.call(x,z+1),at.call(x+1,z),at.call(x+1,z+1),at.call(x,z+1)])
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_height = 1.75
	mesh.agent_radius = .5
	mesh.agent_max_climb = .25
	mesh.filter_baking_aabb = AABB(Vector3(lo.x,-60,lo.y),Vector3(hi.x-lo.x,120,hi.y-lo.y))
	var source := NavigationMeshSourceGeometryData3D.new()
	source.add_faces(faces,Transform3D.IDENTITY)
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(hi.x-lo.x,60,hi.y-lo.y)
	query.shape = box
	query.transform.origin = Vector3((lo.x+hi.x)*.5,(a.y+b.y)*.5,(lo.y+hi.y)*.5)
	var seen := {}
	for hit in game.get_world_3d().direct_space_state.intersect_shape(query,4096):
		var body: Object = hit.collider
		if body is StaticBody3D and not seen.has(body) and not ("Pavement" in String(body.name) or body.name==&"Streets"):
			seen[body] = true
			var part := NavigationMeshSourceGeometryData3D.new()
			NavigationServer3D.parse_source_geometry_data(mesh,part,body)
			source.merge(part)
	NavigationServer3D.bake_from_source_geometry_data(mesh,source)
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map,mesh.cell_size)
	NavigationServer3D.map_set_cell_height(map,mesh.cell_height)
	NavigationServer3D.map_set_active(map,true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region,map)
	NavigationServer3D.region_set_navigation_mesh(region,mesh)
	for i in 4:
		await physics_frame
	var path := NavigationServer3D.map_get_path(map,a,b,true)
	NavigationServer3D.free_rid(region)
	NavigationServer3D.free_rid(map)
	return path


func hold(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


# Walks there on the W key. Long walks go in legs, because the land streams in as you go.
func go(game, goal: Vector3, stop: float, name := "") -> bool:
	for leg in 14:
		var from: Vector3 = game.player.global_position
		var gap := Vector2(goal.x-from.x,goal.z-from.z)
		if gap.length()<=stop:
			return true
		var aim := goal
		if maxf(absf(from.x),absf(from.z))<88 and maxf(absf(goal.x),absf(goal.z))>=90:
			# Leave by the east road first.
			aim = Vector3(86,0,35) if goal.x>90 else Vector3(clampf(goal.x,-80,80),0,clampf(goal.z,-86,86))
			if Vector2(from.x-aim.x,from.z-aim.z).length()<3:
				aim = goal
		if aim==goal and gap.length()>110:
			aim = Vector3(from.x+gap.normalized().x*95,from.y,from.z+gap.normalized().y*95)
		var route := await chart(game,from,aim)
		if route.size()<2:
			note("no way to %s from %s" % [name,from])
			return false
		var last := route[-1]
		if aim==goal and Vector2(last.x-goal.x,last.z-goal.z).length()>stop+.6:
			note("%s is walled off: nearest walkable point is %.1f m away at %s" % [name,Vector2(last.x-goal.x,last.z-goal.z).length(),last])
		if not await follow(game,route,goal,stop,name):
			return false
		if aim==goal:
			break
	var end: Vector3 = game.player.global_position
	return Vector2(end.x-goal.x,end.z-goal.z).length()<=stop+1.0


func follow(game, route: PackedVector3Array, goal: Vector3, stop: float, name: String) -> bool:
	var p = game.player
	hold(KEY_W,true)
	var ok := true
	var stuck := 0
	for i in range(1,route.size()):
		var best := INF
		var still := 0
		for t in 2400:
			var q := route[i]
			var d := Vector2(q.x-p.global_position.x,q.z-p.global_position.z)
			if d.length()<.55 or Vector2(goal.x-p.global_position.x,goal.z-p.global_position.z).length()<=stop:
				break
			if game.hp<=0:
				hold(KEY_W,false)
				note("died on the way to "+name)
				return false
			p.rotation.y = atan2(-d.x,-d.y)
			p.camera.rotation.x = 0
			if d.length()<best-.05:
				best = d.length()
				still = 0
			else:
				still += 1
			if still==70:
				# A player who bumps into something hops and steps aside.
				stuck += 1
				var hit := "nothing"
				for n in p.get_slide_collision_count():
					hit = str(p.get_slide_collision(n).get_collider().get_path()).right(70)
				print("PLAY_BUMP to ",name," at ",p.global_position," against ",hit)
				hold(KEY_W,false)
				var side: Key = KEY_A if stuck%2 else KEY_D
				hold(side,true)
				await keycode(KEY_SPACE)
				await ticks(28)
				hold(side,false)
				hold(KEY_W,true)
				best = INF
				still = 0
				if stuck>9:
					note("stuck on the way to %s at %s against %s" % [name,p.global_position,hit])
					ok = false
					break
			await physics_frame
		if not ok or Vector2(goal.x-p.global_position.x,goal.z-p.global_position.z).length()<=stop:
			break
	hold(KEY_W,false)
	await ticks(6)
	return ok


func middle(body: Node3D) -> Vector3:
	var shapes := body.find_children("*","CollisionShape3D",true,false)
	return shapes[0].global_position if not shapes.is_empty() else body.global_position+Vector3.UP


# A spot on open ground from which the thing is in plain sight, nearest first.
func stand(game, body: Node3D, near: float) -> Vector3:
	var center := middle(body)
	var from: Vector3 = game.player.global_position
	var best := INF
	var found := Vector3.INF
	for far in [near,near+.6,maxf(1.1,near-.5)]:
		for i in 16:
			var way := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16)
			var spot: Vector3 = Vector3(center.x,from.y,center.z)+way*far
			var floor_hit: Dictionary = game.ray(Vector3(spot.x,center.y+.6,spot.z),Vector3(spot.x,center.y-4,spot.z),[game.player.get_rid()])
			if floor_hit.is_empty():
				continue
			var eye: Vector3 = floor_hit.position+Vector3.UP*1.65
			if game.ray(eye,eye+eye.direction_to(center)*3.5,[game.player.get_rid()]).get("collider")!=body:
				continue
			var cost := from.distance_to(spot)
			if cost<best:
				var inside := maxf(absf(from.x),absf(from.z))<90 and maxf(absf(spot.x),absf(spot.z))<90
				if inside:
					var way_there := NavigationServer3D.map_get_path(game.get_world_3d().navigation_map,from,Vector3(spot.x,0,spot.z),true,2)
					if way_there.size()<2 or Vector2(way_there[-1].x-spot.x,way_there[-1].z-spot.z).length()>.4:
						continue
				best = cost
				found = spot
	return found


# Walk up to a person or a thing and press E on it.
func use(game, body: Node3D, name: String, near := 1.9) -> bool:
	if not is_instance_valid(body):
		note(name+" is not there")
		return false
	if middle(body).distance_to(game.player.global_position)>60 and not await go(game,middle(body),8.0,name):
		return false
	for tries in 4:
		var spot := stand(game,body,near)
		if spot==Vector3.INF:
			if not await go(game,middle(body),near+2,name):
				return false
		elif not await go(game,spot,.35,name):
			return false
		if not is_instance_valid(body):
			break
		face(game,middle(body))
		await ticks(2)
		if game.aim(3.5)==body:
			print("PLAY_USE ",name," prompt=",game.focus())
			await keycode(KEY_E)
			return true
		near = maxf(1.1,near-.25)
	note("%s cannot be picked from %s: aim=%s" % [name,game.player.global_position,game.aim(3.5)])
	return false


func talk(game, id: String, lines: Array) -> bool:
	if not await use(game,game.people.find(id),id):
		return false
	if not game.conversation.active:
		note(id+" would not talk: "+game.message)
		return false
	for words in lines:
		if not await choose_words(game,words):
			note("could not say '%s' to %s" % [words,id])
			await shut(game)
			return false
	await shut(game)
	return true


func shut(game) -> void:
	await finish_talk(game)
	for i in 4:
		if not game.modal:
			break
		await keycode(KEY_ESCAPE)
	await ticks(4)


# ---- saves

func kept(game, where: String) -> bool:
	# Notices and trailing stages can settle for a moment after a step.
	await ticks(30)
	var p: Vector3 = game.player.global_position
	var stock: Dictionary = game.bag.stock.duplicate(true)
	var story: Dictionary = game.story.snapshot()
	var hp: int = game.hp
	await keycode(KEY_F5)
	if game.message!="Saved":
		return step(false,"save at %s: %s" % [where,game.message])
	# Walk off and spoil the view, then come back to it.
	hold(KEY_S,true)
	await ticks(50)
	hold(KEY_S,false)
	await keycode(KEY_F9)
	if game.message!="Loaded":
		return step(false,"load at %s: %s" % [where,game.message])
	await ticks(90)
	var q: Vector3 = game.player.global_position
	var drift := q.distance_to(p)
	var ok: bool = game.story.snapshot()==story and game.bag.stock==stock and game.hp==hp
	if drift>.6 or not game.player.is_on_floor():
		note("after loading at %s the player is %.2f m from the save, on floor %s" % [where,drift,game.player.is_on_floor()])
		ok = false
	return step(ok,"save, walk off and load at "+where)


# ---- fights

func nearest_target(game) -> Node3D:
	var eye: Vector3 = game.player.camera.global_position
	var best := INF
	var found: Node3D = null
	for body in game.targets:
		if not is_instance_valid(body) or not body.visible or body==game.dummy or body.is_queued_for_deletion():
			continue
		var center := middle(body)
		var far := eye.distance_to(center)
		if far<best and far<60 and game.ray(eye,center,[game.player.get_rid()]).get("collider")==body:
			best = far
			found = body
	return found


# Stand, aim and fire with the mouse button, reload on R and eat on H. Says how it ended.
func battle(game, over: Callable, limit: int, give_ground := true) -> String:
	var shots := 0
	var idle := 0
	for i in limit:
		if over.call():
			hold(KEY_S,false)
			print("PLAY_BATTLE won shots=",shots," hp=",game.hp," ammo=",game.rounds,"+",game.bag.count(game.weapon.ammo_id)," ticks=",i)
			return "won"
		if game.hp<=0:
			hold(KEY_S,false)
			print("PLAY_BATTLE died shots=",shots," ticks=",i)
			return "died"
		if game.hp<45 and game.bag.count("food")>0 and i%60==0:
			await keycode(KEY_H)
		if game.rounds==0 and game.seat==0:
			if game.bag.count(game.weapon.ammo_id)>0:
				await keycode(KEY_R)
			else:
				for n in 5:
					if GunShelf.next(game)>=0:
						await keycode(KEY_1+GunShelf.next(game))
						break
		var body := nearest_target(game)
		if body:
			idle = 0
			face(game,middle(body))
			if give_ground:
				hold(KEY_S,game.player.global_position.distance_to(body.global_position)<7)
			if game.delay==0 and game.seat==0 and game.rounds>0:
				await physics_frame
				var before: int = game.rounds
				for down in [true,false]:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = down
					root.push_input(e)
				shots += before-game.rounds
		else:
			idle += 1
			hold(KEY_S,false)
			# Look for the ones who hang back, as a player would.
			if idle%360==0:
				for other in game.targets:
					if is_instance_valid(other) and other!=game.dummy and other.global_position.distance_to(game.player.global_position)<90:
						await go(game,other.global_position,9,"a straggler")
						break
		await physics_frame
	hold(KEY_S,false)
	for body in game.targets:
		if is_instance_valid(body) and body!=game.dummy:
			print("PLAY_LEFT ",body.get_meta("enemy","")," hp=",body.get_meta("hp",0)," at ",body.global_position," visible=",body.visible," player=",game.player.global_position)
	return "timeout"


# Down, the death page, and Enter for another go.
func die_and_retry(game, where: String) -> bool:
	deaths += 1
	var stage: String = game.story.quests["act1_timetable"].stage
	for i in 240:
		if game.front.state=="dead":
			break
		await physics_frame
		await process_frame
	if not step(game.front.state=="dead","death page after dying "+where):
		return false
	await keycode(KEY_ENTER)
	await ticks(4)
	var ok: bool = game.front.state.is_empty() and game.hp==game.progress.max_hp() and not paused
	await ticks(240)
	var p: Vector3 = game.player.global_position
	ok = ok and game.player.is_on_floor() and Vector2(p.x,p.z).length()<48 and absf(p.y)<1
	ok = ok and game.story.quests["act1_timetable"].stage==stage
	if not ok:
		note("after dying %s: hp=%d at %s on floor=%s stage=%s paused=%s state='%s'" % [where,game.hp,p,game.player.is_on_floor(),game.story.quests["act1_timetable"].stage,paused,game.front.state])
	return step(ok,"try again after dying "+where+", back in the yard at "+str(p))


# A raid by the bell, with as many goes as it takes.
func raid(game, id: String, tries: int, limit: int) -> bool:
	for go_no in tries:
		if not game.yard.defense.active:
			await keycode(KEY_V)
			for i in 90:
				if game.yard.defense.active:
					break
				await physics_frame
		if not step(game.yard.defense.active and game.director.label==id,"%s starts, try %d" % [id,go_no+1]):
			note("%s did not start: %s" % [id,game.message])
			return false
		var end := await battle(game,func(): return game.story.has(id) or not game.yard.defense.active and game.hp>0,limit)
		if end=="won":
			return step(game.story.has(id),id+" is won and counted")
		if end=="died":
			if not await die_and_retry(game,"in "+id):
				return false
			continue
		note("%s was still going after %d seconds, %d left" % [id,limit/60,game.yard.defense.attackers.size()])
		break
	print("PLAY_ASSIST finishing ",id)
	if not game.yard.defense.active:
		await keycode(KEY_V)
	for i in 3600:
		game.hp = game.progress.max_hp()
		for body in game.yard.defense.attackers.duplicate():
			if is_instance_valid(body) and game.targets.has(body):
				game.hurt(body,9999)
		await physics_frame
		if game.story.has(id):
			break
	return step(game.story.has(id),id+" is counted once it is won (assisted)")


# ---- chapters

func temple(game) -> bool:
	# The prompt the HUD follows, and the walk into town.
	print("PLAY_GOALS ",game.story.goals())
	if not step(await go(game,Vector3(112.6,0,23.0),1.6,"the freight depot ledger"),"walk from the yard to the Temple depot"):
		return false
	var ledger = game.fixtures.here.get("depot_ledger")
	if not step(await use(game,ledger,"the depot ledger",1.7),"read the depot ledger"):
		return false
	step(not game.modal.is_empty(),"the ledger opens a page")
	await shut(game)
	if not step(game.story.at("act1_brazos_rumors","teel"),"the ledger names Amos Teel"):
		return false
	if not await kept(game,"Temple, in the middle of the Dealer's job"):
		pass
	if not step(await talk(game,"teel",["Star-shaped","Where is she","take this back"]),"talk to Amos Teel at the bus station"):
		return false
	if not step(game.story.at("act1_brazos_rumors","weigh"),"his story sends you back to the Dealer"):
		return false
	# Killed in town, far from the turntable.
	game.damage(9999)
	if not await die_and_retry(game,"in Temple"):
		return false
	if not step(game.story.at("act1_brazos_rumors","weigh") and game.story.has("teel_told"),"what Teel said survives dying"):
		return false
	if not step(await talk(game,"dealer",["selling our watch list","Put it on the board"]),"bring the name back to the Dealer"):
		return false
	return step(game.story.at("act1_timetable","second_bell"),"the 9:15 is next")


func second_bell(game) -> bool:
	# First go: stand there and lose on purpose, then load nothing and ring again.
	if not step(await go(game,Vector3(0,0,8),1.5,"the middle of the yard"),"walk to the yard"):
		return false
	await keycode(KEY_V)
	await ticks(90)
	if step(game.yard.defense.active and game.director.label=="raid_915","the bell brings the 9:15"):
		for i in 7200:
			if game.hp<=0:
				break
			await physics_frame
		if game.hp>0:
			note("two minutes standing still in the 9:15 and nobody killed the player; hp=%d left=%d" % [game.hp,game.yard.defense.attackers.size()])
			game.damage(9999)
		if not await die_and_retry(game,"standing still in the 9:15"):
			return false
		step(not game.yard.defense.active and game.yard.defense.attackers.is_empty(),"the lost raid is cleared away")
		var left := 0
		for body in game.targets:
			left += int(is_instance_valid(body) and body!=game.dummy)
		if left:
			note("%d enemies are still about after trying again" % left)
	if not await raid(game,"raid_915",3,9000):
		return false
	step(game.story.at("act1_timetable","scout"),"Jo's errand is next")
	await ticks(60)
	if not step(await talk(game,"jo",["What did you see","I'll read it"]),"talk to Jo Baca"):
		return false
	var page = game.fixtures.here.get("outbound_register")
	if not is_instance_valid(page):
		game.fixtures.refresh()
		page = game.fixtures.here.get("outbound_register")
	if not step(await use(game,page,"the outbound register",1.6),"read the register on the gate"):
		return false
	await shut(game)
	return step(game.story.at("act1_ranch_scout","road"),"the road north opens") and await kept(game,"the yard, before the road north")


# Every stop on the travel desk and home again, in the middle of the story.
func tour(game) -> bool:
	var stage: String = game.story.quests["act1_ranch_scout"].stage
	for index in [1,2,3,4,5,0]:
		var name: String = beta.IDS[index] if index else "the Boneyard"
		await keycode(KEY_F1)
		if not step(beta.menu.opened,"F1 opens the travel desk for "+name):
			return false
		beta.request_destination(index)
		for i in 60000:
			if not beta.menu.loading and not beta.menu.opened:
				break
			await process_frame
		if not step(not beta.menu.loading and not beta.menu.opened and beta.current==index,"travel to %s (%s)" % [name,game.message]):
			note("travel to %s ended with '%s' / '%s'" % [name,game.message,beta.menu.hint])
			return false
		await ticks(120)
		var p: Vector3 = game.player.global_position
		step(game.player.is_on_floor(),"on solid ground at %s %s" % [name,p])
		step(game.story.quests["act1_ranch_scout"].stage==stage,"the story is where it was at "+name)
		print("PLAY_GUIDE ",name," ",game.story.active_guidance().get("objective",""))
		# Can the player actually walk away from the landing?
		var moved := 0.0
		for turn in 4:
			game.player.rotation.y = turn*PI*.5
			var from: Vector3 = game.player.global_position
			hold(KEY_W,true)
			await ticks(70)
			hold(KEY_W,false)
			await ticks(4)
			moved = maxf(moved,from.distance_to(game.player.global_position))
		if not step(moved>2.0,"room to walk at %s (%.1f m)" % [name,moved]):
			note("boxed in on arrival at "+name)
		if index in [2,5]:
			await kept(game,name)
		if index==5:
			game.damage(9999)
			if not await die_and_retry(game,"in Dallas"):
				return false
			step(game.corridor.sectors.loaded.has("boneyard"),"the Boneyard is loaded after coming home that way")
	return true


# Up I-35 on the travelled lane with the wheel, then the camp on foot.
func north(game) -> bool:
	var car = game.car
	if not step(await use(game,car,"the truck",2.4),"walk to the truck and press E"):
		return false
	await ticks(10)
	if not step(car.driving,"E gets in"):
		return false
	# The ramp out of the yard has its own tests. Start on the interstate.
	var lane = game.corridor.roads[0]
	var origin: Vector3 = game.corridor.position
	var first: Vector3 = origin+lane.at_north(-origin_north(game,-330))
	car.position = first+Vector3.UP*.8
	var ahead: Vector3 = origin+lane.at_north(-origin_north(game,-345))
	car.rotation = Vector3(0,atan2(ahead.x-first.x,ahead.z-first.z),0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await ticks(60)
	print("PLAY_DRIVE from ",car.position," hull=",car.hp)
	var seen := ""
	for i in 60*150:
		var z: float = car.position.z
		if z<-1120 or not car.driving or game.hp<=0 or car.hp<=0:
			break
		var target: Vector3 = origin+lane.at_north(-origin_north(game,z-22))
		var way: Vector3 = target-car.position
		var heading := atan2(way.x,way.z)
		var off := angle_difference(car.global_rotation.y,heading)
		hold(KEY_A,off>.05)
		hold(KEY_D,off<-.05)
		hold(KEY_W,car.pace()<16)
		hold(KEY_S,false)
		if i%600==0:
			var now := "z=%.0f pace=%.1f hull=%d left=%s" % [z,car.pace(),car.hp,str(game.director.sites.live.keys())]
			if now!=seen:
				print("PLAY_DRIVE ",now)
			seen = now
		await physics_frame
	for code in [KEY_A,KEY_D,KEY_W]:
		hold(code,false)
	if not step(car.driving and car.position.z<=-1115,"drive I-35 to Milepost 9, hull %d at %s" % [car.hp,car.position]):
		note("the drive north ended at %s, hull %d, driving %s, message '%s'" % [car.position,car.hp,car.driving,game.message])
		car.position = origin+lane.at_north(-origin_north(game,-1120))+Vector3.UP*.8
		print("PLAY_ASSIST moving the truck to Milepost 9")
	hold(KEY_S,true)
	for i in 400:
		await physics_frame
		if car.pace()<.5:
			break
	hold(KEY_S,false)
	hold(KEY_SPACE,true)
	await ticks(60)
	hold(KEY_SPACE,false)
	step(game.story.at("act1_ranch_scout","camp"),"arriving counts: "+game.story.quests["act1_ranch_scout"].stage)
	if car.driving:
		await keycode(KEY_E)
		await ticks(20)
	if not step(not car.driving,"E gets out at Milepost 9"):
		note("could not get out at Milepost 9: "+game.message)
		car.exit_vehicle()
	await kept(game,"Milepost 9, before the camp fight")
	for go_no in 3:
		if game.story.has("camp_quiet"):
			break
		await go(game,Sites.CAMP+Vector3(8,0,24),3.0,"the camp")
		var end := await battle(game,func(): return game.story.has("camp_quiet"),7200)
		if end=="won":
			break
		if end=="timeout":
			note("the camp fight was not over after two minutes")
			break
		if not await die_and_retry(game,"at Milepost 9"):
			return false
		step(game.story.at("act1_ranch_scout","camp"),"the camp is still to be cleared after dying there")
		game.player.position = Sites.CAMP+Vector3(20,2,60)
		print("PLAY_ASSIST walked back up to the camp")
		await ticks(180)
	if not game.story.has("camp_quiet"):
		print("PLAY_ASSIST clearing the camp")
		for i in 3600:
			game.hp = game.progress.max_hp()
			for body in game.targets.duplicate():
				if is_instance_valid(body) and body!=game.dummy:
					game.hurt(body,9999)
			await physics_frame
			if game.story.has("camp_quiet"):
				break
	if not step(game.story.has("camp_quiet"),"the camp is quiet"):
		return false
	game.fixtures.refresh()
	if not step(await use(game,game.fixtures.here.get("camp_pen"),"the pen",1.8),"open the pen"):
		return false
	await shut(game)
	if not step(game.story.at("act1_ranch_scout","report"),"the prisoners are out"):
		return false
	await kept(game,"Milepost 9, with the prisoners out")
	# Home by the desk.
	await keycode(KEY_F1)
	beta.request_destination(0)
	for i in 60000:
		if not beta.menu.loading and not beta.menu.opened:
			break
		await process_frame
	await ticks(180)
	step(game.story.has("convoy_home"),"the gang walks home once you leave")
	return step(Vector2(game.player.global_position.x,game.player.global_position.z).length()<48,"home by the travel desk")


func origin_north(game, z: float) -> float:
	# Roads count metres north from the south end; the yard sits at the origin.
	return z-game.corridor.position.z


func last_call(game) -> bool:
	if not step(await talk(game,"jo",["Ten of ours","Palo Pinto first"]),"tell Jo"):
		return false
	if not step(game.story.at("act1_timetable","last_call"),"the 4:10 is next"):
		return false
	if not step(await talk(game,"ticket",["About the tanker","We don't give him a drop"]),"settle the tanker with the quartermaster"):
		return false
	if not step(game.story.at("act1_timetable","hold"),"the plan is to hold"):
		return false
	await kept(game,"the yard, before the 4:10")
	await go(game,Vector3(0,0,8),1.5,"the middle of the yard")
	if not await raid(game,"raid_410",3,12000):
		# The act closes on its own event, a few seconds after the last one falls.
		pass
	for i in 1200:
		if game.news.reading():
			break
		await physics_frame
	step(game.news.reading(),"the ending pages open")
	for i in 40:
		if not game.news.reading():
			break
		await ticks(40)
		await keycode(KEY_ENTER)
	step(not game.news.reading() and not paused,"the last page gives control back")
	step(game.story.has("act1_complete"),"act one is complete: "+game.story.quests["act1_timetable"].stage)
	return await kept(game,"the yard, after act one")
