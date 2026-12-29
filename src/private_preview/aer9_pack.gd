extends RefCounted
# Exact owner-only source visual from the previously prepared project resource pack.
const PATH := "res://owner_preview/weapons/aer9-source.pck"
const SHA := "71a1480c190a595ed73ababc8f7d9b01071ebb52f4a3bca28e452fd06ad87f4b"
const SCENE := "res://assets/aer9-1k.glb"
static var checked := false
static var loaded := false

static func mount() -> bool:
	if checked:
		return loaded
	checked = true
	if not (OS.has_feature("owner_preview") or (DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_PRIVATE_AER9")=="1")):
		return false
	if not FileAccess.file_exists(PATH) or FileAccess.get_sha256(PATH)!=SHA:
		return false
	if ResourceLoader.exists(SCENE):
		return false # Never shadow an existing stock source.
	if not ProjectSettings.load_resource_pack(PATH,false):
		print("PRIVATE_AER9_HOLD resource pack extension")
		return false
	# Register only missing exact texture UID references from the prepared pack.
	var dir := "res://assets/"
	for file in DirAccess.get_files_at(dir):
		if not file.begins_with("aer9-1k") or not file.ends_with(".import") or file.ends_with(".glb.import"):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(dir+file)!=OK:
			continue
		var uid := ResourceUID.text_to_id(cfg.get_value("remap","uid",""))
		var texture := dir+file.trim_suffix(".import")
		if uid!=ResourceUID.INVALID_ID and not ResourceUID.has_id(uid) and ResourceLoader.exists(texture):
			ResourceUID.add_id(uid,texture)
	loaded = ResourceLoader.exists(SCENE,"PackedScene")
	print("PRIVATE_AER9_PACK ", "PASS" if loaded else "HOLD")
	return loaded
