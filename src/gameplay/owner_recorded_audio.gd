extends RefCounted
# Optional owner recording bank. The private pack and accompanying manifest are
# kept in the owner installation; no recordings or per-pack metadata are in Git.
const ROOT := "res://owner_preview/audio/"
const PACK := ROOT + "recorded-library.pck"
const MANIFEST := ROOT + "recorded-library.json"
const ALLOWED := [
	"step.concrete","step.wood","step.metal","step.gravel","step.sand",
	"step.plank","step.ballast","body.land","wind.yard","ambience.wind","ambience.night",
	"pickup","caps","work.hammer","paper","ui.tick","ui.click","ui.confirm","ui.error"
]
static var checked := false
static var recordings := {}


static func read() -> Dictionary:
	if OS.get_environment("LONESTAR_PRIVATE_RECORDED_AUDIO")=="0":
		return {}
	if not (OS.has_feature("editor") or OS.has_feature("owner_preview")):
		return {}
	if checked:
		return recordings
	checked = true
	if not FileAccess.file_exists(MANIFEST) or not FileAccess.file_exists(PACK):
		return {}
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not manifest is Dictionary:
		return {}
	var expected := str(manifest.get("pack_sha256","")).to_lower()
	var supplied := OS.get_environment("LONESTAR_PRIVATE_RECORDED_AUDIO_SHA256").to_lower()
	if expected.length()!=64 or (not supplied.is_empty() and supplied!=expected) or FileAccess.get_sha256(PACK)!=expected:
		return {}
	var slots = manifest.get("slots",{})
	if not slots is Dictionary:
		return {}
	var validated := {}
	for id: String in ALLOWED:
		var value = slots.get(id,{})
		if not value is Dictionary:
			continue
		var credit = value.get("credit","")
		var files = value.get("paths",[])
		if not credit is String or credit.is_empty() or not files is Array or files.is_empty() or files.size()>12:
			continue
		var accepted := []
		for item in files:
			if not item is String or not item.begins_with(ROOT) or item.contains("..") or item.contains("\\") or (item.get_extension() not in ["wav","ogg"] and not (id=="ambience.night" and item.get_extension()=="mp3")):
				continue
			if item not in accepted:
				accepted.append(item)
		if not accepted.is_empty():
			validated[id] = {"paths":accepted,"credit":credit}
	if validated.is_empty() or not ProjectSettings.load_resource_pack(PACK,false):
		return {}
	# Never advertise an unavailable imported stream as playable.
	for id in validated:
		var loaded := []
		for path in validated[id].paths:
			if ResourceLoader.exists(path,"AudioStream"):
				var stream = ResourceLoader.load(path,"AudioStream")
				if stream is AudioStream and stream.get_length()>0.0:
					loaded.append(path)
		if not loaded.is_empty():
			recordings[id] = {"paths":loaded,"credit":validated[id].credit}
	return recordings
