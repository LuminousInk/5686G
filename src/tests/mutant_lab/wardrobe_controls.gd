extends SceneTree
## Read-only fault injection into a copy of the supplied private settings and
## GLB. Never write invalid variants to disk or submit them to the importer.

const Fitting = preload("res://tests/mutant_lab/fitting.gd")
const Source = preload("res://tests/mutant_lab/wearable_source.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
var rejected := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not _check(args[0], args[1]):
		push_error("Fitting input controls failed.")
		quit(1)
	else:
		print("PASS wardrobe controls | ", rejected, " invalid inputs rejected")
		quit(0)


func _check(path: String, digest: String) -> bool:
	var fit := Fitting.new()
	var settings := Take.read(path, digest)
	if not fit._header(settings):
		return false
	var changes := {"format": "other", "source": "", "calibration": "0", "bindings": null,
		"lift": [-1, 1], "pair": {}, "clearance": "invalid", "extra": true}
	for key in changes:
		var bad := settings.duplicate(true)
		bad[key] = changes[key]
		if fit._header(bad):
			return false
		rejected += 1
	for value in [-0.001, 0.16, NAN, INF]:
		var bad := settings.duplicate(true)
		bad.lift = value
		if fit._header(bad):
			return false
		rejected += 1
	var bytes := Source.load_bytes(settings.file, settings.sha256)
	if bytes.is_empty():
		return false
	for pair in [[settings.file, "0".repeat(64)], ["res://project.godot", settings.sha256], [path, digest]]:
		if not Source.load_bytes(pair[0], pair[1]).is_empty():
			return false
		rejected += 1
	var end := 20 + bytes.decode_u32(12)
	var json := JSON.new()
	if json.parse(bytes.slice(20, end).get_string_from_utf8()) != OK:
		return false
	var header: Dictionary = json.data
	var v: Dictionary = header.bufferViews[int(header.images[0].bufferView)]
	var pixel := end + 8 + int(v.get("byteOffset", 0))
	for record in [[0, 0], [4, 1], [8, 4], [12, 0xffffffff], [16, 1], [end, 1], [end + 4, 1],
			[pixel, 0], [pixel + 16, 0], [pixel + 20, 0xffffffff]]:
		var copy := bytes.duplicate()
		copy.encode_u32(record[0], record[1])
		if Source.check(copy):
			return false
		rejected += 1
	for key in ["extensions", "animations", "extensionsRequired", "sparse", "extras", "uri"]:
		var bad := header.duplicate(true)
		bad[key] = []
		if Source._layout(bad, bytes.size() - end - 8):
			return false
		rejected += 1
	for group in ["images", "buffers"]:
		var bad := header.duplicate(true)
		bad[group][0].uri = "missing.bin"
		if Source._layout(bad, bytes.size() - end - 8):
			return false
		rejected += 1
	return true
