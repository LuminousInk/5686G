extends SceneTree

# Detached harmless synthetic fixture. Never runs in the game or uses original art.
const Guard=preload("res://private_preview/owner_regional_data_guard.gd")
const ROOT:="user://regional_guard_qa/"
const PACK:=ROOT+"synthetic.pck"
const CATALOG:=ROOT+"catalog.json"
const SOURCE:="res://archive/qa_regional_guard/marker.glb"
const INDEX:="res://archive/qa_regional_guard/index.json"
var passed:=0
var failed:=0
func _initialize()->void:
	run.call_deferred()
func gate(ok:bool,label:String)->bool:
	print("REGIONAL_GUARD_QA ","PASS " if ok else "FAIL ",label)
	if ok:passed+=1
	else:failed+=1
	return ok
func finish(mode:String)->void:
	print("REGIONAL_GUARD_QA_RESULT mode=",mode," passed=",passed," failed=",failed)
	quit(2 if failed else 0)
func sha(bytes:PackedByteArray)->String:
	return Guard.digest(bytes,HashingContext.HASH_SHA256)
func md5(bytes:PackedByteArray)->String:
	return Guard.digest(bytes,HashingContext.HASH_MD5)
func write(path:String,bytes:PackedByteArray)->bool:
	if FileAccess.file_exists(path):return false
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f:return false
	f.store_buffer(bytes)
	f.close()
	return FileAccess.get_sha256(path)==sha(bytes)
func pad(file:FileAccess,n:int)->void:
	var bytes:=PackedByteArray()
	bytes.resize((n-file.get_position()%n)%n)
	file.store_buffer(bytes)
func synthetic_glb()->PackedByteArray:
	var json:PackedByteArray=JSON.stringify({"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":"SyntheticNode"}]}).to_utf8_buffer()
	while json.size()%4!=0:json.append(32)
	var result:=PackedByteArray()
	result.resize(20)
	result.encode_u32(0,0x46546c67)
	result.encode_u32(4,2)
	result.encode_u32(8,20+json.size())
	result.encode_u32(12,json.size())
	result.encode_u32(16,0x4e4f534a)
	result.append_array(json)
	return result
func synthetic_scene()->PackedByteArray:
	var node:=Node3D.new()
	node.name="SyntheticNode"
	var scene:=PackedScene.new()
	if scene.pack(node)!=OK:
		node.free()
		return PackedByteArray()
	node.free()
	var path:=ROOT+"synthetic-source.scn"
	if FileAccess.file_exists(path) or ResourceSaver.save(scene,path)!=OK:return PackedByteArray()
	return FileAccess.get_file_as_bytes(path)
func make_pck(members:Dictionary)->Dictionary:
	if FileAccess.file_exists(PACK):return {}
	var f:=FileAccess.open(PACK,FileAccess.WRITE)
	if not f:return {}
	f.store_buffer("GDPC".to_ascii_buffer())
	for x in [3,4,6,3,2]:f.store_32(x)
	f.store_64(128)
	f.store_64(0)
	var padding:=PackedByteArray()
	padding.resize(128-f.get_position())
	f.store_buffer(padding)
	var names:Array=members.keys()
	names.sort()
	var rows:Dictionary={}
	for path:String in names:
		pad(f,32)
		var data:PackedByteArray=members[path]
		rows[path]={"offset":f.get_position(),"bytes":data.size(),"sha256":sha(data),"md5":md5(data)}
		f.store_buffer(data)
	pad(f,32)
	var table:=f.get_position()
	f.store_32(names.size())
	for path:String in names:
		var raw:=path.substr(6).to_utf8_buffer()
		var extra:=(4-raw.size()%4)%4
		f.store_32(raw.size()+extra)
		f.store_buffer(raw)
		var zeros:=PackedByteArray()
		zeros.resize(extra)
		f.store_buffer(zeros)
		var row:Dictionary=rows[path]
		f.store_64(int(row.offset)-128)
		f.store_64(int(row.bytes))
		f.store_buffer(str(row.md5).hex_decode())
		f.store_32(0)
	var size:=f.get_position()
	f.seek(32)
	f.store_64(table)
	f.close()
	return {"rows":rows,"bytes":size,"sha256":FileAccess.get_sha256(PACK)}
func run()->void:
	var mode:=OS.get_environment("REGIONAL_GUARD_QA_MODE")
	var scratch:=OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not gate(OS.has_feature("editor") and OS.get_environment("LONESTAR_REGIONAL_GUARD_SYNTHETIC_QA")=="1" and not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/") and mode in ["off","missing","partial","corrupt","uid_conflict","occupied","forbidden","bad_stamp","bad_uid","positive"],"explicit isolated synthetic mode/profile"):
		finish(mode);return
	if mode=="off":
		gate(Guard.prepare(false,{})==Guard.Admission.NOT_REQUESTED and not Guard.attempted and not FileAccess.file_exists(SOURCE),"default off no access or mount")
		finish(mode);return
	if not gate(not DirAccess.dir_exists_absolute(ROOT) and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))==OK,"fresh synthetic data directory"):
		finish(mode);return
	var token:=ResourceUID.id_to_text(1234567890123)
	var id:=ResourceUID.text_to_id(token)
	if not gate(id==1234567890123 and not ResourceUID.has_id(id),"fresh synthetic canonical UID"):
		finish(mode);return
	var raw:=synthetic_glb()
	var native:=synthetic_scene()
	if not gate(not native.is_empty(),"actual harmless PackedScene native data"):
		finish(mode);return
	var target:="res://.godot/imported/"+SOURCE.get_file()+"-"+SOURCE.md5_text()+".scn"
	var stamp:=target.get_basename()+".md5"
	var side:="[remap]\n\nimporter=\"scene\"\ntype=\"PackedScene\"\nuid=\"%s\"\npath=\"%s\"\n\n[deps]\n\nsource_file=\"%s\"\ndest_files=[\"%s\"]\n"%[token,target,SOURCE,target]
	var stamp_text:="source_md5=\"%s\"\ndest_md5=\"%s\"\n"%[md5(raw),md5(native)]
	if mode=="bad_stamp":stamp_text="source_md5=\"00000000000000000000000000000000\"\ndest_md5=\"%s\"\n"%md5(native)
	var index:=JSON.stringify({"fixture":"synthetic_marker_only"}).to_utf8_buffer()
	var members:Dictionary={}
	members[SOURCE]=raw
	members[SOURCE+".import"]=side.to_utf8_buffer()
	members[target]=native
	members[stamp]=stamp_text.to_utf8_buffer()
	members[INDEX]=index
	if mode=="forbidden":members["res://qa_forbidden.gd"]="# Harmless negative test, never mounted.".to_utf8_buffer()
	var packed:=make_pck(members)
	if not gate(not packed.is_empty(),"actual exact synthetic PCK written"):
		finish(mode);return
	var aliases:Dictionary={}
	aliases["uid://invalid_token" if mode=="bad_uid" else token]=SOURCE
	var catalog:=JSON.stringify({"schema":"regional-data-guard-catalog-v1","pack_sha256":packed.sha256,"pack_bytes":packed.bytes,"members":packed.rows,"uids":aliases}).to_utf8_buffer()
	var raw_models:Dictionary={}
	raw_models[SOURCE]=sha(raw)
	var binding={"schema":"regional-data-guard-binding-v1","synthetic_qa":true,"pack_path":PACK,"catalog_path":CATALOG,"pack_sha256":packed.sha256,"catalog_sha256":sha(catalog),"pack_bytes":packed.bytes,"member_count":members.size(),"uid_count":1,"namespace":"res://archive/qa_regional_guard/","raw_models":raw_models,"index_path":INDEX,"index_sha256":sha(index),"native_script_free_offline":true}
	# Missing branch uses no pack/catalog at their fixed paths. Move the
	# synthetic generated pack into a separate QA name only within this profile.
	if mode=="missing":
		if not gate(DirAccess.rename_absolute(ProjectSettings.globalize_path(PACK),ProjectSettings.globalize_path(ROOT+"unused.pck"))==OK,"synthetic optional pack absent"):
			finish(mode);return
	elif mode!="partial":
		if not gate(write(CATALOG,catalog),"exact synthetic trusted catalog"):
			finish(mode);return
	if mode=="corrupt":
		var f:=FileAccess.open(PACK,FileAccess.READ_WRITE)
		if not gate(f!=null,"synthetic corrupt control"):
			finish(mode);return
		f.seek(f.get_length()-1)
		var last:=f.get_8()
		f.seek(f.get_length()-1)
		f.store_8(last^1)
		f.close()
	if mode=="uid_conflict":ResourceUID.add_id(id,"res://qa_regional_guard_collision_sentinel.txt")
	if mode=="occupied" and not gate(FileAccess.file_exists(INDEX),"external isolated fixture occupied original index control"):
		finish(mode);return
	var admission:=Guard.prepare(true,binding)
	if mode=="positive":
		if gate(admission==Guard.Admission.READY and Guard.admitted,"exact positive native mount"):
			var scene:=ResourceLoader.load(SOURCE,"PackedScene") as PackedScene
			if gate(scene!=null and scene.resource_path==SOURCE,"actual synthetic native resource"):
				var instance:=scene.instantiate()
				gate(instance is Node3D and instance.name=="SyntheticNode" and instance.get_script()==null,"actual harmless script-free scene")
				instance.free()
			gate(ResourceUID.get_id_path(id)==SOURCE and FileAccess.get_sha256(SOURCE)==sha(raw),"exact native UID and raw data readback")
			gate(Guard.prepare(true,binding)==Guard.Admission.READY,"idempotent exact requested pack")
	elif mode=="missing":
		gate(admission==Guard.Admission.HOLD and Guard.attempted and not Guard.admitted and not FileAccess.file_exists(SOURCE),"explicit selected missing fail-closed")
		gate(DirAccess.rename_absolute(ProjectSettings.globalize_path(ROOT+"unused.pck"),ProjectSettings.globalize_path(PACK))==OK and write(CATALOG,catalog),"synthetic missing files restored after refusal")
		gate(Guard.prepare(true,binding)==Guard.Admission.HOLD and not FileAccess.file_exists(SOURCE),"selected missing refuses in-process retry")
	else:
		gate(admission==Guard.Admission.HOLD and Guard.attempted and not Guard.admitted,"exact negative fail-closed")
		gate(not FileAccess.file_exists(SOURCE),"no selected raw data mounted")
		if mode=="uid_conflict":
			gate(ResourceUID.get_id_path(id)=="res://qa_regional_guard_collision_sentinel.txt","existing UID unchanged")
		else:
			gate(not ResourceUID.has_id(id),"no new UID")
		if mode=="partial":
			gate(write(CATALOG,catalog),"synthetic repair after refusal")
		gate(Guard.prepare(true,binding)==Guard.Admission.HOLD and not FileAccess.file_exists(SOURCE),"no retry after refusal")
	finish(mode)
