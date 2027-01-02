extends RefCounted
# Optional owner recording bank. The private pack and accompanying manifest are
# kept in the owner installation; no recordings or per-pack metadata are in Git.
const ROOT := "res://owner_preview/audio/"
const PACK := ROOT + "recorded-library.pck"
const MANIFEST := ROOT + "recorded-library.json"
const ALLOWED := [
	"step.concrete","step.wood","step.metal","step.gravel","step.sand",
	"step.plank","step.ballast","body.land","wind.yard","ambience.wind","ambience.night",
	"pickup","caps","work.hammer","paper","ui.tick","ui.click","ui.confirm","ui.error",
	# Original CC0 short metal recording already inside the exact owner bank.
	"impact.metal","siren.raid","bell.big",
	# Existing original mechanical switch and robot contact recordings.
	"speaker.click","robot.step",
	# Original owner vehicle contact recordings; not the sedan engine start.
	"vehicle.door","vehicle.crash"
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
	if validated.is_empty():
		return {}
	var pack_members := audio_pack_members()
	if pack_members.is_empty() or not ProjectSettings.load_resource_pack(PACK,false):
		return {}
	# Never advertise an unavailable imported stream as playable.
	for id in validated:
		var loaded := []
		for path in validated[id].paths:
			var remap := ConfigFile.new()
			if not pack_members.has((path+".import").trim_prefix("res://")) or remap.load(path+".import")!=OK:
				continue
			var target := str(remap.get_value("remap","path",""))
			var kind := str(remap.get_value("remap","type",""))
			if not pack_members.has(target.trim_prefix("res://")) or not target.begins_with("res://.godot/imported/") or target.contains("..") or target.get_extension() not in ["sample","oggvorbisstr","mp3str"] or kind not in ["AudioStreamWAV","AudioStreamOggVorbis","AudioStreamMP3"]:
				continue
			if ResourceLoader.exists(path,"AudioStream"):
				var stream = ResourceLoader.load(path,"AudioStream")
				if stream is AudioStream and stream.get_length()>0.0:
					loaded.append(path)
		if not loaded.is_empty():
			recordings[id] = {"paths":loaded,"credit":validated[id].credit}
	return recordings


# Godot 4.6 PCK format v3, ordinary relative, unencrypted entries only.
# Inspect member names before mounting: no project/script/scene/other file
# can be supplied by this audio-only mount, even with a matching digest.
static func audio_pack_members() -> Dictionary:
	var file := FileAccess.open(PACK,FileAccess.READ)
	if not file or file.get_length()<44 or file.get_length()>32*1024*1024:
		return {}
	if file.get_buffer(4).get_string_from_ascii()!="GDPC" or file.get_32()!=3:
		return {}
	if file.get_32()!=4 or file.get_32()!=6 or file.get_32()!=3 or file.get_32()!=2:
		return {}
	var data_start := file.get_64()
	var index_at := file.get_64()
	if data_start<40 or index_at<data_start or index_at>file.get_length()-4:
		return {}
	file.seek(index_at)
	var count := file.get_32()
	if count<1 or count>512:
		return {}
	var seen := {}
	for n in count:
		if file.get_position()>file.get_length()-4:
			return {}
		var width := file.get_32()
		if width<4 or width>1024 or width%4!=0 or file.get_position()>file.get_length()-width-36:
			return {}
		var raw := file.get_buffer(width)
		var zero := raw.find(0)
		if zero>=0:
			for i in range(zero,width):
				if raw[i]!=0:
					return {}
			raw = raw.slice(0,zero)
		var path := raw.get_string_from_utf8()
		if path.is_empty() or path.contains("..") or path.contains("\\") or path.contains(":") or path.contains("//"):
			return {}
		var ext := path.get_extension()
		var imported := path.begins_with(".godot/imported/") and ext in ["sample","oggvorbisstr","mp3str"]
		var metadata := path.begins_with("owner_preview/audio/") and (ext in ["txt","pdf"] or (ext=="import" and path.trim_suffix(".import").get_extension() in ["wav","ogg","mp3"]))
		if not (imported or metadata) or seen.has(path) or FileAccess.file_exists("res://"+path):
			return {}
		seen[path] = true
		var offset := file.get_64()
		var bytes := file.get_64()
		file.get_buffer(16)
		if file.get_32()!=0 or offset<0 or bytes<1 or offset>index_at-data_start or bytes>index_at-data_start-offset:
			return {}
	return seen if file.get_position()==file.get_length() else {}
