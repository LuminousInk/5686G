extends SceneTree

# XDG_DATA_HOME=$(mktemp -d) LONESTAR_FIRST_WATCH=1 LONESTAR_FRONT=1 LONESTAR_INEZ=clinic godot --headless --fixed-fps 60 --path src -s res://tests/first_watch_inez.gd
# Repeat with LONESTAR_INEZ=gate. Only camera steering is scripted directly.
const Talk = preload("res://tests/talker.gd")
var path := OS.get_environment("LONESTAR_INEZ")
var game
var w


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("INEZ ", "PASS " if ok else "FAIL ", label)
	if not ok and is_instance_valid(game):
		print("At ",game.player.global_position," focus=",game.focus()," modal=",game.modal,
			" opening=",w.opening.phase," subtitle=",w.sub.words," note=",w.note.heading)
	return ok


func run() -> void:
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if path not in ["gate","clinic"] or scratch.is_empty() or not ProjectSettings.globalize_path("user://").begins_with(scratch+"/") or FileAccess.file_exists(ConvoyState.SLOT):
		print("INEZ REFUSED: select gate or clinic and a new isolated campaign directory")
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))!=OK:
		quit(2)
		return
	await scene_changed
	await process_frame
	var beta = current_scene
	if not check(is_instance_valid(beta.startup) and beta.startup.title.visible and beta.startup.title.cursor=="new","First Watch title offers New game"):
		quit(1)
		return
	await tap(KEY_ENTER)
	for i in 30000:
		if is_instance_valid(beta.game) and is_instance_valid(beta.game.watch) and not beta.menu.loading:
			break
		await process_frame
	if not is_instance_valid(beta.game) or not is_instance_valid(beta.game.watch):
		print("INEZ FAIL loading First Watch")
		quit(1)
		return
	game = beta.game
	w = game.watch
	if not await handover() or not await night() or not await inquiry():
		quit(1)
		return
	# Let the last line hand the camera back before shutdown pauses the tree.
	for i in 30:
		await process_frame
	print("FIRST_WATCH_INEZ_PASS ",path)
	await beta.shutdown()


func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(code: int) -> void:
	key(code,true)
	await process_frame
	key(code,false)
	await process_frame


func face(point: Vector3) -> void:
	var delta: Vector3 = point-game.player.camera.global_position
	game.player.rotation.y = atan2(-delta.x,-delta.z)
	game.player.camera.rotation.x = atan2(delta.y,Vector2(delta.x,delta.z).length())


func visit(id: String) -> bool:
	var camp: bool = w.camp.usable(id)
	var trail := PackedVector2Array()
	var next := 1
	for tick in 900:
		var actor = game.people.find(id) if not camp else null
		if not camp and not is_instance_valid(actor):
			return check(false,"find "+id)
		var point: Vector3 = w.camp.aim_at(id) if camp else actor.global_position+Vector3.UP
		face(point)
		if (w.field.target()==id if camp else game.aim(3.5)==actor and game.focus().begins_with("Talk to")):
			key(KEY_W,false)
			await physics_frame
			face(point)
			await tap(KEY_E)
			return true
		var here: Vector3 = game.player.global_position
		var waypoint := point
		# Follow the surveyed aisle past Randy at the shed entrance.
		# Outside camp the yard navmesh leads to the moving crew member.
		if (camp and here.z< -7.) or (not camp and here.z< -13.):
			if trail.is_empty():
				trail = w.trail.route(id if camp else "randy")
			while next<trail.size()-1 and trail[next].distance_to(Vector2(here.x,here.z))<.18:
				next += 1
			if next<trail.size():
				waypoint = Vector3(trail[next].x,0,trail[next].y)
		else:
			var nav: RID = game.get_world_3d().navigation_map
			var route := NavigationServer3D.map_get_path(nav,here,w.camp.aim_at("randy") if camp else point,true,2)
			for step in route:
				if (step-here).slide(Vector3.UP).length()>.55:
					waypoint = step
					break
		face(Vector3(waypoint.x,game.player.camera.global_position.y,waypoint.z))
		if tick==0:
			key(KEY_W,true)
		await physics_frame
	key(KEY_W,false)
	return check(false,"reach "+id)


func handover() -> bool:
	if not check(w.opening.phase=="treatment","Doc Vance on entry"):
		return false
	for i in 1700:
		if w.opening.phase=="cot":
			break
		await process_frame
	await tap(KEY_E)
	for i in 180:
		if not w.opening.phase:
			break
		await process_frame
	if not await visit("ticket") or not check(w.opening.phase=="report","Mara at the fire"):
		return false
	var lines := []
	for i in 200:
		if w.creator.visible:
			break
		if w.opening.line not in lines:
			lines.append(w.opening.line)
		if w.sub.answers:
			await tap(KEY_1 if path=="gate" else KEY_2)
		elif w.sub.cue:
			await tap(KEY_E)
		else:
			await process_frame
	if not check(w.creator.visible and "seven" in lines and "rank" in lines and ("track" in lines)==(path=="gate"),"chosen briefing reaches TX-77 registration"):
		return false
	for page in 5:
		if w.creator.page!=page:
			return check(false,"registration page "+str(page))
		await tap(KEY_E)
	for i in 4:
		if w.opening.line=="rest" and not "Inez" in w.sub.words:
			return check(false,"dawn invitation")
		await tap(KEY_E)
	return check(game.story.has("heard_brief") and game.story.has("first_watch") and not w.busy(),"signed and briefed")


func pick(id: String) -> bool:
	var choices: Dictionary = w.note.actions if w.note.visible else w.sub.answers
	var index := choices.keys().find(id)
	if index<0:
		return check(false,"missing "+id+" in "+str(choices))
	await tap(KEY_1+index)
	return true


func lead(id: String, order: bool) -> bool:
	if not await visit(id):
		return false
	var text: Dictionary = w.book.leads[id]
	if w.chat.line=="deputy":
		await tap(KEY_E)
	if w.chat.person!=id or w.sub.words!=text.memory:
		return check(false,id+" memory")
	await tap(KEY_E)
	if w.sub.words!=text.pitch or not id in game.convoy.heard or w.sub.answers.get("ask")!=text.ask:
		return check(false,id+" pitch and question")
	if not await pick("ask") or w.sub.words!=text.answer:
		return check(false,id+" optional answer")
	if order:
		if not await pick("plan") or w.sub.words!=text.route or game.convoy.route!=id:
			return check(false,id+" order")
		await tap(KEY_E)
	elif not await pick("bye"):
		return false
	var heard: Array = game.convoy.heard.duplicate()
	if not await visit(id) or w.sub.words!=text.echo or not await pick("again"):
		return check(false,id+" return conversation")
	if w.sub.words!=text.pitch or not await pick("bye"):
		return check(false,id+" repeat pitch")
	return check(not w.busy() and game.convoy.heard==heard,id+" lead recorded once")


func night() -> bool:
	var route := "ticket" if path=="gate" else "vance"
	if not await lead("ticket",true):
		return false
	if path=="clinic":
		for id in ["nettie","lyle","deacon","pilar","vance"]:
			if not await lead(id,id==route):
				return false
	if not await visit("fire") or not await pick("sleep"):
		return false
	if not check(w.note.origin=="rest" and game.convoy.day==1 and game.convoy.route==route,"fire preview before commitment"):
		return false
	if not await pick("dawn"):
		return false
	var water := 14 if path=="gate" else 24
	return check(game.convoy.day==2 and game.convoy.route==route and w.ledger.count("water")==water,"chosen route and seven rations")


# Match the text of visible responses, never an internal dialogue jump.
func choose(words: String) -> bool:
	for i in 8:
		if not game.conversation.active:
			break
		var rows := Talk.options(game)
		if rows:
			for j in rows.size():
				if words in rows[j]:
					await tap(KEY_1+j)
					return true
			break
		await tap(KEY_1)
	return check(false,"offer "+words)


func finish() -> bool:
	for i in 6:
		if not game.conversation.active:
			return true
		if Talk.options(game):
			return check(false,"unexpected options")
		await tap(KEY_1)
	return check(false,"conversation ended")


func ask_mara(greeting: String) -> bool:
	return await visit("ticket") and check(greeting in game.modal,"Mara greets with "+greeting) and await choose("About Inez")


func follow_up(witness: String, detail: String) -> bool:
	var before: Dictionary = game.story.snapshot()
	if not await visit(witness) or not await choose("Any word about Inez"):
		return false
	return check(detail in game.modal and before==game.story.snapshot(),"witness remembers "+detail) and await finish()


func inquiry() -> bool:
	var gate := path=="gate"
	var story = game.story
	var stock: Dictionary = game.bag.stock.duplicate()
	var order: Array = story.order.duplicate()
	if not await ask_mara("idea about Inez") or not await choose("Hold off") or not await finish():
		return false
	if not check(not story.has("inez_gate") and not story.has("inez_clinic"),"deferring leaves both orders open"):
		return false
	if not await ask_mara("Randy needs orders") or not await choose("every driver" if gate else "in private") or not await finish():
		return false
	if not check(story.has("inez_gate")==gate and story.has("inez_clinic")!=gate and not story.has("inez_clue"),"exclusive order before witness"):
		return false
	await tap(KEY_F5)
	await tap(KEY_F9)
	if not check(w.overlay.report=="Checkpoint loaded" and story.has("inez_"+path),"order survives reloading before a witness"):
		return false
	if not await ask_mara("at the gate" if gate else "Vance in private") or not check(("Deacon" if gate else "Vance") in game.modal,"Mara reminds you where to go") or not await finish():
		return false
	var witness := "deacon" if gate else "vance"
	if not await visit(witness) or not await choose("Inez Rios") or not await finish():
		return false
	if not check(story.has("inez_clue") and not story.has("inez_reported"),"new evidence needs a report"):
		return false
	if not await follow_up(witness,"Tell Mara"):
		return false
	if not await ask_mara("out of earshot") or not await choose("brother" if gate else "with an S"):
		return false
	if not check(("only child" if gate else "freight column") in game.modal,"branch-specific deduction") or not await finish():
		return false
	if not check(story.has("inez_reported") and game.bag.stock==stock and story.order==order,"report leaves campaign quests and cargo intact"):
		return false
	await tap(KEY_F5)
	var data := SaveManager.decode(FileAccess.get_file_as_string(ConvoyState.SLOT))
	if not check(not data.is_empty() and "inez_reported" in data.runtime.story.marks,"report on disk"):
		return false
	await tap(KEY_F9)
	if not check(w.overlay.report=="Checkpoint loaded","reload from disk") or not await ask_mara("description" if gate else "under lock"):
		return false
	if not check(("passed himself off" if gate else "name's staying") in game.modal and not "Hold off" in game.modal,"remembered outcome after load"):
		return false
	if not await choose("Randy check No. 6") or not await finish():
		return false
	if not check(story.at("act1_pilot_light","inspect") and not story.has("randy_online"),"Randy job remains available without a free repair"):
		return false
	return await follow_up(witness,"claiming to be family" if gate else "red thread")
