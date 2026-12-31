extends RefCounted

# The actual owner-first-watch desktop PCK omits imported source bytes. This
# exact stage-only public archive restores only those 17 known originals.
# The normal raw project reads direct original bytes instead.
const Profile := preload("res://afterstorm/gameplay_service_profile.gd")
const PACK := "res://afterstorm/public_source_closure.bin"
const PACK_BYTES := 24270156
const PACK_SHA256 := "81a85afdd3b46fd10e50f5920b01cc102e21b2e1684d780fe8cb36d8c3371097"
const MEMBERS := [
	"res://afterstorm/audio/grid_breaker_1.ogg",
	"res://afterstorm/audio/grid_breaker_2.ogg",
	"res://afterstorm/audio/grid_breaker_3.ogg",
	"res://afterstorm/audio/grid_relay_1.ogg",
	"res://afterstorm/audio/grid_relay_2.ogg",
	"res://afterstorm/audio/grid_toggle_1.ogg",
	"res://afterstorm/audio/grid_toggle_2.ogg",
	"res://afterstorm/weather/outflow.png",
	"res://afterstorm/workshop/alloy_base.png",
	"res://afterstorm/workshop/alloy_normal.png",
	"res://afterstorm/workshop/alloy_orm.png",
	"res://afterstorm/workshop/arrester.gltf",
	"res://afterstorm/workshop/bell.gltf",
	"res://afterstorm/workshop/breaker.gltf",
	"res://afterstorm/workshop/plates.png",
	"res://afterstorm/workshop/semaphore.gltf",
	"res://afterstorm/workshop/whistle.gltf",
]
var archive: ZIPReader
var checked := false
var ready := false


static func blob_hash(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	if context.start(HashingContext.HASH_SHA1)!=OK:return ""
	var header := ("blob %d"%bytes.size()).to_utf8_buffer()
	header.append(0)
	if context.update(header)!=OK or context.update(bytes)!=OK:return ""
	return context.finish().hex_encode()


static func allowed() -> bool:
	return Profile.wants_gameplay() and OS.has_feature("owner_first_watch") and OS.get_name() in ["Windows","macOS","Linux"]


func prepare() -> bool:
	if checked:return ready
	checked=true
	if not allowed() or not FileAccess.file_exists(PACK):return false
	var file := FileAccess.open(PACK,FileAccess.READ)
	if not file:return false
	var length := file.get_length()
	file.close()
	# Check exact bounded bytes before parsing or decompressing any ZIP member.
	if length!=PACK_BYTES or FileAccess.get_sha256(PACK)!=PACK_SHA256:return false
	archive=ZIPReader.new()
	if archive.open(PACK)!=OK:return false
	var names := PackedStringArray()
	for path: String in MEMBERS:names.append(path.substr(6))
	names.sort()
	var actual := archive.get_files()
	actual.sort()
	if actual!=names:
		archive.close()
		return false
	ready=true
	return true


func read(path: String, pin: Dictionary) -> PackedByteArray:
	# A direct original wins even if it is wrong; the caller's exact hash then
	# rejects it. Never silently hide corrupt direct source behind a fallback.
	if FileAccess.file_exists(path):return FileAccess.get_file_as_bytes(path)
	if not path in MEMBERS or not allowed() or not prepare():return PackedByteArray()
	var raw := archive.read_file(path.substr(6),true)
	if raw.size()!=int(pin.get("bytes",-1)) or blob_hash(raw)!=str(pin.get("git_blob","")):return PackedByteArray()
	return raw


func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and ready and archive:
		archive.close()
