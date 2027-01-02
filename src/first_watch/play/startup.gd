extends Node

# The host still owns the world streamer. A campaign and the free travel desk
# have separate save slots and distinct entry points into the same scene.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const ConvoyIntro = preload("res://first_watch/play/convoy_intro.gd")
const FleetChoice = preload("res://vehicles/owner_fleet_choice.gd")
const ARCHIVE_PREFIX := "first-watch.archive."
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
	# Refuse before even preserving/starting a checkpoint when the explicit
	# private owner visual profile cannot be satisfied.
	if mode in ["new","continue","travel"] and host.owner_profile_requested() and not host.owner_profile_ready():
		home(host.owner_profile_refusal())
		return
	match mode:
		"new","continue":
			if pending:
				return
			if mode=="new" and ConvoyIntro.requested():
				var intro_refusal := ConvoyIntro.refusal()
				if not intro_refusal.is_empty():
					home(intro_refusal)
					return
			if mode=="new" and not archive_before_new():
				home("Could not preserve your existing checkpoint. New game was not started.")
				return
			FleetChoice.reset_launch(mode)
			if mode=="continue" and not FleetChoice.prepare_continue():
				home("The selected owner vehicle or its verified fit is unavailable. Your checkpoint is unchanged.")
				return
			pending = mode
			title.loading = host.menu
			previous.clear()
			host.launch(0)
		"travel":
			title.hide()
			host.menu.exploring = true
			host.menu.hint = "" if host.menu.LOADING.touch_loading() else "Esc   Return to title"
			host.menu.opened = true
			host.menu.show()
			host.menu.queue_redraw()
		"sound": host.toggle_sound()
		"quit": host.shutdown()



# The original Afterstorm campaign retained a local backup before restart.
# The new title only calls this after its existing New game confirmation.
# Preserve a readable existing checkpoint byte-for-byte, even if it is
# damaged; Continue remains owned entirely by the current strict decoder.
func archive_before_new() -> bool:
	var slot := ConvoyState.SLOT
	if not FileAccess.file_exists(slot):
		return true
	var digest := FileAccess.get_sha256(slot)
	if digest.is_empty():
		return false
	var suffix := "."+digest.substr(0,16)+".json"
	# A canceled loading screen may already have preserved the same save.
	# Reuse only an independently verified byte-identical local archive.
	for archive_name in DirAccess.get_files_at("user://"):
		if archive_name.begins_with(ARCHIVE_PREFIX) and archive_name.ends_with(suffix):
			if FileAccess.get_sha256("user://"+archive_name)==digest:
				return FileAccess.get_sha256(slot)==digest
	var stamp := Time.get_datetime_string_from_system(true).replace(":","-")+"Z"
	var root := "user://"+ARCHIVE_PREFIX+stamp
	var source := ProjectSettings.globalize_path(slot)
	for n in 32:
		var archive := root+("."+str(n) if n else "")+suffix
		if FileAccess.file_exists(archive):
			continue
		var part := archive+"."+str(Time.get_ticks_usec())+".part"
		if FileAccess.file_exists(part):
			continue
		var local_part := ProjectSettings.globalize_path(part)
		if DirAccess.copy_absolute(source,local_part)!=OK:
			if FileAccess.file_exists(part):DirAccess.remove_absolute(local_part)
			return false
		if FileAccess.get_sha256(part)!=digest or FileAccess.get_sha256(slot)!=digest:
			DirAccess.remove_absolute(local_part)
			return false
		if FileAccess.file_exists(archive):
			DirAccess.remove_absolute(local_part)
			continue
		if DirAccess.rename_absolute(local_part,ProjectSettings.globalize_path(archive))!=OK:
			DirAccess.remove_absolute(local_part)
			return false
		return FileAccess.get_sha256(archive)==digest and FileAccess.get_sha256(slot)==digest
	return false


func cue(kind: String) -> void:
	if not Prefs.options.cues:
		return
	# When installed, use the existing source recording for these actual
	# medical/ward actions, not the same menu click for every movement.
	var recording: String = {"cloth":"gear.cloth","breath":"breath.slow","tray":"impact.metal",
		"power":"speaker.click","radio":"speaker.click","seal":"paper","log":"paper"}.get(kind,"")
	if not recording.is_empty() and is_instance_valid(host.game) and is_instance_valid(host.game.score) and host.game.score.able(recording):
		# A small bullet on the tray is quieter than a normal metal impact.
		var gain := (-6.0 if Prefs.options.cues==1 else 0.0) - (8.0 if kind=="tray" else 0.0)
		host.game.score.bank.play(recording,gain)
		return
	# The extraction, contact and stitch poses have no authenticated
	# dedicated recordings in the current bank. A UI click is not a
	# surgical sound. Let the physical action and caption stand on their
	# own; Watch still owns the existing lift haptic.
	if kind in ["touch","lift","stitch"]:
		return
	# Recorded transaction feedback is owned by Watch. When unavailable,
	# its accepted action still deserves the already existing success tick.
	var cue_kind: String = "success" if kind in ["salvage","trade","repair","build"] else kind
	host.tick.volume_db = (-13 if kind=="step" else -7) - (6 if Prefs.options.cues==1 else 0)
	host.tick.pitch_scale = {"step":1.3,"close":.74,"click":1.0,"success":1.12}.get(cue_kind,1.)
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
	if not FleetChoice.confirm_launch(host.game.car):
		FleetChoice.reset_launch("cancel")
		exit_to_title("The requested measured owner vehicle did not build. Your checkpoint is unchanged.")
		return true
	var reviewed_checkpoint:=FleetChoice.take_verified_checkpoint()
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
	if not watch.start(host,mode,reviewed_checkpoint):
		exit_to_title("The requested convoy cinematic could not start. Your original file is still safe." if watch.opening.intro_failed else "Can't read this checkpoint. Your original file is still safe.")
	return true


func aborted(reason: String) -> bool:
	if not pending:
		return false
	pending = ""
	FleetChoice.reset_launch("cancel")
	home("" if host.menu.cancelled else reason)
	return true


func exit_to_title(message := "") -> void:
	notice = message
	host.set_process_input(false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().disable_3d = false
	get_tree().reload_current_scene.call_deferred()
