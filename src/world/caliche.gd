extends Terrain3D

# 256 samples per region, 8 metres per sample. Keep only nearby tiles resident.
const PIXELS := 256
const STEP := 8
const TILE := PIXELS*STEP
var roads: Array
var tiles := {}
var relief
var bridges: Array[Vector3] = []
var buffers := {}


func setup(routes: Array, profile) -> void:
	roads = routes
	relief = profile
	bridges = relief.crossings
	top_level = true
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
	# Use terrain elevation for the alluvial lowlands, caliche and limestone bands.
	var strata := """
		float elevation = v_vertex.y * 28.95216 + 220.0;
		vec3 tint = mix(vec3(.32,.53,.39),vec3(.65,.72,.46),smoothstep(90.,180.,elevation));
		tint = mix(tint,vec3(1.,.82,.6),smoothstep(175.,250.,elevation));
		tint = mix(tint,vec3(.82,.51,.38),smoothstep(240.,335.,elevation));
		tint = mix(tint,vec3(1.1,1.1,1.05),smoothstep(330.,590.,elevation));
		ALBEDO *= tint;
	"""
	shader.code = code.replace("// Repack final normal",strata+"// Repack final normal")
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
		for point in lane.samples:
			var p: Vector3 = point-relief.depot
			var row := roundi(p.z/STEP)
			for y in range(row-4,row+5):
				if not buffers.has(y):
					buffers[y] = {}
				var column := roundi(p.x/STEP)
				var line: Dictionary = buffers[y]
				var span := 4-absi(row-y)/2
				for x in range(column-span,column+span+1):
					var d := Vector2(p.x-x*STEP,p.z-y*STEP).length_squared()
					if d<line.get(x,INF):
						line[x] = d


func generate(tile: Vector2i) -> void:
	var region = data.add_region_blank(tile,false)
	var image: Image = region.height_map
	for y in PIXELS:
		var z := tile.y*PIXELS+y
		var az: float = z*STEP+relief.depot.z
		var line: Dictionary = buffers.get(z,{})
		var bridge := bridges[0] if az > -6000 else bridges[1]
		for x in PIXELS:
			var u := tile.x*PIXELS+x
			var ax: float = u*STEP+relief.depot.x
			var h: float = relief.grade(ax,az)
			h -= .14*(1.0-smoothstep(16,30,sqrt(line.get(u,1600.0))))
			if abs(u*STEP)<116 and abs(z*STEP)<116:
				h = -.27
			if absf(az-bridge.z)<100 and absf(ax-bridge.x)<440:
				var river := absf(az-relief.channel(ax,bridge))
				var edge := maxf(smoothstep(12,39,river),smoothstep(315,440,absf(ax-bridge.x)))
				h = lerpf(bridge.y-3.9,h,edge)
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
