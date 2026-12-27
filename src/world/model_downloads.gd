extends RefCounted

# Optional direct path for the owner's existing ZIPs, with no repacking tool.
# Both paths start with the same 81 slots. In direct mode, the index is
# optional metadata. The download set itself determines what can be read.
const SetData = preload("res://world/download_set.gd")
const Repairs = preload("res://world/model_repairs.gd")
const INDEX := "Lone-Star-81-Downloaded-Asset-Index.json"
# World-space rest bounds measured from all weighted vertices in the original
# skins. AABB on a raw skinned mesh is in pre-bind coordinates.
const REST := {
	9:[-4.487,-1.4783,-.4989,12.6502,3.13,1.2219],
	16:[-3.507,-3.8701,-12.0449,6.6489,7.3643,24.1017],
	19:[-.4476,.003,-.1134,.8953,1.3409,.2877],
	24:[-.55,-.0001,-.3481,1.0999,2.1232,.6511],
	25:[-.314,-.007,-.232,.582,1.587,.374],
	27:[-1.2762,-.8416,.2504,2.5525,2.6762,3.1744],
	29:[-.1898,-.0048,-1.0065,.3795,.8275,1.4333],
	31:[-8.373,.031,-2.6107,16.7459,19.5579,4.6066],
	32:[-1.0516,-.0185,-2.0527,2.1032,1.2723,3.1527],
	35:[-37.0215,-.0031,-12.9901,73.7146,96.9424,26.9719],
	36:[-57.5391,.0255,-31.1521,114.0455,77.4314,71.6974],
	43:[-389.3056,-1.0245,-325.6286,777.7347,374.0532,535.9307],
	57:[-3.78,-.1642,-2.67,12.21,16.09,5.6],
	80:[-1.4946,-.1157,-1.203,2.244,.9027,2.1877]}
static var checked_zips := {}


static func metadata(folder: String) -> Dictionary:
	var path := folder.path_join(INDEX)
	if not FileAccess.file_exists(path):
		return {}
	var source := FileAccess.open(path,FileAccess.READ)
	if not source or source.get_length()>2000000:
		return {}
	var doc: Variant = JSON.parse_string(source.get_as_text())
	if not doc is Dictionary or not doc.get("models") is Array:
		return {}
	var by_file := {}
	for entry: Variant in doc.models:
		if entry is Dictionary and entry.get("source_sha256") is String:
			by_file[String(entry.source_sha256).sha256_text()] = entry
	return by_file


static func candidates(folder: String) -> Array[String]:
	var result: Array[String] = []
	if not DirAccess.dir_exists_absolute(folder):
		return result
	for name: String in DirAccess.get_files_at(folder):
		if name.get_extension().to_lower()!="zip":
			continue
		var path := folder.path_join(name)
		var file := FileAccess.open(path,FileAccess.READ)
		if file and SetData.ARCHIVES.has(file.get_length()):
			result.append(path)
	return result


static func approved(path: String) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if not file:
		return false
	var size := file.get_length()
	file.close()
	if not SetData.ARCHIVES.has(size):
		return false
	var stamp := FileAccess.get_modified_time(path)
	if checked_zips.has(path) and checked_zips[path]==[size,stamp]:
		return true
	var digest := FileAccess.get_sha256(path)
	if digest.is_empty() or digest.sha256_text()!=SetData.ARCHIVES[size]:
		return false
	checked_zips[path] = [size,stamp]
	return true


static func scan(path: String,details: Dictionary,rows: Dictionary) -> void:
	if not approved(path):
		return
	var reader := ZIPReader.new()
	if reader.open(path)!=OK:
		return
	for member: String in reader.get_files():
		if member.get_extension().to_lower()!="glb":
			continue
		var key := member.get_file().sha256_text().left(20)
		var spec: Array = SetData.MEMBERS.get(key,[])
		if spec.is_empty() or rows.has(spec[0]):
			continue
		var info: Dictionary = details.get(spec[2],{})
		var label := member.get_file().get_basename().replace("-"," ").capitalize()
		rows[spec[0]] = {"name":str(info.get("title",label)),"zip":path,"member":member,
			"bytes":spec[1],"selector":spec[2],"path":path.get_file()+"#"+member,
			"creator":str(info.get("source_creator","")),"license":str(info.get("listing_license",""))}
	reader.close()


static func discover(folder: String) -> Dictionary:
	var rows := {}
	var details := metadata(folder)
	for path: String in candidates(folder):
		scan(path,details,rows)
	return rows


static func payload(row: Dictionary) -> PackedByteArray:
	var path: String = row.zip
	if not approved(path):
		return PackedByteArray()
	var reader := ZIPReader.new()
	if reader.open(path)!=OK:
		return PackedByteArray()
	var raw := reader.read_file(row.member)
	reader.close()
	if raw.size()!=row.bytes or raw.size()<28 or raw.decode_u32(0)!=0x46546c67:
		return PackedByteArray()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(raw)
	if h.finish().hex_encode().sha256_text()!=row.selector:
		return PackedByteArray()
	return raw


static func bounds(instance: Node3D,slot: int) -> Array:
	if REST.has(slot):
		return REST[slot]
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for part: MeshInstance3D in instance.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:
			continue
		var transform := part.transform
		var ancestor := part.get_parent()
		while ancestor:
			if ancestor is Node3D:
				transform = ancestor.transform*transform
			ancestor = ancestor.get_parent()
		for i: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var positions: PackedVector3Array = transform*vertices
			for point: Vector3 in positions:
				lo = lo.min(point)
				hi = hi.max(point)
	if not lo.is_finite():
		return []
	var span := hi-lo
	return [lo.x,lo.y,lo.z,span.x,span.y,span.z]


static func scene(slot: int,row: Dictionary) -> PackedScene:
	var data := payload(row)
	if data.is_empty():
		push_warning("Invalid local archive or model in slot "+str(slot))
		return null
	var end := 20+data.decode_u32(12)
	if end>data.size()-8:
		return null
	var doc: Variant = JSON.parse_string(data.slice(20,end).get_string_from_utf8())
	if not doc is Dictionary:
		return null
	# Only buffers and textures embedded inside the verified file are allowed.
	for kind: String in ["buffers","images"]:
		for item: Dictionary in doc.get(kind,[]):
			if item.has("uri") and not String(item.uri).begins_with("data:"):
				return null
	if slot in [25,57]:
		data = Repairs.new().apply(slot,data,doc)
	var importer := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	if importer.append_from_buffer(data,"",state)!=OK:
		return null
	var asset := importer.generate_scene(state) as Node3D
	if not asset:
		return null
	for child: Node in asset.find_children("*","",true,false):
		if not child.owner:
			child.owner = asset
	if not row.has("bounds"):
		row.bounds = bounds(asset,slot)
	var packed := PackedScene.new()
	var ok := packed.pack(asset)==OK
	asset.free()
	return packed if ok else null
