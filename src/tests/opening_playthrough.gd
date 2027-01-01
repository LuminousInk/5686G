extends SceneTree
# Plays the first quarter hour the way a new player would, from the title to the lead after the 6:40.
# It only follows what the screen offers: the objective marker, the prompt under the sights and the replies on the page.
# Real key and mouse events, human reading and walking speed. Never sets a flag, an item or a position.
# Run with LONESTAR_FRONT=1 and its own user folder. PLAY_CHOICE picks the power decision by a word in the reply.
const READ := 15.0 # Characters a second.
const LIMIT := 900.0
var game
var beta
var clock := 0.0
var beats := []
var seen := {}
var looked := Vector3.INF
var last_change := 0.0
var last_text := ""
var last_say := ""
var last_note := ""
var stills := {}
var shots := 0
var failed := ""
var saves := 0
var lowest := 100
var heard := ""
var choice := OS.get_environment("PLAY_CHOICE") if OS.get_environment("PLAY_CHOICE") else "Clinic first"


func _initialize() -> void:
	play.call_deferred()


func play() -> void:
	change_scene_to_file("res://beta/start.tscn")
	await scene_changed
	beta = current_scene
	await process_frame
	await camera("title")
	await pick("new")
	for i in 20000:
		if is_instance_valid(beta.game) and beta.game.news.reading() and not beta.menu.loading:
			break
		await process_frame
	game = beta.game
	if not is_instance_valid(game) or not game.news.reading():
		return finish("no opening pages")
	physics_frame.connect(watch)
	while clock<LIMIT and failed.is_empty() and not over():
		await turn()
	if failed.is_empty() and not over():
		failed = "ran out of time at "+game.story.quests["act1_timetable"].stage
	finish(failed)


# Down the title page to a row, as a player would. Starting over an old save asks once more.
func pick(id: String) -> void:
	var page = beta.menu.front_page
	for i in 6:
		if page.rows()[page.at][1]==id:
			break
		await press(KEY_S)
	await press(KEY_ENTER)
	if page.sure:
		await press(KEY_ENTER)


func over() -> bool:
	return game.story.at("act1_timetable","trail") and not game.conversation.active


# One thing at a time, whatever the screen is asking for.
func turn() -> void:
	if game.news.reading():
		await camera("page%d" % game.news.page)
		await wait(.6+String(game.news.pages[game.news.page].text).length()/READ)
		await press(KEY_ENTER)
	elif game.hp<=0:
		# Once is allowed when the run is about dying; then the same fight again, with everything kept.
		if OS.get_environment("PLAY_DIE").is_empty() or seen.has("died"):
			failed = "died at "+last_text
			return
		await wait(3.0)
		await camera("dead")
		await press(KEY_ENTER)
		await wait(.5)
		seen.died = true
		if game.hp<=0 or paused:
			failed = "no way back from dying"
		note("BACK UP")
	elif game.plots.desk.screen:
		await camera("plot")
		await wait(2.5)
		if game.plots.sites[game.plots.desk.at].building:
			await wait(1.5)
			await press(KEY_ESCAPE)
		else:
			await press(KEY_ENTER)
	elif game.conversation.active:
		await talk()
	elif game.modal:
		await wait(.5+game.modal.length()/READ)
		await press(KEY_ESCAPE)
	elif game.yard.defense.active:
		await fight()
	else:
		await follow()


func talk() -> void:
	var text: String = game.modal
	if text.length()<4:
		await wait(.05)
		return
	await camera("talk_"+game.conversation.who+str(game.story.order.size()))
	var body := text.get_slice("\n\n",1)
	heard += body
	await wait(.3+body.length()/READ)
	var lines: Array = Array(text.split("\n")).filter(func(line): return line.length()>5 and line[0].is_valid_int() and line.substr(1,4)=="    ")
	var pick := 0
	for i in lines.size():
		for want in [choice,"Ring it","Settlers","Randy check No. 6","The report says","off a dead raider","ask at the depot"]:
			if want in lines[i] and pick==0:
				pick = i+1
	# Nothing new to say: leave.
	if pick==0 and lines.size()>1:
		pick = lines.size()
		var known := "%s|%s" % [game.conversation.who,body]
		seen[known] = int(seen.get(known,0))+1
		if seen[known]>3:
			failed = "talking in circles with "+game.conversation.who
	await press(KEY_1+maxi(0,pick-1))


func follow() -> void:
	# A wire in the hand is put down by a load, as it should be.
	if not seen.has("saved "+last_text) and game.yard.grid.selected==Vector3.INF and OS.get_environment("PLAY_SHOTS").is_empty():
		seen["saved "+last_text] = true
		await saving()
		return
	var goals: Array = game.story.goals()
	if goals.is_empty():
		await wait(.5)
		if clock-last_change>25:
			failed = "nowhere to go at "+game.story.quests["act1_timetable"].stage
		return
	var goal: Vector3 = goals[0]
	if "locker beside me" in heard and not game.looted.has("locker"):
		goal = game.get_parent().get_node("SupplyLocker").global_position
	var before := progress()
	# A wall can stand between us and a marker two steps away. Then go round to it.
	await walk(goal,.9 if looked.is_equal_approx(goal) else 2.0)
	if progress()!=before or busy():
		return
	# Look about for the thing the marker is on, as anybody would.
	for high in [0.0,-.5,-1.0,.5,-1.5]:
		for side in [0.0,.35,-.35]:
			face(goal+Vector3(side,high,0))
			await physics_frame
			await physics_frame
			var prompt := String(game.focus())
			if prompt and not prompt.begins_with("Drive"):
				await camera("use_"+prompt.left(14).validate_filename())
				await wait(.5)
				await press(KEY_E)
				await wait(.3)
				return
	looked = goal
	await wait(1.0)
	if clock-last_change>45:
		probe(goal)
		failed = "stuck by the marker for "+last_text


# Out and back in at every new objective: the same story, the same yard and the same next step.
func saving() -> void:
	var was := [game.story.snapshot(),game.bag.stock.duplicate(),game.yard.grid.snapshot(),game.story.active_guidance(),game.plots.snapshot(),game.looted.keys()]
	await press(KEY_F5)
	if game.message!="Saved":
		failed = "could not save at "+last_text
		return
	await press(KEY_F9)
	await wait(.2)
	var now := [game.story.snapshot(),game.bag.stock.duplicate(),game.yard.grid.snapshot(),game.story.active_guidance(),game.plots.snapshot(),game.looted.keys()]
	saves += 1
	for i in was.size():
		if JSON.stringify(was[i])!=JSON.stringify(now[i]):
			failed = "save changed part %d at %s: %s / %s" % [i,last_text,was[i],now[i]]


func busy() -> bool:
	return game.yard.defense.active or game.conversation.active or game.news.reading() or not game.modal.is_empty()


func progress() -> String:
	return "%d %d %s %s" % [game.story.order.size(),game.story.marks.size(),game.yard.grid.selected,str(game.story.goals())]


func fight() -> void:
	if not seen.has("died") and OS.get_environment("PLAY_DIE")==game.director.label:
		await wait(.5)
		return
	if game.rounds==0:
		await camera("empty")
		await press(KEY_R)
		await wait(1.0)
		return
	var eye: Vector3 = game.player.camera.global_position
	var foe: CharacterBody3D
	var near := 60.0
	for body in game.yard.defense.attackers:
		if not is_instance_valid(body) or not game.targets.has(body) or not body.visible:
			continue
		var middle: Vector3 = body.get_child(0).global_position
		if game.ray(eye,middle,[game.player.get_rid()]).get("collider")==body and eye.distance_to(middle)<near:
			near = eye.distance_to(middle)
			foe = body
	if not foe:
		await wait(.25)
		# Nobody in sight: go where the marks on the compass point.
		stills.idle = float(stills.get("idle",0))+.25
		if stills.idle>8 and game.yard.defense.attackers.size():
			var far = game.yard.defense.attackers[0]
			if is_instance_valid(far):
				await walk(far.global_position,14,90)
			stills.idle = 4.0
		return
	stills.idle = 0.0
	face(foe.get_child(0).global_position)
	await wait(.55)
	if near<16:
		await camera("fight_"+game.director.label)
	if not is_instance_valid(foe) or not game.targets.has(foe):
		return
	# Two in five go wide.
	face(foe.get_child(0).global_position+Vector3.UP*(1.6 if (shots*7)%5<2 else 0.0))
	await physics_frame
	var held: int = game.rounds
	await click()
	shots += int(game.rounds<held)


# On foot along the ground, jumping whatever is low enough to jump.
func walk(goal: Vector3, stop := 2.0, ticks := 1200) -> void:
	var from: Vector3 = game.player.global_position
	var nav: RID = game.get_world_3d().navigation_map
	var flat := Vector2(from.x-goal.x,from.z-goal.z)
	if flat.length()<=stop:
		return
	var unit := flat.normalized()*stop
	var route := NavigationServer3D.map_get_path(nav,from,Vector3(goal.x+unit.x,0,goal.z+unit.y),true,2)
	if route.size()<2:
		route = PackedVector3Array([from,goal])
	hold(KEY_W,true)
	var step := 1
	var stuck := 0
	var was := from
	for tick in ticks:
		var here: Vector3 = game.player.global_position
		if Vector2(here.x-goal.x,here.z-goal.z).length()<=stop or busy() or step>=route.size():
			break
		var way := Vector2(route[step].x-here.x,route[step].z-here.z)
		if way.length()<.6:
			step += 1
			continue
		face(Vector3(route[step].x,game.player.camera.global_position.y,route[step].z))
		await physics_frame
		stuck = stuck+1 if here.distance_to(was)<.01 else 0
		was = here
		if stuck==20:
			await press(KEY_SPACE)
		if stuck>90:
			note("STUCK at %v going to %v" % [here,goal])
			break
	hold(KEY_W,false)
	for i in 3:
		await physics_frame


func face(point: Vector3) -> void:
	var way: Vector3 = point-game.player.camera.global_position
	game.player.rotation.y = atan2(-way.x,-way.z)
	game.player.camera.rotation.x = atan2(way.y,Vector2(way.x,way.z).length())


# Everything that reaches the screen, with the minute it did.
func watch() -> void:
	clock += 1.0/60
	var stage: String = game.story.quests["act1_timetable"].stage
	var now: Dictionary = game.story.active_guidance()
	var text := String(now.get("objective",""))
	if text!=last_text:
		last_text = text
		note("OBJECTIVE  %s  [%s]" % [text,stage])
	if game.news.said and game.news.said.text!=last_say:
		last_say = game.news.said.text
		note("SAID  %s: %s" % [game.news.said.who,last_say])
	if game.ttl and game.message!=last_note:
		last_note = game.message
		note("NOTICE  "+last_note)
	if game.yard.defense.active!=stills.get("raid",false):
		stills.raid = game.yard.defense.active
		note("RAID %s %s hp %d  lowest %d" % ["begins" if stills.raid else "ends",game.director.label,game.hp,lowest])
	# The clinic can heal the player as the raid closes, so what the fight cost is the lowest point in it.
	lowest = mini(lowest,game.hp) if game.yard.defense.active else game.hp
	if shots==1 and not seen.has("shot"):
		seen.shot = clock
		note("FIRST SHOT")


func note(text: String) -> void:
	if clock-last_change>25:
		beats.append("%s  ---- %d quiet seconds" % [stamp(last_change),clock-last_change])
		print(beats[-1])
	last_change = clock
	beats.append("%s  %s" % [stamp(clock),text])
	print(beats[-1])


func stamp(at: float) -> String:
	return "%02d:%04.1f" % [int(at/60),fmod(at,60)]


func wait(seconds: float) -> void:
	for i in maxi(1,roundi(seconds*60)):
		if paused:
			if stills.has("shot_title") and i>30:
				break
			await process_frame
		else:
			await physics_frame


func press(key: Key) -> void:
	hold(key,true)
	await process_frame
	if paused:
		await process_frame
	else:
		await physics_frame
	hold(key,false)
	await process_frame


func hold(key: Key, on: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = on
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func click() -> void:
	for on in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = on
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await physics_frame


# Pictures, only when a folder for them is named and there is a renderer.
func camera(id: String) -> void:
	var folder := OS.get_environment("PLAY_SHOTS")
	if folder.is_empty() or stills.has("shot_"+id):
		return
	stills["shot_"+id] = true
	RenderingServer.render_loop_enabled = true
	for i in 16:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [folder,stills.size(),id])
	# Between pictures nothing is drawn, to save time; travelling needs a drawn frame, so not before the yard is up.
	RenderingServer.render_loop_enabled = not is_instance_valid(game)


func finish(why: String) -> void:
	print("OPENING PLAYTHROUGH %s  %s  shots %d  saves %d%s" % ["HELD" if why else "PASSED",stamp(clock),shots,saves,"  "+why if why else ""])
	if is_instance_valid(beta) and why.is_empty():
		await beta.shutdown()
	else:
		quit(1 if why else 0)


# Why the marker cannot be used: where we stand, and what each look meets.
func probe(goal: Vector3) -> void:
	var at: Vector3 = game.player.global_position
	print("PROBE player %v goal %v flat %.2f eye %v" % [at,goal,Vector2(at.x-goal.x,at.z-goal.z).length(),game.player.camera.global_position])
	var nav: RID = game.get_world_3d().navigation_map
	print("PROBE nav nearest to goal %v; path %s" % [NavigationServer3D.map_get_closest_point(nav,goal),NavigationServer3D.map_get_path(nav,at,Vector3(goal.x,0,goal.z),true,2)])
	for body in game.plots.bodies:
		if is_instance_valid(body):
			for shape in body.find_children("*","CollisionShape3D",true,false):
				print("PROBE plot %s shape %s at %v off=%s %s" % [body.get_meta("plot","-"),shape.name,shape.global_position,shape.disabled,shape.shape])
			break
	var eye: Vector3 = game.player.camera.global_position
	for high in [0.0,-.5,-1.0,-1.5,-2.0]:
		for side in [-1.0,0.0,1.0]:
			var to: Vector3 = goal+Vector3(side,high,0)
			var hit: Dictionary = game.ray(eye,eye+eye.direction_to(to)*8,[game.player.get_rid()])
			var who = hit.get("collider")
			print("PROBE look high %.1f side %.1f meets %s at %.2f m plot=%s" % [high,side,str(who.get_path()) if who else "nothing",eye.distance_to(hit.position) if who else -1.,who.get_meta("plot","-") if who else "-"])
	# Which standing spots round the sign can use it at all.
	var post: Vector3 = goal-Vector3.UP
	var good := []
	for turn in 24:
		for far in [1.2,1.8,2.4,3.0]:
			var spot: Vector3 = post+Vector3(cos(turn*TAU/24),0,sin(turn*TAU/24))*far
			spot.y = eye.y
			var hit: Dictionary = game.ray(spot,spot+spot.direction_to(post)*3.5,[game.player.get_rid()])
			if hit and hit.collider.has_meta("plot"):
				good.append("%d/%.1f" % [turn*15,far])
	print("PROBE usable spots (bearing/distance): ",good)
