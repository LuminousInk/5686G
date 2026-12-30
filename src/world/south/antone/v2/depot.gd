extends RefCounted

# Private geometry and original maps only. Never mount resources or scripts
# from the archive. The public build remains playable without this companion.
const FILE := "LoneStarSanAntonio-v2-verified.zip"
const DIGEST := "ed306468956c8ba369f960d1ad5e200b2afc548080406647fabccaa83884d9ee"
const LAYER_BYTES := 349552
const ReviewGate = preload("res://world/south/antone/v2/review_gate.gd")
static var checked := false
static var archive_path := ""
var models := {}
var meshes := {}
var collision := {}
var material: ShaderMaterial
var layers: Array[Image] = []
var payloads := {}


static func ready() -> bool:
	# Distinct exact generation, never coexist with the versioned V1 review PCKs.
	if OS.get_environment("LONESTAR_SOUTH_REVIEW_PEOPLE_SIX")=="1" or OS.get_environment("LONESTAR_SOUTH_REVIEW_FREIGHT_HARDWARE_RAILHEAD")=="1" or OS.get_environment("LONESTAR_SOUTH_ORIGINAL_V1_MODELS_REVIEW")=="1":
		return false
	if checked:
		return not archive_path.is_empty()
	checked = true
	var folder := OS.get_environment("LONESTAR_MODELS")
	if folder.is_empty():
		if OS.has_feature("editor"):
			return false
		folder = OS.get_executable_path().get_base_dir()
	var file := folder.path_join(FILE)
	if not FileAccess.file_exists(file):
		return false
	if FileAccess.get_sha256(file)!=DIGEST:
		push_warning("Ignoring unrecognized San Antonio companion")
		return false
	# The other optional companions also have signatures and UID tables.
	# Resolve them once with the other pack checks during world startup.
	if ReviewGate.requested():
		# Original Cities/People are mounted before the distinct Models pack,
		# so its strict UID/path collision check sees all companion namespaces.
		if not ReviewGate.inspect(folder):
			return false
		if not preload("res://world/south/antone/v2/neighbours.gd").ready() or not ReviewGate.kit().mount():
			return false
	elif not ReviewGate.kit().mount() or not preload("res://world/south/antone/v2/neighbours.gd").ready():
		return false
	archive_path = file
	return true


# This instance belongs to the sector reader until its worker has joined.
# It is retained by the sector, never by the static availability check.
func open() -> bool:
	if not ready():
		return false
	var zip := ZIPReader.new()
	if zip.open(archive_path)!=OK:
		return false
	var book = JSON.parse_string(zip.read_file("book.json").get_string_from_utf8())
	if not book is Dictionary or book.get("version")!=3:
		return false
	models = book.models
	# Decode the largest blocks concurrently with their BC3 layers. Each
	# helper owns a reader and a cursor. No render/physics calls or shared
	# dictionary writes. Always join them, including when an archive fails.
	var readers := clampi(OS.get_processor_count()-1,1,3)
	var groups := [[],[],[]]
	var pages := []
	for key: String in models:
		pages.append_array(models[key].pages)
	pages.sort_custom(func(a,b): return a.vertices>b.vertices)
	for i in pages.size():
		groups[i%readers].append(pages[i])
	var workers: Array[Thread] = []
	var active: Array[Decoder] = []
	for i in range(1,readers):
		var thread := Thread.new()
		var decoder := Decoder.new()
		if thread.start(decoder.read_pages.bind(archive_path,groups[i]),Thread.PRIORITY_LOW)==OK:
			workers.append(thread)
			active.append(decoder)
		else:
			groups[0].append_array(groups[i])
	var valid := DisplayServer.get_name()=="headless" or load_maps(zip,int(book.layers))
	zip.close()
	payloads = Decoder.new().read_pages(archive_path,groups[0])
	for thread: Thread in workers:
		var decoded = thread.wait_to_finish()
		if decoded is Dictionary:
			payloads.merge(decoded)
	active.clear()
	return valid and payloads.size()==pages.size()


func load_maps(zip: ZIPReader, count: int) -> bool:
	var compressed := OS.has_feature("s3tc")
	for i in count:
		var bytes := zip.read_file("%d.bc3"%i)
		if bytes.size()!=LAYER_BYTES:
			return false
		var layer := Image.create_from_data(512,512,true,Image.FORMAT_DXT5,bytes)
		if not compressed and layer.decompress()!=OK:
			return false
		layers.append(layer)
	return true


func upload() -> void:
	if DisplayServer.get_name()=="headless":
		layers.clear()
		return
	# Vulkan only guarantees 256 layers per texture array.
	var maps := Texture2DArray.new()
	if maps.create_from_images(layers.slice(0,256))!=OK:
		push_error("San Antonio textures could not be uploaded")
		return
	var extra := maps
	if layers.size()>256:
		extra = Texture2DArray.new()
		if extra.create_from_images(layers.slice(256))!=OK:
			push_error("San Antonio secondary textures could not be uploaded")
			return
	layers.clear()
	material = ShaderMaterial.new()
	material.shader = preload("res://world/south/antone/stock.gdshader")
	material.set_shader_parameter("maps",maps)
	material.set_shader_parameter("data_maps",maps)
	material.set_shader_parameter("extra_maps",extra)
	material.set_shader_parameter("extra_data",extra)


class Decoder:
	var cursor := 0
	var payloads := {}


	func read_pages(path: String,pages: Array) -> Dictionary:
		var source := ZIPReader.new()
		if source.open(path)!=OK:
			return {}
		for page in pages:
			if not read_mesh(page,source.read_file(page.key+".meshbin")):
				break
		source.close()
		return payloads


	# Construct fixed-size packed arrays from raw lanes. Supply the type and
	# count here, never read a Variant type tag or object from the archive.
	func read_lane(bytes: PackedByteArray, kind: int, count: int, width: int) -> Variant:
		var offset := cursor
		bytes.encode_u32(offset,kind)
		bytes.encode_u32(offset+4,count)
		cursor += 8+count*4*width
		return bytes.decode_var(offset,false)


	func read_mesh(spec: Dictionary, frame: PackedByteArray) -> bool:
		var key: String = spec.key
		var n: int = spec.vertices
		var face_count := int(spec.levels[0][1])
		var size: int = n*56+12*face_count+8*(6+spec.levels.size())
		for level in spec.levels:
			size += 4*int(level[1])
		var bytes := frame.decompress(size,FileAccess.COMPRESSION_ZSTD)
		if size!=bytes.size():
			return false
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		cursor = 0
		arrays[Mesh.ARRAY_VERTEX] = read_lane(bytes,TYPE_PACKED_VECTOR3_ARRAY,n,3)
		arrays[Mesh.ARRAY_NORMAL] = read_lane(bytes,TYPE_PACKED_VECTOR3_ARRAY,n,3)
		arrays[Mesh.ARRAY_TEX_UV] = read_lane(bytes,TYPE_PACKED_VECTOR2_ARRAY,n,2)
		arrays[Mesh.ARRAY_TEX_UV2] = read_lane(bytes,TYPE_PACKED_VECTOR2_ARRAY,n,2)
		arrays[Mesh.ARRAY_COLOR] = read_lane(bytes,TYPE_PACKED_COLOR_ARRAY,n,4)
		var lod := {}
		for level in spec.levels:
			var indices: PackedInt32Array = read_lane(bytes,TYPE_PACKED_INT32_ARRAY,int(level[1]),1)
			if level[0]==0.:
				arrays[Mesh.ARRAY_INDEX] = indices
			else:
				lod[level[0]] = indices
		var faces: PackedVector3Array = read_lane(bytes,TYPE_PACKED_VECTOR3_ARRAY,face_count,3)
		payloads[key] = [arrays,lod,faces]
		return true


# All RenderingServer and PhysicsServer resources are created only after
# publication returns to the main thread. Reuse them across all the tiles.
func acquire(key: String) -> Mesh:
	if meshes.has(key):
		return meshes[key]
	var data: Array = payloads[key]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data[0],[],data[1])
	if material:
		mesh.surface_set_material(0,material)
	mesh.resource_name = key
	meshes[key] = mesh
	collision[key] = data[2]
	payloads.erase(key)
	return mesh
