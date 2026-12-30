extends Node

# The host still owns the world streamer. A campaign and the free travel desk
# have separate save slots and distinct entry points into the same scene.
const Prefs = preload("res://first_watch/ui/preferences.gd")
var title := preload("res://first_watch/ui/title.gd").new()
var host
var pending := ""
var previous := []
static var notice := ""


func attach(parent, layer: CanvasLayer) -> void:
	host = parent
	parent.add_child(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Prefs.start()
	for source in [host.tick,host.wind,host.engine]:
		source.bus = "SFX"
	title.name = "Title"
	layer.add_child(title)
	title.picked.connect(pick)
	title.feedback.connect(cue)
	if host.beta_demo_mode:
		home(notice)
		notice = ""
	else:
		title.hide()


func home(message := "") -> void:
	host.guide.hide()
	host.menu.hide()
	host.menu.opened = false
	host.menu.exploring = false
	title.loading = null
	title.refresh(message)
	title.show()
	host.wind.volume_db = -14
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func pick(mode: String) -> void:
	match mode:
		"new","continue":
			if pending:
				return
			pending = mode
			title.loading = host.menu
			previous.clear()
			host.launch(0)
		"travel":
			title.hide()
			host.menu.exploring = true
			host.menu.hint = "Esc   Return to title"
			host.menu.opened = true
			host.menu.show()
			host.menu.queue_redraw()
		"sound": host.toggle_sound()
		"quit": host.shutdown()


func cue(kind: String) -> void:
	if not Prefs.options.cues:
		return
	host.tick.volume_db = (-13 if kind=="step" else -7) - (6 if Prefs.options.cues==1 else 0)
	host.tick.pitch_scale = {"step":1.3,"close":.74,"click":1.0,"success":1.12}.get(kind,1.)
	host.tick.play()


func _process(_delta: float) -> void:
	if title.visible and pending:
		var m = host.menu
		var counters := [m.stage,m.sector_count,m.block_count,m.planning,m.returning,m.cancelled]
		if previous != counters:
			previous = counters
			title.queue_redraw()


func begin() -> void:
	if not pending:
		title.hide()
		host.menu.show()
	host.menu.opened = true


func arrive() -> bool:
	if not pending:
		if host.game.watch:
			host.game.watch.traveled()
		return false
	var mode := pending
	pending = ""
	title.loading = null
	title.hide()
	host.menu.hide()
	host.guide.hide()
	host.menu.opened = false
	host.menu.running = true
	host.menu.loading = false
	get_viewport().disable_3d = false
	host.game.saves.slot = ConvoyState.SLOT
	var watch = preload("res://first_watch/play/watch.gd").new()
	host.game.watch = watch
	host.game.add_child(watch)
	if not watch.start(host,mode):
		exit_to_title("Can't read this checkpoint. Your original file is still safe.")
	return true


func aborted(reason: String) -> bool:
	if not pending:
		return false
	pending = ""
	home("" if host.menu.cancelled else reason)
	return true


func exit_to_title(message := "") -> void:
	notice = message
	host.set_process_input(false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().disable_3d = false
	get_tree().reload_current_scene.call_deferred()
