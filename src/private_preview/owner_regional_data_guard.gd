extends RefCounted

# Trusted build-time binding only. Never call with a catalog/path supplied by gameplay or a picker.
# Ordinary public binding is disabled. Do not retry a failed selected admission in-process.
enum Admission { NOT_REQUESTED, UNAVAILABLE, READY, HOLD }
static var attempted:=false
static var admitted:=false
static var accepted_pack_sha: String = ""
const MAX_BYTES:=128*1024*1024
const MAX_MEMBERS:=2048
const MAX_UIDS:=1024

static func fail(reason:String)->bool:
	push_error("REGIONAL_DATA_HOLD "+reason)
	return false

static func hex64(value:Variant)->bool:
	if not value is String or value.length()!=64:return false
	for c in value:
		if "0123456789abcdef".find(c)<0:return false
	return true

static func exact_int(value:Variant)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(int(value))==float(value)

static func digest(data:PackedByteArray,kind:HashingContext.HashType)->String:
	var h:=HashingContext.new()
	if h.start(kind)!=OK or h.update(data)!=OK:return ""
	return h.finish().hex_encode()

static func source_path(path:String)->bool:
	if not path.begins_with("res://") or path.contains("\\") or path.find(":",6)>=0:return false
	for component in path.substr(6).split("/",true):
		if component in ["",".",".."]:return false
	return true

static func trusted_input_path(path:String, extension:String, qa:bool)->bool:
	if path.get_extension()!=extension or path.contains("\\") or path.contains(".."):return false
	if qa:
		return OS.has_feature("editor") and OS.get_environment("LONESTAR_REGIONAL_GUARD_SYNTHETIC_QA")=="1" and path.begins_with("user://regional_guard_qa/")
	return path.begins_with("res://owner_preview/world/") and source_path(path)

static func basic_binding(b:Dictionary)->bool:
	if b.get("schema","")!="regional-data-guard-binding-v1":return false
	var qa:bool=b.get("synthetic_qa",false)==true
	if not trusted_input_path(str(b.get("pack_path","")),"pck",qa) or not trusted_input_path(str(b.get("catalog_path","")),"json",qa):return false
	if not hex64(b.get("pack_sha256")) or not hex64(b.get("catalog_sha256")):return false
	if not exact_int(b.get("pack_bytes")) or int(b.pack_bytes)<128 or int(b.pack_bytes)>MAX_BYTES:return false
	if not exact_int(b.get("member_count")) or int(b.member_count)<1 or int(b.member_count)>MAX_MEMBERS:return false
	if not exact_int(b.get("uid_count")) or int(b.uid_count)<1 or int(b.uid_count)>MAX_UIDS:return false
	var ns:=str(b.get("namespace",""))
	if not ns.begins_with("res://archive/") or not ns.ends_with("/") or not source_path(ns+"sentinel"):return false
	if not b.get("raw_models") is Dictionary or b.raw_models.is_empty():return false
	for path:String in b.raw_models:
		if not source_path(path) or not path.begins_with(ns) or path.get_extension()!="glb" or not hex64(b.raw_models[path]):return false
	var index:=str(b.get("index_path",""))
	return source_path(index) and index.begins_with(ns) and index.get_extension()=="json" and hex64(b.get("index_sha256")) and b.get("native_script_free_offline",false)==true

static func prepare(requested:bool,binding:Dictionary)->int:
	if not requested:return Admission.NOT_REQUESTED
	if attempted:
		return Admission.READY if admitted and accepted_pack_sha==binding.get("pack_sha256","") else Admission.HOLD
	if not basic_binding(binding):
		attempted=true
		fail("invalid trusted binding")
		return Admission.HOLD
	var pack:String=binding.pack_path
	var catalog:String=binding.catalog_path
	if not FileAccess.file_exists(pack) and not FileAccess.file_exists(catalog):
		attempted=true
		fail("selected data absent")
		return Admission.HOLD
	attempted=true
	if not FileAccess.file_exists(pack) or not FileAccess.file_exists(catalog):
		fail("partial selected data")
		return Admission.HOLD
	if not mount_exact(binding):return Admission.HOLD
	admitted=true
	accepted_pack_sha=binding.pack_sha256
	return Admission.READY

static func safe_member(path:String,b:Dictionary)->bool:
	if not source_path(path):return false
	if path==b.index_path or b.raw_models.has(path):return true
	if path.begins_with(b.namespace):return path.get_extension()=="import"
	if path.begins_with("res://.godot/imported/"):return path.get_extension() in ["scn","ctex","md5"]
	return false

static func inspect(b:Dictionary,expected:Dictionary)->Dictionary:
	var file:=FileAccess.open(b.pack_path,FileAccess.READ)
	if not file or file.get_length()!=int(b.pack_bytes):return {}
	if file.get_buffer(4).get_string_from_ascii()!="GDPC" or file.get_32()!=3:return {}
	if file.get_32()!=4 or file.get_32()!=6 or file.get_32()!=3 or file.get_32()!=2:return {}
	var base:=file.get_64()
	var at:=file.get_64()
	if base!=128 or at<base or at%32!=0 or at>file.get_length()-4:return {}
	file.seek(at)
	var count:=file.get_32()
	if count!=int(b.member_count) or expected.size()!=count:return {}
	var seen:Dictionary={}
	var folded:Dictionary={}
	var spans:Array=[]
	for i in count:
		if file.get_position()>file.get_length()-4:return {}
		var width:=file.get_32()
		if width<4 or width>4096 or width%4!=0 or file.get_position()>file.get_length()-width-36:return {}
		var raw:=file.get_buffer(width)
		var zero:=raw.find(0)
		var length:=width if zero<0 else zero
		if length<=0 or width-length!=(4-length%4)%4:return {}
		if zero>=0:
			for j in range(zero,width):
				if raw[j]!=0:return {}
		var clean:=raw.slice(0,length)
		var rel:=clean.get_string_from_utf8()
		if rel.to_utf8_buffer()!=clean:return {}
		var path:="res://"+rel
		if not safe_member(path,b) or folded.has(path.to_lower()) or not expected.has(path):return {}
		var offset:=file.get_64()+base
		var size:=file.get_64()
		var md5:=file.get_buffer(16).hex_encode()
		var flags:=file.get_32()
		var row=expected[path]
		if not row is Dictionary or not exact_int(row.get("offset")) or not exact_int(row.get("bytes")) or not hex64(row.get("sha256")):return {}
		if flags!=0 or offset<base or offset%32!=0 or size<=0 or offset+size>at or offset!=int(row.offset) or size!=int(row.bytes) or md5!=row.get("md5",""):return {}
		folded[path.to_lower()]=true
		seen[path]=true
		spans.append([offset,offset+size])
		var next:=file.get_position()
		file.seek(offset)
		var bytes:=file.get_buffer(size)
		if bytes.size()!=size or digest(bytes,HashingContext.HASH_SHA256)!=row.sha256 or digest(bytes,HashingContext.HASH_MD5)!=md5:return {}
		file.seek(next)
	spans.sort_custom(func(a,b):return a[0]<b[0])
	for i in range(1,spans.size()):
		if spans[i][0]<spans[i-1][1]:return {}
	if file.get_position()!=file.get_length():return {}
	return seen

static func bytes_at(file:FileAccess,row:Dictionary)->PackedByteArray:
	file.seek(int(row.offset))
	return file.get_buffer(int(row.bytes))

static func occupied(path:String)->bool:
	if FileAccess.file_exists(path) or ResourceLoader.exists(path):return true
	var folder:=path.get_base_dir()
	var lower:=path.get_file().to_lower()
	if DirAccess.dir_exists_absolute(folder):
		for entry in DirAccess.get_files_at(folder):
			if entry.to_lower()==lower:return true
		for entry in ResourceLoader.list_directory(folder):
			if entry.to_lower()==lower:return true
	return false

static func mount_exact(b:Dictionary)->bool:
	var version:=Engine.get_version_info()
	if version.major!=4 or version.minor!=6 or version.patch!=3 or not str(version.hash).begins_with("7d41c59c4"):return fail("wrong engine")
	if FileAccess.get_sha256(b.catalog_path)!=b.catalog_sha256 or FileAccess.get_sha256(b.pack_path)!=b.pack_sha256:return fail("immutable catalog/pack SHA")
	var data=JSON.parse_string(FileAccess.get_file_as_string(b.catalog_path))
	if not data is Dictionary or data.get("schema","")!="regional-data-guard-catalog-v1" or data.get("pack_sha256","")!=b.pack_sha256 or not exact_int(data.get("pack_bytes")) or int(data.pack_bytes)!=int(b.pack_bytes):return fail("catalog identity")
	if not data.get("members") is Dictionary or not data.get("uids") is Dictionary or data.uids.size()!=int(b.uid_count):return fail("catalog schema")
	var rows:Dictionary=data.members
	var seen:=inspect(b,rows)
	if seen.size()!=int(b.member_count):return fail("strict exact member directory and SHA")
	var f:=FileAccess.open(b.pack_path,FileAccess.READ)
	if not f:return fail("pack read")
	var used:Dictionary={}
	var ids:Dictionary={}
	var aliases:Dictionary={}
	var targets:Dictionary={}
	var alias_types:Dictionary={}
	for token:String in data.uids:
		var alias:String=data.uids[token]
		var id:=ResourceUID.text_to_id(token)
		if id==ResourceUID.INVALID_ID or ResourceUID.id_to_text(id)!=token or ids.has(id) or aliases.has(alias.to_lower()) or not alias.begins_with(b.namespace) or not seen.has(alias+".import"):return fail("canonical UID alias")
		if ResourceUID.has_id(id) or occupied(alias):return fail("occupied base UID or alias")
		var cfg:=ConfigFile.new()
		if cfg.parse(bytes_at(f,rows[alias+".import"]).get_string_from_utf8())!=OK:return fail("import sidecar")
		var target:String=cfg.get_value("remap","path","")
		var typ:String=cfg.get_value("remap","type","")
		if cfg.get_value("remap","uid","")!=token or not target.begins_with("res://.godot/imported/") or not seen.has(target) or targets.has(target):return fail("exact native remap")
		if not ((typ=="PackedScene" and alias.get_extension()=="glb" and target.get_extension()=="scn") or (typ=="CompressedTexture2D" and alias.get_extension() in ["png","jpg","jpeg","webp"] and target.get_extension()=="ctex")):return fail("native type")
		var magic:=bytes_at(f,rows[target]).slice(0,4).get_string_from_ascii()
		if (typ=="PackedScene" and magic not in ["RSRC","RSCC"]) or (typ=="CompressedTexture2D" and magic!="GST2"):return fail("native resource magic")
		ids[id]=alias
		aliases[alias.to_lower()]=id
		alias_types[alias]=typ
		targets[target]=typ
		used[alias+".import"]=true
		used[target]=true
		if b.raw_models.has(alias):
			if typ!="PackedScene" or not seen.has(alias) or rows[alias].sha256!=b.raw_models[alias]:return fail("raw original pin")
			var native: String="res://.godot/imported/"+alias.get_file()+"-"+alias.md5_text()+".scn"
			var stamp:=native.get_basename()+".md5"
			if target!=native or not seen.has(stamp) or cfg.get_value("deps","source_file","")!=alias or cfg.get_value("deps","dest_files",[])!=[native]:return fail("full original import route")
			var checks:=bytes_at(f,rows[stamp]).get_string_from_utf8().replace("\r","").split("\n")
			if not ('source_md5="%s"'%rows[alias].md5) in checks or not ('dest_md5="%s"'%rows[native].md5) in checks:return fail("source/native MD5 stamp")
			used[alias]=true
			used[stamp]=true
		elif seen.has(alias):return fail("unexpected raw original")
	for raw:String in b.raw_models:
		if not used.has(raw):return fail("missing required raw original")
	if not seen.has(b.index_path) or rows[b.index_path].sha256!=b.index_sha256:return fail("original index pin")
	var index=JSON.parse_string(bytes_at(f,rows[b.index_path]).get_string_from_utf8())
	if not index is Dictionary:return fail("original index data")
	used[b.index_path]=true
	if used.size()!=seen.size():return fail("orphan or unexpected member")
	for path:String in seen:
		if not used.has(path) or occupied(path):return fail("occupied or orphan member "+path)
	f.close()
	if not ProjectSettings.load_resource_pack(b.pack_path,false):return fail("non-replacing mount")
	# Post-mount failures are terminal for this process; caller must stop before Game.
	for path:String in seen:
		var mounted:=FileAccess.open(path,FileAccess.READ)
		if not mounted or mounted.get_length()!=int(rows[path].bytes) or FileAccess.get_sha256(path)!=rows[path].sha256:return fail("mounted member bytes")
	for id:int in ids:
		var alias:String=ids[id]
		var side:=ConfigFile.new()
		if side.load(alias+".import")!=OK or ResourceUID.text_to_id(side.get_value("remap","uid",""))!=id:return fail("mounted alias UID")
		if ResourceUID.has_id(id):
			if ResourceUID.get_id_path(id)!=alias:return fail("mounted UID conflict")
		else:ResourceUID.add_id(id,alias)
		if not ResourceUID.has_id(id) or ResourceUID.get_id_path(id)!=alias:return fail("mounted UID readback")
		var typ:String=side.get_value("remap","type","")
		if not ResourceLoader.exists(alias,"PackedScene" if typ=="PackedScene" else "Texture2D"):return fail("mounted native resource unavailable")
		if not b.raw_models.has(alias) and FileAccess.file_exists(alias):return fail("unexpected mounted raw source")
	# No eager instantiation. The immutable trusted offline catalog separately
	# attests native script-free PackedScenes; runtime rejects any external
	# dependency outside the exact registered texture aliases.
	for alias:String in alias_types:
		var deps:=ResourceLoader.get_dependencies(alias)
		if alias_types[alias]=="CompressedTexture2D" and not deps.is_empty():return fail("unexpected texture dependency")
		for dependency:String in deps:
			var path: String=""
			var token: String=""
			for field in dependency.split("::"):
				if field.begins_with("res://"):path=field
				elif field.begins_with("uid://"):token=field
			if not token.is_empty():
				var dep_id:=ResourceUID.text_to_id(token)
				if not ids.has(dep_id):return fail("unexpected dependency UID")
				var mapped:String=ids[dep_id]
				if not path.is_empty() and path!=mapped:return fail("dependency UID/path mismatch")
				path=mapped
			if alias_types.get(path,"")!="CompressedTexture2D":return fail("external script/scene or unknown dependency")
	print("REGIONAL_DATA_READY exact_members=",seen.size()," exact_uids=",ids.size())
	return true
