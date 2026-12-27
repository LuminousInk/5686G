extends RefCounted

# Changing the collection rebuilds the title scene, never a live session.
const Stock = preload("res://world/model_stock.gd")
const Downloads = preload("res://world/model_downloads.gd")
const Survey = preload("res://ui/survey_flight.gd")
var host
var dialog: FileDialog
var busy := false
var note := ""
var progress: Label


func title() -> String:
	if Stock.ready():
		return "Local Models    %d / %d"%[Stock.records.size(),Stock.SIZE.size()]
	return "Local Models"


func describe(words: String) -> Label:
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text = words
	line.add_theme_color_override("font_color",HudArt.INK)
	host.column.add_child(line)
	return line


func menu(shell) -> void:
	host = shell
	host.back = "title"
	var total := Stock.records.size()
	host.heading("%d of %d downloaded models"%[total,Stock.SIZE.size()],"LOCAL MODELS",34)
	if busy:
		progress = describe("Checking archive sizes…")
		return
	if Stock.packed:
		describe("Using the desktop pack beside the game or in its data folder.")
	elif total:
		describe("Reading original ZIPs from the selected folder." if Stock.source==Stock.preference()
			else "Reading original ZIPs from the game folder.")
	else:
		describe("Choose the folder with your downloaded model ZIPs. Keep the 12 original archives and Ditch Dog zipped.")
	if not note.is_empty():
		describe(note)
		note = ""
	elif not Stock.packed and not Stock.preference().is_empty() and Stock.source!=Stock.preference():
		describe("The saved folder is unavailable.")
	elif total>0:
		describe("Press G in World Flythrough to advance between close-ups. Shift+G goes back.")
	host.column.add_child(HSeparator.new())
	if total:
		host.entry("Play model tour",host.tour.bind(-1,true),Survey.has_sights())
		host.entry("Visit a location",host.open.bind("model_views"),Survey.has_sights())
		host.entry("Find a model",host.open.bind("model_index"))
	if not Stock.packed:
		host.entry("Change folder" if total else "Choose ZIP folder",pick)
		if not Stock.preference().is_empty():
			host.entry("Forget saved folder",forget)
	host.entry("Back",host.open.bind("title"))


func locations(shell) -> void:
	host = shell
	host.back = "models"
	host.heading("World Flythrough","CLOSE-UPS",34)
	for i: int in Survey.SIGHTS.size():
		var view: Array = Survey.SIGHTS[i]
		host.entry("%02d    %s"%[i+1,view[0]],host.tour.bind(i),Stock.available(view[2]))
	host.entry("Back",host.open.bind("models"))


func pick() -> void:
	if is_instance_valid(dialog):
		return
	dialog = FileDialog.new()
	dialog.title = "Choose the folder containing model ZIPs"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dialog.use_native_dialog = true
	host.root.add_child(dialog)
	var start := Stock.preference()
	if start.is_empty() or not DirAccess.dir_exists_absolute(start):
		start = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if DirAccess.dir_exists_absolute(start):
		dialog.current_dir = start
	dialog.dir_selected.connect(check_folder)
	dialog.canceled.connect(dismiss)
	dialog.popup_centered_ratio(.78)


func dismiss() -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
		dialog = null


func check_folder(folder: String) -> void:
	dismiss()
	busy = true
	host.open("models")
	var tree: SceneTree = host.get_tree()
	await tree.process_frame
	var paths := Downloads.candidates(folder)
	var details := Downloads.metadata(folder)
	var rows := {}
	Downloads.checked_zips.clear()
	for i: int in paths.size():
		progress.text = "Checking archive %d of %d\n%d models found"%[i+1,paths.size(),rows.size()]
		await tree.process_frame
		Downloads.scan(paths[i],details,rows)
	busy = false
	if rows.is_empty():
		note = "No matching downloads found. Choose the folder containing the original ZIPs."
	elif Stock.remember(folder,rows):
		host.to_title.call_deferred()
		return
	else:
		note = "The folder could not be saved. Check write access to the game data directory."
	host.open("models")


func forget() -> void:
	if Stock.remember("",{}):
		host.to_title.call_deferred()
	else:
		note = "The folder preference could not be cleared."
		host.open("models")
