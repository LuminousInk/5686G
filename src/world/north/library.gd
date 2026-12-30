extends RefCounted

# This optional pack contains only meter-aligned PackedScenes and the
# four verified 8603000671 transfers. Never replace project resources.
const PACK := "LoneStarNorth.pck"
const DIGEST := "62bca7bc25b46f4532363a8851992c98f0de9b813ecb1fd90a1c13334c3bc014"
const BUILD02_DIGEST := "6ec5bd498c05705854a3c7bb6e9531aee28906fcda0f0cbd0ddeac05416c1a82"
const LEGACY_DIGEST := "46d48123ae93a99460d443095cf936369574b47ed5cd72a1d49ca5af30ce0a42"
const ROOT := "res://archive/north_route/"
static var checked := false
static var country: Texture2D
static var recovery_sites := false
static var inspection_sites := false


static func mount() -> bool:
	if checked:
		return country!=null
	checked = true
	var dir := OS.get_environment("LONESTAR_MODELS")
	if dir.is_empty():
		if OS.has_feature("editor"):
			return false
		dir = OS.get_executable_path().get_base_dir()
	var file := dir.path_join(PACK)
	if not FileAccess.file_exists(file):
		return false
	var digest := FileAccess.get_sha256(file)
	if digest not in [DIGEST,BUILD02_DIGEST,LEGACY_DIGEST] or not ProjectSettings.load_resource_pack(file,false):
		push_warning("Unrecognized north road pack. Retaining the project roads and stops.")
		return false
	var image := Image.new()
	var bytes := FileAccess.get_file_as_bytes(ROOT+"country.png")
	if image.load_png_from_buffer(bytes)!=OK or image.get_size()!=Vector2i(2048,1280):
		push_warning("Invalid countryside deck")
		return false
	image.generate_mipmaps()
	country = ImageTexture.create_from_image(image)
	country.set_meta("road_source","country")
	country.set_meta("asset_id","8603000671")
	# Keep the complete earlier routes. New inspection sites require the exact new pack.
	recovery_sites = digest in [DIGEST,BUILD02_DIGEST]
	inspection_sites = digest==DIGEST
	return true


static func path(key: String) -> String:
	return ROOT+key+".scn"


# All access is on the main thread. A site owns one reference per distinct
# part until it leaves range. Share one threaded import across nearby sites.
static var users := {}


static func retain(key: String) -> bool:
	if users.has(key):
		users[key].count += 1
		return true
	# Godot 4.6 headless dummy renderer is not thread-safe (godotengine/godot#121949).
	# Keep graphical clients on the original threaded request path.
	if DisplayServer.get_name()=="headless":
		var scene := ResourceLoader.load(path(key),"PackedScene") as PackedScene
		if not scene:
			push_warning("Missing north route part "+key)
			return false
		users[key] = {"count":1,"scene":scene,"fetched":true}
		return true
	if ResourceLoader.load_threaded_request(path(key),"PackedScene")!=OK:
		push_warning("Missing north route part "+key)
		return false
	users[key] = {"count":1,"scene":null,"fetched":false}
	return true


static func read(key: String, wait: bool) -> PackedScene:
	if not users.has(key):
		return null
	var entry: Dictionary = users[key]
	if not entry.fetched:
		if not wait and ResourceLoader.load_threaded_get_status(path(key))==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
		entry.scene = ResourceLoader.load_threaded_get(path(key))
		entry.fetched = true
	return entry.scene


# Observe the same result read() saw. A second status poll could already
# say LOADED by the time the caller receives a pending result.
static func failed(key: String) -> bool:
	return not users.has(key) or (users[key].fetched and not users[key].scene)


static func release(key: String) -> void:
	if not users.has(key):
		return
	var entry: Dictionary = users[key]
	entry.count -= 1
	if entry.count>0:
		return
	# A fast-travel interruption must still balance the outstanding request.
	if not entry.fetched:
		ResourceLoader.load_threaded_get(path(key))
	users.erase(key)
