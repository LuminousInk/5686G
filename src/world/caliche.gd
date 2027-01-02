extends Terrain3D

# 256 samples per region, 8 metres per sample. Keep only nearby tiles resident.
const PIXELS := 256
const STEP := 8
const TILE := PIXELS*STEP
var tiles := {}
var relief
var elevation: ImageTexture
const Badlands = preload("res://world/cities/badlands.gd")
const Roads = preload("res://world/south/roads.gd")
const Survey = preload("res://world/cities/survey.gd")

# Terrain3D uses a negative layer for missing tiles. The coarse rings cross
# these tiles even when the camera is inside the streamed area.
const FETCHES := """
vec4 tx_height(ivec3 cell, int level) {
	if (cell.z < 0) return vec4(0.);
	return texelFetch(_height_maps,cell,level);
}
vec4 tx_control(ivec3 cell, int level) {
	if (cell.z < 0) return vec4(0.);
	return texelFetch(_control_maps,cell,level);
}
"""


# Android GLES3 drivers have substantially smaller shader uniform budgets.
# Match the Terrain3D material cap and the custom shader's region array length.
# The 32x32 lookup map is a different coordinate grid and stays unmodified.
static func region_budget(target: Terrain3DMaterial, code: String, android_compatibility: bool) -> String:
	if not android_compatibility:
		return code
	const ORIGINAL := "#define MAX_REGIONS 1024"
	if code.count(ORIGINAL)!=1:
		push_error("Terrain region budget: expected exact lightweight shader define")
		return code
	target.max_regions = Terrain3DMaterial.MAX_REGIONS_128
	return code.replace(ORIGINAL,"#define MAX_REGIONS 128")


func setup(profile) -> void:
	relief = profile
	top_level = true
	vertex_spacing = STEP
	mesh_lods = 5
	mesh_size = 32
	free_editor_textures = false
	# Use the supplied lightweight terrain shader with portable derivatives on Mesa.
	tessellation_level = 0
	material = Terrain3DMaterial.new()
	var shader := Shader.new()
	var source := preload("res://addons/terrain_3d/extras/shaders/lightweight.gdshader")
	var code := source.code
	code = region_budget(material,code,OS.has_feature("android") and RenderingServer.get_current_rendering_method()=="gl_compatibility")
	for axis in ["x","y"]:
		for variable in ["V","v"]:
			code = code.replace("dFd"+axis+"Coarse("+variable,"dFd"+axis+"("+variable)
	# Vertices beyond the region map must not read outside the lookup arrays.
	code = code.replace("_region_map[pos.y * _region_map_size + pos.x]","_region_map[clamp(pos.y * _region_map_size + pos.x, 0, 1023)]")
	code = code.replace("_region_locations[layer_index]","_region_locations[max(layer_index, 0)]")
	code = code.replace("texelFetch(_height_maps,","tx_height(")
	code = code.replace("texelFetch(_control_maps,","tx_control(")
	code = code.replace("float interpolated_height(",FETCHES+"float interpolated_height(")
	# Terrain3D returns twice the missing weight, after a nonlinear falloff.
	# At region_blend=.98, .40 leaves at least 153 m before a missing tile
	# for the coarsest morph (128 m) and its normal tap (8 m). Even at a
	# corner, .15 keeps the whole unmorphed near mesh on the streamed map.
	code = code.replace("smoothstep(0.0, 1.0, get_region_blend(","smoothstep(.15, .40, get_region_blend(")
	# Continue the real elevation lattice across Terrain3D's coarse clipmap rings.
	# Two normalized bytes interpolate linearly even across a 256 m boundary.
	var dem := Image.create_from_data(449,705,false,Image.FORMAT_RG8,profile.grid)
	elevation = ImageTexture.create_from_image(dem)
	var extension := """
	uniform sampler2D city_grid : filter_linear_mipmap, repeat_disable;
	uniform sampler2D survey : filter_linear, repeat_disable;
	uniform sampler2D horizon_folds : filter_linear, repeat_disable;
	float surveyed_height(vec2 world) {
		vec2 grid = (world + vec2(%f,%f) + vec2(7168.,18432.)) / 32.;
		vec2 bytes = textureLod(survey,(grid+.5)/vec2(449.,705.),0.).rg;
		float folds = textureLod(horizon_folds,(grid*.5+.5)/vec2(225.,353.),0.).r;
		return (dot(bytes,vec2(255.,65280.)) - %f) * %f + folds;
	}
	""" % [profile.depot.x,profile.depot.z,profile.DATUM,profile.RELIEF/profile.SCALE]
	if Roads.city():
		extension += "uniform sampler2D road_city : source_color, repeat_enable, filter_linear_mipmap_anisotropic;\n"
	code = code.replace("void vertex() {",extension+Badlands.FUNCTIONS+"void vertex() {")
	code = code.replace("v_vertex.y = h;",Badlands.GRADE+"v_vertex.y = h;")
	for axis in ["h","u","v"]:
		var offset: String = {"h":"", "u":"+vec2(_vertex_spacing,0.)","v":"+vec2(0.,_vertex_spacing)"}[axis]
		code = code.replace("mix("+axis+", ground_level,",
			"mix("+axis+", surveyed_height(v_vertex.xz"+offset+"),")
	# Use terrain elevation for the alluvial lowlands, caliche and limestone bands.
	var strata := Badlands.ground(profile)
	# Shader coordinates are depot-local. Keep both washes registered to the terrain.
	strata = strata.replace("__DIVIDE__",str(-6000.0-relief.depot.z))
	for i in 2:
		var center: Vector3 = relief.crossings[i]-relief.depot
		strata = strata.replace("__SOUTH__" if i==0 else "__NORTH__","vec2(%f,%f)"%[center.x,center.z])
	strata += Survey.streets(profile.urban,Roads.city()!=null)
	strata += preload("res://world/pullout.gd").paint(profile)
	shader.code = code.replace("// Repack final normal",strata+"// Repack final normal")
	# The open road's own ground goes in now and sleeps until it is wanted: laid later, all of this is compiled a second time.
	if ProjectSettings.get_setting("lone_star/look/country",true):
		shader = preload("res://world/look/place_look.gd").earth_shader(shader)
	material.shader_override = shader
	material.shader_override_enabled = true
	assets = Terrain3DAssets.new()
	var soil := Terrain3DTextureAsset.new()
	soil.albedo_texture = load("res://rendering/materials/soil_color.png")
	soil.normal_texture = load("res://rendering/materials/soil_normal.png")
	soil.uv_scale = .16
	soil.albedo_color = Color("e2bd8a")
	assets.set_texture_asset(0,soil)
	var grass := Terrain3DTextureAsset.new()
	grass.albedo_texture = preload("res://world/materials/ground037_alb_ht.webp")
	grass.normal_texture = soil.normal_texture
	assets.set_texture_asset(1,grass)
	var cliff := Terrain3DTextureAsset.new()
	cliff.albedo_texture = preload("res://world/materials/rock023_alb_ht.webp")
	cliff.normal_texture = preload("res://world/materials/rock023_nrm_rgh.webp")
	assets.set_texture_asset(2,cliff)
	var wash := Terrain3DTextureAsset.new()
	wash.albedo_texture = preload("res://world/materials/wash.png")
	wash.normal_texture = soil.normal_texture
	assets.set_texture_asset(3,wash)


func _ready() -> void:
	material.set_shader_param("survey",elevation)
	material.set_shader_param("horizon_folds",ImageTexture.create_from_image(relief.horizon_offsets()))
	material.set_shader_param("city_grid",Survey.raster(relief.urban))
	if Roads.city():
		material.set_shader_param("road_city",Roads.city())
	material.set_shader_param("region_blend",.98)
	material.set_shader_param("gate_area",preload("res://world/look/place_look.gd").NOWHERE)


func generate(tile: Vector2i) -> void:
	var region = data.add_region_blank(tile,false)
	var image: Image = region.height_map
	for y in PIXELS:
		var z := tile.y*PIXELS+y
		var az: int = z*STEP+int(relief.depot.z)
		for x in PIXELS:
			var u := tile.x*PIXELS+x
			var ax: int = u*STEP+int(relief.depot.x)
			var h: float = relief.terrain_node(ax,az)
			image.set_pixel(x,y,Color(h,0,0))
	region.height_map = image
	region.height_range = Vector2(-140,350)
	tiles[tile] = true


func stream(at: Vector3) -> void:
	var next := {}
	for x in [-800,0,800]:
		for z in [-800,0,800]:
			var tile := Vector2i(floori((at.x+x)/TILE),floori((at.z+z)/TILE))
			next[tile] = true
	var dirty := false
	for key in tiles.keys():
		if not next.has(key):
			data.remove_regionl(key,false)
			tiles.erase(key)
			dirty = true
	for key in next:
		if not tiles.has(key):
			generate(key)
			dirty = true
	if dirty:
		data.update_maps()

