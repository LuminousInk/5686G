extends "res://world/south/antone/depot.gd"

# New bounded source edition: read only the 27 verified pages and their 33
# used texture layers from the existing original V1 ZIP. No new raw pack,
# no old V2 digest claim, no call to original full Depot.open/ready.
const CONTRACT := "res://world/south/antone/review/flores_exact_pages_contract.json"
const CONTRACT_SHA := "d5fa08c154c7095ba8fb7d0da9c5a39be590e35dce48fd9a56381185c48f9f2c"
const FLAG := "LONESTAR_SOUTH_FLORES_V1_PAGES_REVIEW"
const PATH_ENV := "LONESTAR_SOUTH_FLORES_V1_ZIP"
const GENERATION := "flores_v2_authored_v1_exact_pages_review"
var proof: Dictionary = {}
var remapped_layers := {}

static func hash_bytes(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()

static func permits() -> bool:
	if OS.get_environment(FLAG)!="1" or not OS.has_feature("editor"):
		return false
	# Never let the ordinary V1/V2 district or another partial namespace load
	# in this bounded isolated source review process.
	if not OS.get_environment("LONESTAR_MODELS").is_empty():
		return false
	for key: String in ["LONESTAR_SOUTH_LAVACA_V2_REVIEW","LONESTAR_SOUTH_ORIGINAL_V1_MODELS_REVIEW","LONESTAR_SOUTH_REVIEW_PEOPLE_SIX","LONESTAR_SOUTH_REVIEW_FREIGHT_HARDWARE_RAILHEAD","LONESTAR_SOUTH_REVIEW_BLACKLAND_DISPATCH"]:
		if OS.get_environment(key)=="1":
			return false
	return true

func open_exact_subset() -> bool:
	if not permits() or FileAccess.get_sha256(CONTRACT)!=CONTRACT_SHA:
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONTRACT))
	if not parsed is Dictionary or parsed.get("generation")!=GENERATION:
		return false
	proof = parsed
	var path := OS.get_environment(PATH_ENV)
	if path.is_empty() or not path.is_absolute_path() or not FileAccess.file_exists(path):
		return false
	var input := FileAccess.open(path,FileAccess.READ)
	if input==null or input.get_length()!=int(proof.base_v1_zip.bytes) or FileAccess.get_sha256(path)!=proof.base_v1_zip.sha256:
		return false
	input.close()
	var zip := ZIPReader.new()
	if zip.open(path)!=OK:
		return false
	var ok := decode_selected(zip)
	zip.close()
	return ok

func decode_selected(zip: ZIPReader) -> bool:
	var bytes := zip.read_file("book.json")
	if hash_bytes(bytes)!=proof.base_v1_zip.book_sha256:
		return false
	var book = JSON.parse_string(bytes.get_string_from_utf8())
	if not book is Dictionary or book.get("version")!=3 or book.models.size()!=261 or book.sources.size()!=36 or book.layers!=401:
		return false
	var decoder := Decoder.new()
	for role: String in proof.role_proof:
		var item: Dictionary = proof.role_proof[role]
		if not book.models.has(role):
			return false
		var model: Dictionary = book.models[role]
		if model.source!=item.source_id or model.node!=item.node or book.sources[model.source].sha256!=item.source_sha256:
			return false
		models[role]=model
		for page: Dictionary in model.pages:
			var key: String = page.key
			if not proof.pages.has(key) or key not in item.pages:
				return false
			var frame := zip.read_file(key+".meshbin")
			if hash_bytes(frame)!=proof.pages[key].meshbin_sha256 or not decoder.read_mesh(page,frame):
				return false
	payloads = decoder.payloads
	if payloads.size()!=int(proof.counts.pages):
		return false
	# Each old layer index retains its exact source BC3 bytes. Compact the
	# indices in the shader's secondary UV channel only, never positions,
	# normals, actual UVs, colors, LOD indices or collision faces.
	var ids := []
	for key: String in proof.original_bc3_layers:
		ids.append(int(key))
	ids.sort()
	for old: int in ids:
		var raw := zip.read_file(str(old)+".bc3")
		if raw.size()!=LAYER_BYTES or hash_bytes(raw)!=proof.original_bc3_layers[str(old)]:
			return false
		remapped_layers[old]=remapped_layers.size()
		if DisplayServer.get_name()!="headless":
			var image := Image.create_from_data(512,512,true,Image.FORMAT_DXT5,raw)
			if not OS.has_feature("s3tc") and image.decompress()!=OK:
				return false
			layers.append(image)
	if remapped_layers.size()!=int(proof.counts.layers) or remapped_layers.size()>256:
		return false
	for key: String in payloads:
		var arrays: Array = payloads[key][0]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i in uv2.size():
			var code := uv2[i]
			if code.x>=0.:
				if not remapped_layers.has(int(code.x)):
					return false
				code.x=float(remapped_layers[int(code.x)])
			elif code.x!= -1.:
				return false
			if code.y>=0.:
				var old := int(code.y)
				if not remapped_layers.has(old) or not remapped_layers.has(old+1) or remapped_layers[old+1]!=remapped_layers[old]+1:
					return false
				code.y=float(remapped_layers[old])
			elif code.y != -1.:
				var normal := -int(code.y)-2
				if not remapped_layers.has(normal):
					return false
				code.y=-float(remapped_layers[normal])-2.
			uv2[i]=code
		arrays[Mesh.ARRAY_TEX_UV2]=uv2
		payloads[key][0]=arrays
	return true
