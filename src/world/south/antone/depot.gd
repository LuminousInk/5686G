extends RefCounted

# Private geometry and original maps only. Never mount resources or scripts
# from the archive. The public build remains playable without this companion.
const FILE := "LoneStarSanAntonio.zip"
const DIGEST := "29059d1bd00bc97c9378189d4d925556770ca68af3c16c44daf7b6b0846fd9b4"
const LAYER_BYTES := 349552
static var checked := false
static var archive_path := ""
var models := {}
var meshes := {}
var shapes := {}
var material: ShaderMaterial
var cursor := 0
var layers: Array[Image] = []
var payloads := {}


static func ready() -> bool:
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
	if not book is Dictionary or book.get("version")!=2:
		return false
	models = book.models
	if DisplayServer.get_name()!="headless" and not load_maps(zip,int(book.layers)):
		return false
	for key: String in models:
		for page: Dictionary in models[key].pages:
			if not read_mesh(page,zip.read_file(page.key+".meshbin")):
				return false
	zip.close()
	return true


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


# Construct fixed-size packed arrays from raw lanes. Supply the type and
# count here, never read a Variant type tag or object from the archive.
func read_lane(bytes: PackedByteArray, kind: int, count: int, width: int) -> Variant:
	var size := count*4*width
	var lane := bytes.slice(cursor-8,cursor+size) if cursor>=8 else PackedByteArray()
	if cursor==0:
		lane.resize(8)
		lane.append_array(bytes.slice(0,size))
	lane.encode_u32(0,kind)
	lane.encode_u32(4,count)
	cursor += size
	return lane.decode_var(0,false)


func read_mesh(spec: Dictionary, bytes: PackedByteArray) -> bool:
	var key: String = spec.key
	var n: int = spec.vertices
	var face_count := int(spec.levels[0][1])
	var size := n*56+12*face_count
	for level in spec.levels:
		size += 4*int(level[1])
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
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(data[2])
	shapes[key] = shape
	payloads.erase(key)
	return mesh
