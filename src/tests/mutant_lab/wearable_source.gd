extends RefCounted
## Strict input subset for private, pre-fitted garments. Never resolve a URI.
## Inspect image dimensions before giving this same buffer to the importer.

const Paths = preload("res://tests/mutant_lab/private_paths.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const MAX_BYTES := 64 * 1024 * 1024
const MAX_EDGE := 2048
const PNG := "89504e470d0a1a0a"


static func _big_endian(bytes: PackedByteArray, at: int) -> int:
	return (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3]


static func _image(bytes: PackedByteArray, start: int, views: Array, image: Variant) -> bool:
	if not image is Dictionary or image.has("uri") or image.get("mimeType") != "image/png":
		return false
	if not Take._integer(image.get("bufferView"), views.size()):
		return false
	var view = views[int(image.bufferView)]
	if not view is Dictionary or view.get("buffer") != 0:
		return false
	var offset = view.get("byteOffset", 0)
	var size = view.get("byteLength")
	if not Take._integer(offset, bytes.size()) or not Take._integer(size, bytes.size()):
		return false
	var pos := start + int(offset)
	if int(size) < 33 or pos + int(size) > bytes.size() or bytes.slice(pos, pos + 8).hex_encode() != PNG:
		return false
	if _big_endian(bytes, pos + 8) != 13 or _big_endian(bytes, pos + 12) != 0x49484452:
		return false
	var width := _big_endian(bytes, pos + 16)
	var height := _big_endian(bytes, pos + 20)
	return mini(width, height) > 0 and maxi(width, height) <= MAX_EDGE


static func _safe(value: Variant, depth := 0) -> bool:
	if depth > 24:
		return false
	if value is Dictionary:
		for key in value:
			if key in ["uri", "extensions", "extras", "sparse"] or not _safe(value[key], depth + 1):
				return false
	elif value is Array:
		for entry in value:
			if not _safe(entry, depth + 1):
				return false
	return true


static func _layout(data: Dictionary, size: int) -> bool:
	if not _safe(data) or data.has("animations") or data.has("extensionsRequired"):
		return false
	for key in ["meshes", "skins", "buffers", "materials", "scenes"]:
		if not data.get(key) is Array or data[key].size() != 1 or not data[key][0] is Dictionary:
			return false
	for key in ["nodes", "accessors", "bufferViews", "images"]:
		if not data.get(key) is Array or data[key].is_empty():
			return false
	if data.images.size() > 4 or data.nodes.size() > 512 or data.accessors.size() > 32:
		return false
	if not Take._integer(data.buffers[0].get("byteLength"), size + 1):
		return false
	var parts = data.meshes[0].get("primitives")
	if not parts is Array or parts.size() != 1 or not parts[0] is Dictionary:
		return false
	var attributes = parts[0].get("attributes")
	if not attributes is Dictionary or parts[0].has("targets") or parts[0].get("mode", 4) != 4:
		return false
	if not attributes.has_all(["POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0"]):
		return false
	if attributes.has("JOINTS_1") or attributes.has("WEIGHTS_1") or not parts[0].has("indices"):
		return false
	for accessor in data.accessors:
		if not accessor is Dictionary or not Take._integer(accessor.get("count"), 600001):
			return false
	return true


static func check(bytes: PackedByteArray) -> bool:
	if bytes.size() < 32 or bytes.size() > MAX_BYTES or bytes.decode_u32(0) != 0x46546c67:
		return false
	if bytes.decode_u32(4) != 2 or bytes.decode_u32(8) != bytes.size() or bytes.decode_u32(16) != 0x4e4f534a:
		return false
	var end := 20 + bytes.decode_u32(12)
	if end > 2 * 1024 * 1024 or end % 4 != 0 or end + 8 > bytes.size():
		return false
	if bytes.decode_u32(end + 4) != 0x004e4942 or bytes.decode_u32(end) + end + 8 != bytes.size():
		return false
	var json := JSON.new()
	if json.parse(bytes.slice(20, end).get_string_from_utf8()) != OK or not json.data is Dictionary:
		return false
	var data: Dictionary = json.data
	if not _layout(data, bytes.size() - end - 8):
		return false
	for image in data.images:
		if not _image(bytes, end + 8, data.bufferViews, image):
			return false
	return true


static func load_bytes(path: String, expected: String) -> PackedByteArray:
	if not Paths.external(path) or path.get_extension().to_lower() != "glb" or not Take._digest(expected):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES:
		return []
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish().hex_encode() != expected or not check(bytes):
		return []
	return bytes
