extends RefCounted

# Exactly three historical nonmusic grid cues; current IDs and existing music
# remain untouched. Explicit source/asset candidate setup only, no startup hook.
const MANIFEST := "res://afterstorm/audio/current_grid_effects.json"
const IDS := ["grid.breaker","grid.relay","grid.toggle"]
const PublicRaw := preload("res://afterstorm/public_source_closure.gd")

static func git_blob(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	if context.start(HashingContext.HASH_SHA1)!=OK:return ""
	var header := ("blob %d"%bytes.size()).to_utf8_buffer()
	header.append(0)
	if context.update(header)!=OK or context.update(bytes)!=OK:return ""
	return context.finish().hex_encode()

static func install(bank: SoundBank, raw_source=null) -> bool:
	if raw_source!=null and not raw_source is PublicRaw:return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not parsed is Dictionary:return false
	var manifest: Dictionary=parsed
	if manifest.get("source_commit","")!="73a0bcfeb1a81918ac922349561c7493d3c4f55e" or manifest.get("source_manifest_git","")!="2c71b795638328ace0642d2bd51aaba967bffb56":return false
	var extra: Dictionary = manifest.get("sounds",{})
	var resources: Dictionary = manifest.get("resources",{})
	if extra.size()!=IDS.size() or resources.size()!=7:return false
	for id in IDS:
		if not extra.has(id):return false
		var entry: Dictionary=extra[id]
		if entry.get("bus","")!="SFX" or not entry.get("files") is Array or String(entry.get("credit","")).is_empty():return false
		for path in entry.files:
			if not resources.has(path):return false
			if not String(path).begins_with("res://afterstorm/audio/grid_"):return false
			if not ResourceLoader.exists(path,"AudioStream"):return false
			var pin: Dictionary = resources[path]
			var raw: PackedByteArray = raw_source.read(path,pin) if raw_source!=null else FileAccess.get_file_as_bytes(path)
			if raw.size()!=int(pin.get("bytes",-1)) or git_blob(raw)!=pin.get("git_blob",""):return false
	for id in IDS:
		if not bank.sounds.has(id):bank.sounds[id]=extra[id].duplicate(true)
	return true
