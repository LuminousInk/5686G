extends Node

# A campaign is an optional child of Game. World simulation, inventory, saves,
# progression and story continue using the one live session.
const Commission = preload("res://first_watch/play/commission.gd")
const Posts = preload("res://first_watch/story/posts.gd")
const Cast = preload("res://first_watch/story/roster.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Rig = preload("res://actors/humanoid.gd")
# Bay 03 returns approach, a waypoint in the authored Taylor receiving route.
# The sector origin is on the highway, over 120m short of the fab.
const WATTZ_APPROACH := [127.,1.6,0.]
const WATTZ_ARRIVAL_RADIUS := 18.0
var host
var game
var book := {}
var ledger: CampLedger
var layer := CanvasLayer.new()
var voice := preload("res://first_watch/audio/voice.gd").new()
var camp := preload("res://first_watch/stage/camp.gd").new()
var portrait := preload("res://first_watch/stage/portrait.gd").new()
var creator := preload("res://first_watch/ui/creator.gd").new()
var sub := preload("res://first_watch/ui/subtitles.gd").new()
var overlay := preload("res://first_watch/ui/wayfinding.gd").new()
var pause := preload("res://first_watch/ui/pause.gd").new()
var logbook := preload("res://first_watch/ui/logbook.gd").new()
var note := preload("res://first_watch/ui/dispatch.gd").new()
var opening := preload("res://first_watch/play/opening.gd").new()
var chat := preload("res://first_watch/play/conversation.gd").new()
var field := preload("res://first_watch/play/field.gd").new()
var controls := preload("res://first_watch/play/controls.gd").new()
var trail := preload("res://first_watch/play/footpath.gd").new()
var field_test := false
var closed := false
var early_prologue_checkpoint := ""
var early_prologue_checkpoint_sha := ""


func start(parent, mode: String, reviewed_owner_checkpoint: String="") -> bool:
	name = "FirstWatch"
	host = parent
	game = host.game
	process_mode = Node.PROCESS_MODE_ALWAYS
	field_test = "--first-watch=field" in OS.get_cmdline_user_args()
	book = game.data("story/first_watch")
	# Claude\'s long loaded flat occupies the former repair stand. Keep
	# the legacy opening intact and adapt only to the actual selected yard.
	if game.plots.plan.get("yard_layout")=="claude_long":
		if not book.get("claude_long") is Dictionary:
			push_error("First Watch: Claude long yard is missing its compatible camp layout map.")
			return false
		book = book.duplicate(true)
		var layout:Dictionary = book.claude_long
		for id in layout.posts:
			book.posts[id] = layout.posts[id].duplicate()
		book.aisles = book.aisles.filter(func(row): return row not in layout.aisles_remove)
		book.aisles.append_array(layout.aisles_add)
	game.hud.hide()
	game.news.hide()
	add_child(voice)
	add_child(camp)
	camp.pitch(game,book,game.convoy)
	portrait.ready_at(camp,game.player.camera)
	add_child(layer)
	layer.layer = 120
	overlay.w = self
	for page in [overlay,sub,note,logbook,creator,pause]:
		layer.add_child(page)
		if page!=overlay:
			page.feedback.connect(cue)
	sub.command.connect(_choice)
	pause.picked.connect(_menu)
	controls.setup(self)
	trail.setup(self)
	opening.setup(self)
	field.setup(self)
	Commission.withdraw_dummy(game)
	Commission.night(game)
	if mode=="continue":
		if not reviewed_owner_checkpoint.is_empty():
			# Initial owner choice is bound to this exact verified checkpoint.
			# Recheck on disk immediately before ordinary strict restore.
			if FileAccess.get_sha256(ConvoyState.SLOT)!=reviewed_owner_checkpoint.sha256_text():
				return false
			return game.saves.restore(reviewed_owner_checkpoint)
		return game.saves.load_game()
	return opening.begin()


func bind_stock() -> void:
	ledger = CampLedger.new(game.convoy,game.bag)


func busy() -> bool:
	return closed or pause.visible or logbook.visible or note.visible or creator.visible or sub.visible


func legacy() -> bool:
	return game.modal or game.pad.tab>=0 or game.yard.selected>=0 or game.armory.active or game.overview.visible or (
		game.car.bay.screen or game.plots.desk.screen or game.corridor.atlas.visible or game.news.reading() or (game.shell and game.shell.opened()))


func holstered() -> bool:
	if not game.convoy.active() or busy():
		return true
	return game.convoy.first_night() and game.player.global_position.distance_squared_to(camp.fire.global_position)<361. and not game.yard.defense.active


func handle(event: InputEvent) -> bool:
	return closed or controls.dispatch(event)


# Selected release only. The original Day2 bell remains the fallback for
# an older/continued campaign, a player who defers the gate, or a route HOLD.
static func opening_defense_requested() -> bool:
	return OS.has_feature("owner_first_watch_defense") or (OS.has_feature("editor") and OS.get_environment("LONESTAR_FIRST_WATCH_DEFENSE")=="1")


func opening_defense_armed() -> bool:
	return opening_defense_requested() and game.convoy.first_night() and game.story.has("heard_brief") and game.story.at("act1_timetable","wake") and not game.story.has("raid_prologue") and game.director.opening_armed


func arm_opening_defense() -> void:
	if not opening_defense_requested() or not game.convoy.first_night() or not game.story.has("heard_brief") or not game.story.at("act1_timetable","wake") or game.story.has("raid_prologue"):
		return
	if not Rig.opening_ghoul_art_ready(game.enemies.get("ghoul",{})):
		notice("Gate defense unavailable. Ring the bell after dawn.")
		return
	var marker = game.story.locate("gate")
	if not marker is Vector3 or not marker.is_finite():
		return
	game.director.opening_armed = true
	cue("discover")
	notice("Deacon: Something followed us. Ring the bell here or approach the front gate.")


func opening_defense_ready(require_gate := true) -> bool:
	if not opening_defense_armed() or closed or busy() or legacy() or not opening.phase.is_empty() or not chat.person.is_empty() or get_tree().paused or host.menu.opened or host.mail.mail_open:
		return false
	if game.hp<=0 or game.car.driving or game.yard.defense.active or game.director.fighting or not game.player.is_on_floor() or not Thumbs.in_yard(game):
		return false
	if not Rig.opening_ghoul_art_ready(game.enemies.get("ghoul",{})):
		return false
	var marker = game.story.locate("gate")
	if not marker is Vector3 or not marker.is_finite():
		return false
	# Voluntary Bell shares every original guard other than gate proximity.
	if not require_gate:
		return not LimboConsole.is_open()
	var here: Vector3 = game.player.global_position
	return Vector2(here.x-marker.x,here.z-marker.z).length()<=10.0


func opening_defense_active() -> bool:
	return opening_defense_requested() and game.convoy.day==1 and game.yard.defense.active and game.director.label=="raid_prologue"


# The actual on-foot gate approach or explicit Bell is a normal checkpoint before combat,
# retaining any earned first-watch choices or salvage. The temporary receipt
# never enters a save, and active raids still refuse further checkpoints.
func prepare_early_prologue(require_gate := true) -> bool:
	if not opening_defense_ready(require_gate) or not is_instance_valid(game.front) or not game.front.has_method("finish_early_prologue_retry") or game.saves.slot!=ConvoyState.SLOT or not checkpoint():
		return false
	var text := FileAccess.get_file_as_string(ConvoyState.SLOT)
	var digest := FileAccess.get_sha256(ConvoyState.SLOT)
	if text.is_empty() or digest.is_empty() or text.sha256_text()!=digest:
		return false
	early_prologue_checkpoint = text
	early_prologue_checkpoint_sha = digest
	return true


func abandon_early_prologue() -> void:
	early_prologue_checkpoint = ""
	early_prologue_checkpoint_sha = ""


func early_prologue_in_progress() -> bool:
	return opening_defense_requested() and game.convoy.first_night() and not game.story.has("raid_prologue") and not early_prologue_checkpoint.is_empty()


# Completion is live first; the original Director's existing save/settle
# owns persistence. Keep this factual pre-wave receipt until the actual
# signed slot records the original mark AND its real main-story transition.
# Storage failure exposes the normal checkpoint-recovery hint, never re-arms.
func settle_early_prologue_receipt() -> void:
	if early_prologue_checkpoint.is_empty() or not game.story.has("raid_prologue") or Engine.get_process_frames()%30!=0:
		return
	var text := FileAccess.get_file_as_string(ConvoyState.SLOT)
	var checked: Dictionary = game.saves._prepare(text) if not text.is_empty() and text.sha256_text()!=early_prologue_checkpoint_sha and FileAccess.get_sha256(ConvoyState.SLOT)==text.sha256_text() else {}
	if not checked.is_empty() and checked.convoy.active() and checked.state.story is Dictionary and "raid_prologue" in checked.state.story.get("marks",[]) and "t_followed" in checked.state.story.get("order",[]):
		overlay.fault = ""
		abandon_early_prologue()
	else:
		overlay.fault = checkpoint_failure_hint(game)


# If the player dies or chooses Load, use the exact pre-wave signed receipt.
# Existing persistence restores bag/XP/story/pose and clears live raid state;
# Director.resume intentionally does not arm an opening on Continue or Load.
func retry_early_prologue() -> bool:
	if not early_prologue_in_progress() or game.saves.slot!=ConvoyState.SLOT or FileAccess.get_sha256(ConvoyState.SLOT)!=early_prologue_checkpoint_sha or FileAccess.get_file_as_string(ConvoyState.SLOT)!=early_prologue_checkpoint or not is_instance_valid(game.front) or not game.front.has_method("finish_early_prologue_retry"):
		return false
	if not game.saves.restore(early_prologue_checkpoint):
		return false
	game.front.finish_early_prologue_retry()
	return true


func prompt() -> String:
	var diagnosis: String = game.reach.diagnostic_hint()
	if not diagnosis.is_empty():
		return diagnosis
	return Posts.action(field.target(),game.convoy.active())


func use() -> bool:
	if busy():
		return false
	# The narrow direct action never calls the generic Interact/Watch dispatcher.
	if not game.reach.diagnostic_hint().is_empty():
		return game.reach.diagnostic_action()
	return field.use()


func freeze() -> void:
	game.player.set_paused(true)
	game.armory.aiming = false
	game.hud.hide()
	game.news.hide()
	overlay.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func back_out() -> void:
	for view in [note,sub,logbook,pause]:
		view.hide()
	camp.process_mode = Node.PROCESS_MODE_INHERIT
	voice.park(false)
	game.player.set_paused(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	visibility()


func visibility() -> void:
	var covered: bool = busy() or host.menu.opened or host.mail.mail_open
	var old := legacy()
	var night: bool = game.convoy.day==1
	var combat := opening_defense_active()
	game.hud.visible = not covered and not game.overview.visible and not game.corridor.atlas.visible and (old or not night or game.car.driving or combat)
	game.news.visible = not covered and (not night or game.news.reading() or combat)
	overlay.visible = not (old or covered or game.car.driving or combat)


func _choice(id: String) -> void:
	if id=="pause":
		take_break()
	elif chat.person:
		chat.advance(id)
	else:
		opening.advance(id)


func open_record(index := 0) -> void:
	if not game.convoy.active():
		return
	freeze()
	note.hide()
	logbook.open(self,index)
	cue("click")


func take_break(message := "") -> void:
	freeze()
	voice.park(true)
	opening.park_intro(true)
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	pause.open(game,message)
	cue("close")


func _menu(id: String) -> void:
	match id:
		"save":
			pause.status = "Checkpoint saved." if checkpoint() else "Couldn’t save in this location."
			pause.queue_redraw()
			cue("click")
		"load":
			var loaded: bool = retry_early_prologue() if early_prologue_in_progress() else game.saves.load_game()
			if not loaded:
				pause.status = "Couldn’t load this checkpoint."
				pause.queue_redraw()
		"title":
			closed = true
			opening.close_intro()
			host.startup.exit_to_title()
		"quit":
			closed = true
			opening.close_intro()
			host.shutdown()
		"travel":
			back_out()
			host.pause()
		"resume":
			pause.hide()
			camp.process_mode = Node.PROCESS_MODE_INHERIT
			voice.park(false)
			opening.park_intro(false)
			if not busy():
				back_out()


# Save recovery uses the actual Pause page on touch, controller and desktop.
# No change to when Persistence accepts or refuses a save.
static func checkpoint_failure_hint(session) -> String:
	if session.hp<=0:
		return "Checkpoint unchanged.\nMenu > Load checkpoint." if session.convoy.active() and not session.car.driving and FileAccess.file_exists(session.saves.slot) else "Checkpoint unchanged.\nReturn to title."
	if session.car.driving:
		return "Exit the vehicle.\nThen Menu > Save game."
	if session.yard.defense.active:
		return "Clear the yard.\nThen Menu > Save game."
	if not session.convoy.active():
		return "Finish registration.\nThen Menu > Save game."
	return "Checkpoint pending.\nMenu > Save game."


func checkpoint() -> bool:
	var ok: bool = game.saves.save_game()
	overlay.fault = "" if ok else checkpoint_failure_hint(game)
	return ok


func restored() -> void:
	abandon_early_prologue()
	trail.signature.clear()
	bind_stock()
	camp.sync(game.convoy)
	game.story.reconcile_convoy_randy()
	Commission.night(game)
	if portrait.speaker:
		portrait.close()
	chat.person = ""
	opening.close_intro()
	opening.phase = ""
	voice.stop()
	overlay.fault = ""
	game.player.camera.make_current()
	back_out()
	overlay.appear(5.)
	notice("Checkpoint loaded")


func traveled() -> void:
	camp.sync(game.convoy)
	visibility()


func game_over(reason: String) -> void:
	voice.stop()
	take_break(reason)


func cue(sound: String, point: Variant = null) -> void:
	# Keep existing panel sound preferences and haptics. Use the recorded
	# success cue when available, otherwise retain the existing startup cue.
	var recorded: String = {"salvage":"pickup","trade":"caps","repair":"work.hammer","build":"work.hammer","diagnostic":"ui.confirm","discover":"ui.tick","plan":"ui.confirm"}.get(sound,"")
	var spatial := sound in ["repair","build"]
	var audible: bool = bool(Prefs.options.cues) and not recorded.is_empty() and is_instance_valid(game.score) and game.score.able(recorded)
	if audible and (not spatial or (point is Vector3 and point.is_finite())):
		var gain := -6.0 if Prefs.options.cues==1 else 0.0
		if spatial:
			game.score.bank.at(recorded,point,gain)
		else:
			game.score.bank.play(recorded,gain)
	else:
		host.startup.cue("success" if sound=="diagnostic" else sound)
	var joy := controls.pad
	if joy<0 or not Prefs.options.vibration:
		return
	if sound not in ["lift","seal","repair","build","power"]:
		return
	var power := .19 if Prefs.options.vibration==1 else .46
	Input.start_joy_vibration(joy,power,power*.73,.067 if sound!="repair" else .13)


func notice(text: String) -> void:
	overlay.toast(text)


func destination() -> Vector3:
	var route: String = game.convoy.route
	if not ConvoyState.CREW.has(route):
		return Vector3.INF
	var place: String = ConvoyState.CREW[route].place
	return game.corridor.sectors.location(place,WATTZ_APPROACH if route=="lyle" else [0.,1.6,0.])


func _arrival() -> void:
	var state: ConvoyState = game.convoy
	if state.day<2 or state.visited or game.car.driving or game.yard.defense.active or not ConvoyState.CREW.has(state.route):
		return
	var route := state.route
	var radius := WATTZ_ARRIVAL_RADIUS if route=="lyle" else 108.0
	if game.player.global_position.distance_squared_to(destination())>radius*radius:
		return
	# Do not record a lead before its own streamed sector has published.
	var place: String = ConvoyState.CREW[route].place
	if not game.corridor.sectors.loaded.has(place) or game.corridor.sectors.building.has(place):
		return
	state.visited = true
	state.tracked = ""
	freeze()
	cue("discover")
	var data: Array = Cast.CLAIMS[route]
	note.open("arrival",data[0],data[3],book.leads[route].arrival,data[1],{"back":"Record in the log"})
	checkpoint()


func _process(delta: float) -> void:
	if not game or closed or pause.visible or host.menu.opened:
		return
	visibility()
	settle_early_prologue_receipt()
	if game.hp<=0:
		game_over("You fell in the yard.")
		return
	if not creator.visible:
		voice.tick(delta)
		portrait.frame(delta)
		if opening.phase:
			opening.tick(delta)
		elif chat.person:
			chat.tick(delta)
	if overlay.visible:
		overlay.update(delta)
		_arrival()
