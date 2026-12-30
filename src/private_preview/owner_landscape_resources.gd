extends RefCounted
# Private, explicitly selected exact source-derived landscape resources.
# No raw source mount, editor cache emulation, or default art replacement.
const MANIFEST := "res://archive/owner_derived_landscape/owner-derived-landscape-manifest-R001.json"
const MANIFEST_SHA256 := "f35de8f7adbaccc6bd2043e1bb69c530aa25b69405bf7d6d2bc62c32772c63b7"
const FORMAT := "lone-star-owner-landscape-derived-v1"
const SOURCE := "ed060624572aa10652a52bdb2c2e41f94758b035"
const ENGINE := "4.6.3.stable.official.7d41c59c4"
const SCENES := ["res://archive/canyon/dry_branches_medium_01.gltf","res://archive/canyon/namaqualand_boulder_03.gltf","res://archive/canyon/namaqualand_boulder_05.gltf","res://archive/canyon/shrub_02.gltf","res://archive/yardlook/grass_medium_02/grass_medium_02.gltf","res://archive/yardlook/namaqualand_stones_01/namaqualand_stones_01.gltf","res://archive/yardlook/wild_rooibos_bush/wild_rooibos_bush.gltf"]
const TEXTURES := ["res://archive/yardlook/ballast_color.webp","res://archive/yardlook/ballast_normal.webp","res://archive/yardlook/ballast_orm.webp","res://archive/yardlook/brick_color.webp","res://archive/yardlook/brick_normal.webp","res://archive/yardlook/brick_orm.webp","res://archive/yardlook/cast_color.webp","res://archive/yardlook/cast_normal.webp","res://archive/yardlook/cast_orm.webp","res://archive/yardlook/concrete_color.webp","res://archive/yardlook/concrete_normal.webp","res://archive/yardlook/concrete_orm.webp","res://archive/yardlook/dirt_color.webp","res://archive/yardlook/dirt_normal.webp","res://archive/yardlook/dirt_orm.webp","res://archive/yardlook/iron_color.webp","res://archive/yardlook/iron_normal.webp","res://archive/yardlook/iron_orm.webp","res://archive/yardlook/rust_diff_1k.jpg","res://archive/yardlook/rust_nor_gl_1k.jpg","res://archive/yardlook/scrub_cards.webp","res://archive/yardlook/scrub_color.webp","res://archive/yardlook/scrub_normal.webp","res://archive/yardlook/scrub_orm.webp","res://archive/yardlook/sky.webp","res://archive/yardlook/soil_color.webp","res://archive/yardlook/soil_normal.webp","res://archive/yardlook/soil_orm.webp","res://archive/yardlook/timber_color.webp","res://archive/yardlook/timber_normal.webp","res://archive/yardlook/timber_orm.webp","res://archive/canyon/cliff_color.webp","res://archive/canyon/cliff_normal.webp"]
const SCENE_SOURCE_SIDECARS := {
	"res://archive/yardlook/grass_medium_02/grass_medium_02.gltf.import": "c9ffd2449e810e4870d0660f4dbe70c0a72dfa794ee8b0006f2d30385b23eb72",
	"res://archive/yardlook/grass_medium_02/textures/grass_medium_02_arm_1k.jpg.import": "cf30a1ee1967d997664b70b6056a572a668c15b1aa5bfb31c23cfc190e52a1db",
	"res://archive/yardlook/grass_medium_02/textures/grass_medium_02_diff_1k.jpg.import": "b52a9c1d65a63c202a8d2391d013b0a9cf5fce1324254d694f64511f9abd3753",
	"res://archive/yardlook/grass_medium_02/textures/grass_medium_02_nor_gl_1k.jpg.import": "d237ea14f86f03e7e987af8b7159f0e1dc0985f75198dd4f931dc269b625c987",
	"res://archive/yardlook/namaqualand_stones_01/namaqualand_stones_01.gltf.import": "4697aabcdc83537ac17e03268ca9e650c0530410efb2b4edb2cacbc4d9398088",
	"res://archive/yardlook/namaqualand_stones_01/textures/namaqualand_stones_01_arm_1k.jpg.import": "cd4d1b8f365d0aca5c452237750eff1242da12dcb61ce49c5ac6e3fe02fca63c",
	"res://archive/yardlook/namaqualand_stones_01/textures/namaqualand_stones_01_diff_1k.jpg.import": "e0071338ecd10bcfc5b55f75e581c543afd0190d67ae6e1100cf872ebef4d14e",
	"res://archive/yardlook/namaqualand_stones_01/textures/namaqualand_stones_01_nor_gl_1k.jpg.import": "b936b7e0fa8a9aeed943d29029c904befe4d17c13faac111def7891f594d117f",
	"res://archive/yardlook/wild_rooibos_bush/textures/wild_rooibos_bush_arm_1k.jpg.import": "22d74d0259dbd5f57a76e985322785904f40b7661ccc3296d951fb49d2cba009",
	"res://archive/yardlook/wild_rooibos_bush/textures/wild_rooibos_bush_diff_1k.jpg.import": "9339fabda144fafed780f1cc4ce5ee71407468cf623db2a3f96fe7678356474d",
	"res://archive/yardlook/wild_rooibos_bush/textures/wild_rooibos_bush_nor_gl_1k.jpg.import": "88074ccf5ca13bfcc15815301b9c3698cd5367667e8f2c0ff443c4cfe6b57104",
	"res://archive/yardlook/wild_rooibos_bush/wild_rooibos_bush.gltf.import": "80753a4a1edc8ec916f9f8151c84c0566cf985863a473a1582881e013815d51e",
	"res://archive/canyon/dry_branches_medium_01.gltf.import": "d2c3d7350f78993a4d59651c358d51bdb40cff44f7f96b1fbc7f0a6344f73fb7",
	"res://archive/canyon/dry_branches_medium_01_arm_1k.jpg.import": "290f5b7f397b4ac3fa70b6ecc0d4375dd57945e59144473146369e5cfd9cdc19",
	"res://archive/canyon/dry_branches_medium_01_diff_1k.jpg.import": "6e13b258302f82d0b9f9b058efe6f94813a6845b401534d06bd572ebc87db72c",
	"res://archive/canyon/dry_branches_medium_01_nor_gl_1k.jpg.import": "b13bd17adbf4665d22621aed08b2169db0405f524bf88c28edaa5337c96a413e",
	"res://archive/canyon/namaqualand_boulder_03.gltf.import": "4855e7dcf1c75587d190325a34abee5f49392132e8ed845c0a5f01d93c3a4b6b",
	"res://archive/canyon/namaqualand_boulder_03_arm_1k.jpg.import": "86e72f2ef95f113784e7d3cbad907486d15f007964b0c2d930dc54a8901983d0",
	"res://archive/canyon/namaqualand_boulder_03_diff_1k.jpg.import": "bb42af67b82dc40c9146d2fd93a48395ed800c46974e4d1c472f29c343c9c6e9",
	"res://archive/canyon/namaqualand_boulder_03_nor_gl_1k.jpg.import": "05350dd9ae917f1a8c043829164a3c65cfd50a08bbcffa2bd6eed2f91d53d601",
	"res://archive/canyon/namaqualand_boulder_05.gltf.import": "8fc5fbe454a40da9beb7d18e5ed393066db6055c93aec8664b2372dabed17617",
	"res://archive/canyon/namaqualand_boulder_05_arm_1k.jpg.import": "d56f81483aebf12e44288b0ece9676127a57baa7e12dca4f270fa4877ec0ba85",
	"res://archive/canyon/namaqualand_boulder_05_diff_1k.jpg.import": "5d33db822fa88ac748898f5f91f11c04543a6f49d7ee6fb73e4cfdc2f84ec025",
	"res://archive/canyon/namaqualand_boulder_05_nor_gl_1k.jpg.import": "7ef8a5c7545992475d647228c35274883d84305f726bd41888c463040bc4fd97",
	"res://archive/canyon/shrub_02.gltf.import": "c967423eef3af9c634903f7ac4eaf36e18f3fa3f6a70b60643773aa1349f3490",
	"res://archive/canyon/shrub_02_arm_1k.jpg.import": "2fce504f29f18da107aa8edbd3c104d46dee9e5775e478351744db030504d378",
	"res://archive/canyon/shrub_02_diff_1k.png.import": "2b27b348b4d813c061796a89bed992e49ac6424dab37aa55cf806365efbb398a",
	"res://archive/canyon/shrub_02_nor_gl_1k.jpg.import": "1b1bee553ee43acf07b87bdf285c523656705f08175648a98817ee69ac9fad9e"
}
static var checked := false
static var valid := false
static var scenes := {}
static var textures := {}
static var texture_sizes := {}
static var scene_cache := {}
static var texture_cache := {}

static func requested() -> bool:
	return OS.get_environment("LONESTAR_OWNER_DERIVED_LANDSCAPE")=="1"

static func is_landscape(path: String) -> bool:
	return path.begins_with("res://archive/yardlook/") or path.begins_with("res://archive/canyon/")

static func sha(value: Variant) -> bool:
	return value is String and value.length()==64 and value.is_valid_hex_number(false)

static func size_matches(path: String, size: Variant) -> bool:
	if not (size is int or size is float) or size<=0 or int(size)!=size:
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	return file!=null and file.get_length()==int(size)

static func raw_matches(path: String, size: Variant, digest: Variant) -> bool:
	return is_landscape(path) and sha(digest) and size_matches(path,size) and FileAccess.get_sha256(path)==digest

static func exact_row(source: String, row: Variant, path: String, scene: bool) -> bool:
	if not row is Dictionary or row.get("derived_path")!=path or not sha(row.get("derived_sha256")) or not size_matches(path,row.get("derived_bytes")):
		return false
	if not sha(row.get("signature_before")) or row.get("signature_before")!=row.get("signature_after") or not sha(row.get("native_log_sha256")):
		return false
	if row.get("external_dependencies",null)!=[] or FileAccess.get_sha256(path)!=row.derived_sha256:
		return false
	var kind := "PackedScene" if scene else "Texture2D"
	if not ResourceLoader.exists(path,kind) or not ResourceLoader.get_dependencies(path).is_empty():
		return false
	if scene:
		if not raw_matches(source,row.get("source_gltf_bytes"),row.get("source_gltf_sha256")) or not row.get("source_dependencies") is Array or row.source_dependencies.is_empty() or int(row.get("triangles",0))<=0 or int(row.get("mesh_count",0))<=0:
			return false
		for dep: Variant in row.source_dependencies:
			if not dep is Dictionary or not dep.get("path") is String or not raw_matches(dep.path,dep.get("bytes"),dep.get("sha256")):
				return false
	else:
		if not raw_matches(source,row.get("source_bytes"),row.get("source_sha256")) or not sha(row.get("source_import_sha256")) or FileAccess.get_sha256(source+".import")!=row.source_import_sha256 or not sha(row.get("base_pixel_sha256")) or int(row.get("width",0))<=0 or int(row.get("height",0))<=0:
			return false
	return true

# Call before building a real session when explicitly requested. Do not
# instantiate all seven scenes or load 33 textures at the same time.
static func validate() -> bool:
	if not requested():
		return true
	if checked:
		return valid
	checked = true
	if not OS.has_feature("editor"):
		push_error("Owner landscape: explicit source profile is supported only by the owner editor-capable native host.")
		return false
	if FileAccess.get_sha256(MANIFEST)!=MANIFEST_SHA256:
		push_error("Owner landscape: exact private manifest missing or changed.")
		return false
	var version := Engine.get_version_info()
	if int(version.get("major",-1))!=4 or int(version.get("minor",-1))!=6 or int(version.get("patch",-1))!=3 or not str(version.get("hash","")).begins_with("7d41c59c4"):
		push_error("Owner landscape: expected Godot 4.6.3 source revision.")
		return false
	var book: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not book is Dictionary or book.get("format")!=FORMAT or book.get("source_commit")!=SOURCE or book.get("engine")!=ENGINE or not book.get("scenes") is Dictionary or not book.get("textures") is Dictionary:
		push_error("Owner landscape: invalid exact private manifest.")
		return false
	if book.scenes.size()!=SCENES.size() or book.textures.size()!=TEXTURES.size():
		push_error("Owner landscape: incomplete exact scene and texture closure.")
		return false
	for source: String in SCENE_SOURCE_SIDECARS:
		if FileAccess.get_sha256(source)!=SCENE_SOURCE_SIDECARS[source]:
			push_error("Owner landscape: invalid exact original import sidecar "+source)
			return false
	var verified_scenes := {}
	var verified_textures := {}
	var verified_sizes := {}
	for source: String in SCENES:
		var path := "res://archive/owner_derived_landscape/scenes/"+source.get_file().get_basename()+".scn"
		if not exact_row(source,book.scenes.get(source),path,true):
			push_error("Owner landscape: invalid exact scene "+source)
			return false
		verified_scenes[source] = path
	for source: String in TEXTURES:
		var path := "res://archive/owner_derived_landscape/textures/"+source.get_file().get_basename()+".res"
		if not exact_row(source,book.textures.get(source),path,false):
			push_error("Owner landscape: invalid exact texture "+source)
			return false
		verified_textures[source] = path
		verified_sizes[source] = Vector2i(int(book.textures[source].width),int(book.textures[source].height))
	scenes = verified_scenes
	textures = verified_textures
	texture_sizes = verified_sizes
	valid = true
	print("OWNER_DERIVED_LANDSCAPE_READY scenes=",scenes.size()," textures=",textures.size()," manifest_sha256=",MANIFEST_SHA256)
	return true

static func has_scene(source: String) -> bool:
	if not requested() or not is_landscape(source):
		return ResourceLoader.exists(source,"PackedScene")
	return validate() and scenes.has(source)

static func load_scene(source: String) -> PackedScene:
	if not requested() or not is_landscape(source):
		return ResourceLoader.load(source,"PackedScene") as PackedScene
	if not validate() or not scenes.has(source):
		push_error("Owner landscape: unbound scene "+source)
		return null
	if scene_cache.has(source):
		return scene_cache[source] as PackedScene
	var path:String = scenes[source]
	var model := ResourceLoader.load(path,"PackedScene") as PackedScene
	if model==null or model.resource_path!=path:
		valid = false
		push_error("Owner landscape: exact scene resource failed to load "+source)
		return null
	scene_cache[source] = model
	return model

static func has_texture(source: String) -> bool:
	if not requested() or not is_landscape(source):
		return ResourceLoader.exists(source,"Texture2D")
	return validate() and textures.has(source)

static func load_texture(source: String) -> Texture2D:
	if not requested() or not is_landscape(source):
		return ResourceLoader.load(source,"Texture2D") as Texture2D
	if not validate() or not textures.has(source):
		push_error("Owner landscape: unbound texture "+source)
		return null
	if texture_cache.has(source):
		return texture_cache[source] as Texture2D
	var path:String = textures[source]
	var texture := ResourceLoader.load(path,"Texture2D") as Texture2D
	if texture==null or texture.resource_path!=path or Vector2i(texture.get_width(),texture.get_height())!=texture_sizes[source]:
		valid = false
		push_error("Owner landscape: exact texture resource failed type/path/dimension check "+source)
		return null
	texture_cache[source] = texture
	return texture

# Actual owner world exit only, paired with the shared yard resolver hook.
# Scene nodes/materials own their already mounted resources until freed.
static func release() -> void:
	scene_cache.clear()
	texture_cache.clear()
	scenes.clear()
	textures.clear()
	texture_sizes.clear()
	checked = false
	valid = false
