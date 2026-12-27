extends RefCounted

# Optional direct path for the owner's existing ZIPs, with no repacking tool.
# CRCs identify the slots only. The source catalog supplies the SHA-256 of
# each complete ZIP and GLB. The game never executes archived scripts.
const Repairs = preload("res://world/model_repairs.gd")
const INDEX := "Lone-Star-81-Downloaded-Asset-Index.json"
const SLOTS := [
	0x8fdca10d, 0x5b3de43c, 0xfff1dc13, 0x4c2a6f3e, 0x2a49995c, 0x5be4ee00, 0xa486c277, 0x988b75df,
	0x9e7fc2e2, 0x2ec2d444, 0x10fef641, 0x82086102, 0x62f78a6f, 0x96564ab7, 0xb3ca917e, 0xf51ea735,
	0x2a71cfb1, 0x09973f4b, 0x9c75ee7f, 0xab07a468, 0x00716713, 0xa6800404, 0xa6fbb78f, 0x3a879ab6,
	0x12120bd0, 0x7347cf2e, 0x45789903, 0x48ad981f, 0x1c34b855, 0xc6bd936a, 0x666bda31, 0x5f2520cf,
	0x64d63234, 0x97736b64, 0x729ba3be, 0xd58d11bf, 0xa7e71d33, 0x90bb7b20, 0xac3fd1af, 0xbe480525,
	0x4f4c1c4b, 0xa7a5d096, 0xdc3edb19, 0xed3afd5f, 0x5309ee11, 0xe2aacd3c, 0x0dea4969, 0xa6fd4c8e,
	0x90683e68, 0x8dd390aa, 0xc9a85c87, 0x63c87b7f, 0x630abffa, 0x7cb828e1, 0x2fe3cc37, 0x6ee8321b,
	0x6680e067, 0x68cb3cc9, 0x88757d5e, 0x458ffb3a, 0x5c534f32, 0xbf11119a, 0x6953d605, 0x5dcb6c61,
	0xfa10b986, 0x8577dab7, 0xdcd0bea7, 0xa272e2d8, 0x04761bc7, 0xa6f73281, 0x1dc3fcf1, 0xf5c17081,
	0x2fe13753, 0x71728c29, 0xad953a6c, 0x2de315f0, 0xe5ca481d, 0x1d4fd588, 0x579cae4c, 0x6fb1e417,
	0x50dc88a4]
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


static func slot_for(uid: String) -> int:
	var crc := 0xffffffff
	for b: int in uid.to_ascii_buffer():
		crc = crc ^ b
		for _bit in 8:
			crc = (crc>>1) ^ (0xedb88320 if (crc & 1)!=0 else 0)
	return SLOTS.find(crc ^ 0xffffffff)


static func discover(folder: String) -> Dictionary:
	var file := folder.path_join(INDEX)
	if not FileAccess.file_exists(file):
		return {}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not value is Dictionary or not value.get("models") is Array:
		return {}
	var rows := {}
	for record: Dictionary in value.models:
		var slot := slot_for(record.get("uid",""))
		if slot<0 or not record.has("model_zip_path"):
			continue
		var name: String = record.model_zip_path
		var count := int(record.get("source_bytes",0))
		if count<=0 or count>150000000 or not name.to_lower().ends_with(".glb"):
			continue
		for bundle: Dictionary in record.get("archives",[]):
			var archive := String(bundle.get("name","")).get_file()
			var z := folder.path_join(archive)
			if not archive.to_lower().ends_with(".zip") or not FileAccess.file_exists(z):
				continue
			rows[slot] = {"name":record.title,"zip":z,"member":name,"bytes":count,
				"zip_hash":bundle.sha256,"sha256":record.source_sha256,
				"path":archive+"#"+name,"creator":record.source_creator,
				"license":record.listing_license}
			break
	return rows


static func payload(row: Dictionary) -> PackedByteArray:
	var path: String = row.zip
	if not checked_zips.has(path):
		checked_zips[path] = FileAccess.get_sha256(path)
	if checked_zips[path]!=row.zip_hash:
		return PackedByteArray()
	var reader := ZIPReader.new()
	if reader.open(path)!=OK:
		return PackedByteArray()
	var file: String = row.member
	if not reader.file_exists(file):
		for entry: String in reader.get_files():
			if entry.get_file()==file.get_file():
				file = entry
				break
	var raw := reader.read_file(file)
	reader.close()
	if raw.size()!=row.bytes or raw.size()<28 or raw.decode_u32(0)!=0x46546c67:
		return PackedByteArray()
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(raw)
	if h.finish().hex_encode()!=row.sha256:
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
