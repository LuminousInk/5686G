extends RefCounted
# Explicit private native-cache gate. No editor import or foreign class/UID cache.
# No current native proof until actual ResourceLoader smoke + regional runtime.
const FEATURE := "application/config/owner_private_metroplex_forecourts_cache"
const BASE := "ed060624572aa10652a52bdb2c2e41f94758b035"
const CACHE_MANIFEST := "res://owner_preview/owner_regional_cache/cache_manifest.json"
const CACHE_SHA := "f27c99fd8f9aa81fbaa960cd9d84a2b69e81f1303e119a049b3c7544dfcaab5a"
const LAYOUT_MANIFEST := "res://owner_preview/owner_regional_cache/layout_manifest.json"
const LAYOUT_SHA := "e528896e213e4f364c37861e85fbb7661a0a504905030418093b6dbcdb4a7af2"
const COUNTS := {"metroplex":293,"forecourts":259}
const CORE_MANIFEST := "res://owner_preview/owner_regional_cache/core_imports.json"
const CORE_SHA := "4d13a41d1d9a87d8f352b9566201d37a5a8e035f26311a74e9fbc546893dd974"
const SIZES := {"metroplex":72903072,"forecourts":49887915}

static func enabled() -> bool:
	return bool(ProjectSettings.get_setting(FEATURE,false))

static func hold(reason: String) -> Dictionary:
	push_error("OWNER_REGION_CACHE_HOLD "+reason)
	return {"enabled":true,"ready":false,"error":reason,"rows":{}}

static func safe_relative(path: String, prefix: String) -> bool:
	return path.begins_with(prefix) and not path.contains("..") and not path.contains("\\") and not path.contains(":") and not path.contains("//")

static func prepare() -> Dictionary:
	if not enabled():
		return {"enabled":false,"ready":true,"error":"","rows":{}}
	if FileAccess.get_sha256(CACHE_MANIFEST)!=CACHE_SHA or FileAccess.get_sha256(LAYOUT_MANIFEST)!=LAYOUT_SHA:
		return hold("exact 552 cache and 127 layout manifest byte pins")
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(CACHE_MANIFEST))
	var lay: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_MANIFEST))
	if not m is Dictionary or not lay is Dictionary:
		return hold("manifest parse")
	if m.get("base","")!=BASE or lay.get("source_commit","")!=BASE or m.get("engine","")!="4.6.3.stable.official.7d41c59c4":
		return hold("source provenance")
	var ver := Engine.get_version_info()
	if ver.major!=4 or ver.minor!=6 or ver.patch!=3 or not str(ver.hash).begins_with("7d41c59c4"):
		return hold("actual native engine")
	if m.get("regions",{}).size()!=2 or lay.get("files",{}).size()!=127:
		return hold("exact role/file scope")
	for rel: String in lay.files:
		if not safe_relative(rel,"archive/metroplex/") and not safe_relative(rel,"archive/forecourts/"):
			return hold("layout namespace "+rel)
		if FileAccess.get_sha256("res://"+rel)!=lay.files[rel].sha256:
			return hold("actual original layout/script/collision "+rel)
	var pending: Dictionary = {}
	var rows: Dictionary = {}
	for region: String in COUNTS:
		var block: Dictionary = m.regions.get(region,{})
		if block.get("entries",[]).size()!=COUNTS[region] or int(block.get("verified_rows",-1))!=COUNTS[region] or int(block.get("cache_dest_bytes",-1))!=SIZES[region]:
			return hold("complete exact regional resource set "+region)
		for row: Array in block.entries:
			if row.size()!=12:
				return hold("unexpected cache row schema")
			var rel: String = row[0]
			var dest: String = row[4]
			var md: String = row[7]
			if not safe_relative(rel,"archive/"+region+"/") or not safe_relative(dest,".godot/imported/") or not safe_relative(md,".godot/imported/"):
				return hold("actual file namespace "+rel)
			var source := "res://"+rel
			var side := source+".import"
			if rows.has(source) or FileAccess.get_sha256(source)!=row[1] or FileAccess.get_sha256(side)!=row[2] or FileAccess.get_sha256("res://"+dest)!=row[5] or FileAccess.get_sha256("res://"+md)!=row[8]:
				return hold("raw, import sidecar, dest, md5 byte identity "+rel)
			if FileAccess.get_md5(source)!=row[9] or FileAccess.get_md5("res://"+dest)!=row[10]:
				return hold("actual original/import cache MD5 "+rel)
			var cfg := ConfigFile.new()
			if cfg.load(side)!=OK or cfg.get_value("remap","uid","")!=row[3] or cfg.get_value("deps","source_file","")!=source or cfg.get_value("deps","dest_files",[])!=["res://"+dest]:
				return hold("exact original import route "+rel)
			var expected_type := "PackedScene" if rel.ends_with(".glb") else "CompressedTexture2D"
			if cfg.get_value("remap","type","")!=expected_type:
				return hold("actual imported resource type "+rel)
			var uid := ResourceUID.text_to_id(row[3])
			if uid==ResourceUID.INVALID_ID or pending.has(uid):
				return hold("duplicate/bad UID within selected exact set "+rel)
			if ResourceUID.has_id(uid) and ResourceUID.get_id_path(uid)!=source:
				return hold("actual UID conflict "+rel+" with "+ResourceUID.get_id_path(uid))
			pending[uid]=source
			rows[source]={"type":expected_type,"region":region,"cache_path":"res://"+dest,"deps":row[11],"uid":row[3]}
	if rows.size()!=552 or pending.size()!=552:
		return hold("exact full regional map")
	if FileAccess.get_sha256(CORE_MANIFEST)!=CORE_SHA:
		return hold("exact materializer-generated current core import receipt")
	var core: Variant = JSON.parse_string(FileAccess.get_file_as_string(CORE_MANIFEST))
	if not core is Array or core.size()!=10:
		return hold("exact ten core material import records")
	for r: Array in core:
		if r.size()!=12:
			return hold("core import row shape")
		var source: String = "res://"+r[0]
		if not (safe_relative(r[0],"rendering/materials/") or safe_relative(r[0],"world/materials/")) or not safe_relative(r[4],".godot/imported/") or not safe_relative(r[7],".godot/imported/"):
			return hold("core import namespace "+source)
		if FileAccess.get_sha256(source)!=r[1] or FileAccess.get_sha256(source+".import")!=r[2] or FileAccess.get_sha256("res://"+r[4])!=r[5] or FileAccess.get_sha256("res://"+r[7])!=r[8] or FileAccess.get_md5(source)!=r[9] or FileAccess.get_md5("res://"+r[4])!=r[10]:
			return hold("actual immutable core import bytes "+source)
		var config := ConfigFile.new()
		if config.load(source+".import")!=OK or config.get_value("remap","uid","")!=r[3] or config.get_value("deps","source_file","")!=source or config.get_value("deps","dest_files",[])!=["res://"+r[4]]:
			return hold("actual core source remap "+source)
		var core_uid := ResourceUID.text_to_id(r[3])
		if core_uid==ResourceUID.INVALID_ID or pending.has(core_uid) or (ResourceUID.has_id(core_uid) and ResourceUID.get_id_path(core_uid)!=source):
			return hold("actual core UID conflict "+source)
		pending[core_uid]=source
	for source: String in rows:
		for dep: String in rows[source].deps:
			if not rows.has("res://"+dep) or rows["res://"+dep].region!=rows[source].region:
				return hold("actual source scene texture dependency missing "+dep)
	# All validation complete before changing any in-process mapping.
	var added := 0
	for uid: int in pending:
		if not ResourceUID.has_id(uid):
			ResourceUID.add_id(uid,pending[uid])
			added += 1
		if ResourceUID.get_id_path(uid)!=pending[uid]:
			return hold("actual UID readback mismatch "+pending[uid])
	print("OWNER_REGION_CACHE_UID_PASS exact 552 regional plus ten core verified source and dest mappings; newly added=",added,", no whole foreign registry")
	return {"enabled":true,"ready":true,"error":"","rows":rows,"added":added}
