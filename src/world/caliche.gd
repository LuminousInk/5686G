extends Terrain3D

# 256 samples per region, 8 metres per sample. Keep only nearby tiles resident.
const PIXELS := 256
const STEP := 8
const TILE := PIXELS*STEP
var roads: Array
var tiles := {}
var elevations := FileAccess.get_file_as_bytes("res://world/texas.bin")
var bridges: Array[Vector3] = []
var buffers := {}


func setup(routes: Array, stations: Array) -> void:
	roads = routes
	for station in stations:
		if station.type in ["bridge","scrapyard"]:
			bridges.append(roads[0].at_north(station.north))
	vertex_spacing = STEP
	mesh_lods = 5
	mesh_size = 16
	free_editor_textures = false
	# Use the supplied lightweight terrain shader with portable derivatives on Mesa.
	tessellation_level = 0
	material = Terrain3DMaterial.new()
	var shader := Shader.new()
	var source := preload("res://addons/terrain_3d/extras/shaders/lightweight.gdshader")
	var code := source.code
	for axis in ["x","y"]:
		for variable in ["V","v"]:
			code = code.replace("dFd"+axis+"Coarse("+variable,"dFd"+axis+"("+variable)
	shader.code = code
	material.shader_override = shader
	material.shader_override_enabled = true
	assets = Terrain3DAssets.new()
	var soil := Terrain3DTextureAsset.new()
	soil.albedo_texture = load("res://rendering/materials/soil_color.png")
	soil.normal_texture = load("res://rendering/materials/soil_normal.png")
	soil.uv_scale = .16
	soil.albedo_color = Color("e2bd8a")
	assets.set_texture_asset(0,soil)
	# Index road samples by terrain row so height generation is local.
	for lane in roads:
		for p in lane.samples:
			var row := roundi(p.z/STEP)
			for y in range(row-8,row+9):
				if not buffers.has(y):
					buffers[y] = {}
				var column := roundi(p.x/STEP)
				var line: Dictionary = buffers[y]
				var span := 8-absi(row-y)/2
				for x in range(column-span,column+span+1):
					var d := Vector2(p.x-x*STEP,p.z-y*STEP).length_squared()
					if d<line.get(x,INF):
						line[x] = d


# 159 by 458 signed int16 samples, 32 game metres apart, north row first.
func source_height(x: int, z: int) -> float:
	var col := clampi(x+316,0,631)
	var row := clampi(z+1776,0,1827)
	var i := (row/4*159+col/4)*2
	var u := float(col%4)*.25
	var v := float(row%4)*.25
	var top := lerpf(elevations.decode_s16(i),elevations.decode_s16(i+2),u)
	var bottom := lerpf(elevations.decode_s16(i+318),elevations.decode_s16(i+320),u)
	return (lerpf(top,bottom,v)-199.0)/28.95216


func generate(tile: Vector2i) -> void:
	var region = data.add_region_blank(tile,false)
	var image: Image = region.height_map
	for y in PIXELS:
		var z := tile.y*PIXELS+y
		var line: Dictionary = buffers.get(z,{})
		var bridge := bridges[0] if z*STEP > -6000 else bridges[1]
		var river := absf(z*STEP-bridge.z)
		for x in PIXELS:
			var u := tile.x*PIXELS+x
			var h := source_height(u,z)
			h = lerpf(-.16,h,smoothstep(20,60,sqrt(line.get(u,4900.0))))
			if abs(u*STEP)<116 and abs(z*STEP)<116:
				h = -.27
			if river<70 and absf(u*STEP-bridge.x)<240:
				h = lerpf(-5.3,h,maxf(smoothstep(40,70,river),smoothstep(180,240,absf(u*STEP-bridge.x))))
			image.set_pixel(x,y,Color(h,0,0))
	region.height_map = image
	region.height_range = Vector2(-26,26)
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
