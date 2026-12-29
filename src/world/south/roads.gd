extends RefCounted

# Private Drive GLB deck transfers. Keep the traffic surface, wheel triangles,
# rail crossings and route distances identical with and without these files.
const FILES := {"i35":"highway","sh130":"country","access":"country","se":"country","sw":"country","Temple":"town"}
const SOURCES := {
	"9535840182":"0d688810ac2ac98c4799ce5dd095acd9528f3554eaa4803128b80c29689900f3",
	"8603000671":"7da5025460af68beb702cc09f1336389420aecbc26818521b10f8493831d03c0",
	"8587855708":"b8b4bcee6f8c0329b0c26f2c9ce991f811b9c7bd620030dd8b24a4d32c1ff65d"
}
const SIZES := {"town":Vector2i(2048,1280),"country":Vector2i(2048,1280),"highway":Vector2i(1536,896),"survey":Vector2i(512,512)}
static var ready := false
static var maps := {}


static func prepare() -> void:
	if ready:
		return
	ready = true
	var folder := OS.get_environment("LONESTAR_ROADS")
	if folder.is_empty():
		var owner := OS.get_environment("LONESTAR_MODELS")
		if owner.is_empty():
			if OS.has_feature("editor"):
				return
			owner = OS.get_executable_path().get_base_dir()
		folder = owner.path_join("LoneStarRoads")
	var file := folder.path_join("roads.json")
	if not FileAccess.file_exists(file):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not data is Dictionary or data.get("sources")!=SOURCES or not data.get("sha256") is Dictionary:
		push_warning("Ignoring unrecognized private road collection")
		return
	var pending := {}
	for key: String in SIZES:
		var path := folder.path_join(key+".png")
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=data.sha256.get(key,""):
			push_warning("Incomplete private road surface "+key)
			return
		var image := Image.load_from_file(path)
		if not image or image.get_size()!=SIZES[key]:
			push_warning("Unexpected private road image size for "+key)
			return
		image.generate_mipmaps()
		pending[key] = ImageTexture.create_from_image(image)
		pending[key].set_meta("road_source",key)
	maps = pending


static func bind_deck(material: ShaderMaterial, route: String, radius: float) -> void:
	if not FILES.has(route):
		return
	prepare()
	if maps.is_empty():
		return
	var key: String = FILES[route]
	material.set_shader_parameter("road_deck",maps[key])
	material.set_shader_parameter("road_radius",radius)
	material.set_shader_parameter("road_style",{"country":1,"town":2,"highway":3}[key])
	# Shared cells straddle these limits. Select by fragment in depot-local
	# coordinates. The south abutment is 115 m south of northing 9300.
	if route=="i35":
		material.set_shader_parameter("road_south_z",-1825.)
	elif route=="access":
		material.set_shader_parameter("road_access_x",93.)


static func city() -> Texture2D:
	prepare()
	return maps.get("survey")
