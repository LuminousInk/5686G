extends RefCounted

# These 2K scans use the same packed height/roughness channels as the
# watershed. One shared texture array keeps the original city draw groups.
const SETS := ["brick_wall_07","broken_wall","cracked_concrete_wall","damaged_plaster",
	"dirty_concrete","concrete_layers","corrugated_iron_03","factory_brick"]
static var tints: Texture2DArray
static var normals: Texture2DArray


static func stack(suffix: String) -> Texture2DArray:
	var slices: Array[Image] = []
	for key: String in SETS:
		var tile := load("res://world/materials/"+key+"_"+suffix+".webp") as Texture2D
		if tile==null:
			return null
		var bitmap := tile.get_image()
		if bitmap==null or bitmap.is_empty():
			return null
		slices.append(bitmap)
	var array := Texture2DArray.new()
	if array.create_from_images(slices)!=OK:
		return null
	return array


static func apply(target: ShaderMaterial) -> void:
	if DisplayServer.get_name()=="headless":
		return
	if not tints:
		tints = stack("height")
		normals = stack("normal")
	if tints and normals:
		target.set_shader_parameter("facade_scan",tints)
		target.set_shader_parameter("facade_bump",normals)
		target.set_shader_parameter("use_scans",true)
