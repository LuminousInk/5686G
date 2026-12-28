extends Terrain3D

# 256 samples per region, 8 metres per sample. Keep only nearby tiles resident.
const PIXELS := 256
const STEP := 8
const TILE := PIXELS*STEP
var tiles := {}
var relief
var elevation: ImageTexture
var strata_heights: ImageTexture
const Badlands = preload("res://world/cities/badlands.gd")
const Outwash = preload("res://world/cities/outwash.gd")
const Lanes = preload("res://world/cities/lanes.gd")
const Survey = preload("res://world/cities/survey.gd")


func setup(profile) -> void:
	relief = profile
	top_level = true
	vertex_spacing = STEP
	mesh_lods = 5
	mesh_size = 48
	free_editor_textures = false
	region_size = 256
	tessellation_level = 0
	material = Terrain3DMaterial.new()
	var shader := Shader.new()
	var dem := Image.create_from_data(449,705,false,Image.FORMAT_RG8,profile.grid)
	elevation = ImageTexture.create_from_image(dem)
	var height := Image.create_from_data(1024,2048,false,Image.FORMAT_RF,profile.heights)
	strata_heights = ImageTexture.create_from_image(height)
	# Use terrain elevation for the alluvial lowlands, caliche and limestone bands.
	var strata := Badlands.GROUND
	# Shader coordinates are depot-local. Keep the three washes registered to the terrain.
	strata = strata.replace("__DIVIDE__",str(-6000.0-relief.depot.z))
	for i in 2:
		var center: Vector3 = relief.crossings[i]-relief.depot
		strata = strata.replace("__SOUTH__" if i==0 else "__NORTH__","vec2(%f,%f)"%[center.x,center.z])
	strata = strata.replace("__LEVELS__","vec2(%f,%f)" % [
		relief.crossings[0].y+relief.WATER_Y,relief.crossings[1].y+relief.WATER_Y])
	var guadalupe: Vector3 = relief.crossings[2]-relief.depot
	strata = strata.replace("__THIRD__","vec3(%f,%f,%f)" % [
		guadalupe.x,guadalupe.y+relief.WATER_Y,guadalupe.z])
	strata = strata.replace("__SPLIT__",str(-1900.-relief.depot.z))
	strata += Survey.streets(profile.urban)
	strata += preload("res://world/rangers/range.gd").tracks()
	strata += preload("res://world/population/wheel_roads.gd").STRIPS
	shader.code = preload("res://world/terrace_surface.gd").assemble(Badlands.FUNCTIONS+Outwash.FUNCTIONS+Lanes.FUNCTIONS,strata)
	material.shader_override = shader
	material.shader_override_enabled = true
	assets = Terrain3DAssets.new()
	var sets := ["cracked_red_ground","withered_grass","rocky_terrain_02","tarred_gravel"]+Outwash.SETS
	for i in sets.size():
		var layer := Terrain3DTextureAsset.new()
		var prefix: String = "res://world/materials/"+sets[i]
		layer.albedo_texture = load(prefix+"_height.webp")
		layer.normal_texture = load(prefix+"_normal.webp")
		layer.uv_scale = .16
		assets.set_texture_asset(i,layer)


func _ready() -> void:
	material.set_shader_param("survey",elevation)
	material.set_shader_param("lane_map",preload("res://world/cities/lanes.png"))
	material.set_shader_param("city_grid",Survey.raster(relief.urban))
	material.set_shader_param("beds",strata_heights)
	material.set_shader_param("yard_soil",preload("res://rendering/materials/soil_color.png"))
	material.set_shader_param("catchment",preload("res://world/catchment.png"))


func generate(tile: Vector2i) -> void:
	var region = data.add_region_blank(tile,false)
	var image: Image = region.height_map
	for y in PIXELS:
		var z := tile.y*PIXELS+y
		var az: float = z*STEP+relief.depot.z
		for x in PIXELS:
			var u := tile.x*PIXELS+x
			var ax: float = u*STEP+relief.depot.x
			var h: float = relief.ground(ax,az)
			var span := maxi(absi(u*STEP),absi(z*STEP))
			if span<116:
				h = -.27 if span<72 else -.026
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
