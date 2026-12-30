extends RefCounted

# Accessibility and opening options are independent of the campaign save.
# The existing engine controls still use the shared GameSettings table.
const FILE := "user://first-watch.cfg"
const ROWS := {
	"motion":["Camera movement",["Full","Reduced"]],
	"contrast":["Display contrast",["Standard","High"]],
	"text":["Caption size",["Regular","Large","Extra large"]],
	"speech":["Spoken dialogue",["Off","On"]],
	"cues":["Panel sounds",["Off","Soft","Full"]],
	"vibration":["Controller vibration",["Off","Low","Full"]],
	"guidance":["Wayfinding",["Landmarks","Track objective"]],
	"treatment":["Medical scene",["Show treatment","After treatment"]]
}
static var options := {"motion":0,"contrast":0,"text":0,"speech":1,"cues":1,
	"vibration":0,"guidance":1,"treatment":0}


static func start() -> void:
	GameSettings.start()
	for bus in GameSettings.BUSES:
		GameSettings.apply(null, bus)
	if DisplayServer.get_name() == "headless":
		return
	var file := ConfigFile.new()
	if not FileAccess.file_exists(FILE) or file.load(FILE) != OK:
		return
	for key in options:
		var v = file.get_value("watch", key, options[key])
		if v is int and v >= 0 and v < ROWS[key][1].size():
			options[key] = v


static func change(key: String, step: int, game = null) -> void:
	if not options.has(key):
		GameSettings.nudge(game, key, step)
		return
	options[key] = posmod(options[key] + step, ROWS[key][1].size())
	if DisplayServer.get_name() == "headless":
		return
	var file := ConfigFile.new()
	for id in options:
		file.set_value("watch", id, options[id])
	if file.save(FILE) != OK:
		push_warning("Opening options apply to this session only.")


static func value(key: String) -> String:
	if not options.has(key):
		return GameSettings.text(key)
	return ROWS[key][1][options[key]]
