extends Terrain3D

# 256 samples per region, 8 metres per sample. Keep only nearby tiles resident.
const PIXELS := 256
const STEP := 8
const TILE := PIXELS*STEP
var tiles := {}
var relief
var elevation: ImageTexture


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
	for axis in ["x","y"]:
		for variable in ["V","v"]:
			code = code.replace("dFd"+axis+"Coarse("+variable,"dFd"+axis+"("+variable)
	# Continue the real elevation lattice across Terrain3D's coarse clipmap rings.
	# Two normalized bytes interpolate linearly even across a 256 m boundary.
	var dem := Image.create_from_data(449,705,false,Image.FORMAT_RG8,profile.grid)
	elevation = ImageTexture.create_from_image(dem)
	var extension := """
	uniform sampler2D survey : filter_linear, repeat_disable;
	float surveyed_height(vec2 world) {
		vec2 grid = (world + vec2(%f,%f) + vec2(7168.,18432.)) / 32.;
		vec2 bytes = textureLod(survey,(grid+.5)/vec2(449.,705.),0.).rg;
		return (dot(bytes,vec2(255.,65280.)) - %f) * %f;
	}
	""" % [profile.depot.x,profile.depot.z,profile.DATUM,profile.RELIEF/profile.SCALE]
	code = code.replace("void vertex() {",extension+"void vertex() {")
	for axis in ["h","u","v"]:
		var offset: String = {"h":"", "u":"+vec2(_vertex_spacing,0.)","v":"+vec2(0.,_vertex_spacing)"}[axis]
		code = code.replace("mix("+axis+", ground_level,",
			"mix("+axis+", surveyed_height(v_vertex.xz"+offset+"),")
	# Use terrain elevation for the alluvial lowlands, caliche and limestone bands.
	var strata := """
		vec2 pos = v_vertex.xz;
		vec3 broad = texture(_texture_array_albedo,vec3(pos*.0031,3.)).rgb;
		vec2 bent = pos + (broad.rb-.24)*.41;
		vec3 grit = texture(_texture_array_albedo,vec3(bent*.22,3.)).rgb;
		vec3 clay = texture(_texture_array_albedo,vec3(bent*.047,3.)).rgb;
		float fleck = texture(_texture_array_albedo,vec3(bent*.093,1.)).g;
		float slope = 1.-abs(normalize(v_normal).y);
		vec2 uv_cliff = vec2(dot(pos,vec2(.71,.53)),v_vertex.y)*.086;
		vec3 limestone = texture(_texture_array_albedo,vec3(uv_cliff,2.)).rgb;
		float deposits = smoothstep(.12,.56,broad.r*.71+clay.r*.3+fleck*.23);
		vec3 dust = mix(vec3(.37,.213,.103),vec3(.124,.063,.029),deposits);
		float chips = clamp(.31+grit.b*1.4+.43*clay.b+.5*ALBEDO.r,.25,1.66);
		float broken = mix(.58,1.,smoothstep(.04,.47,clay.g));
		vec3 soil = dust*chips*mix(broken,1.,deposits);
		vec2 river = pos.y>__DIVIDE__ ? __SOUTH__ : __NORTH__;
		float dx = pos.x-river.x;
		float bed = abs(pos.y-river.y-sin(dx*.014)*42.-sin(dx*.039)*7.);
		float wash = (1.-smoothstep(24.,40.,bed+clay.r*8.))*(1.-smoothstep(315.,440.,abs(dx)));
		float salt = smoothstep(.44,.7,.5*broad.r+.67*clay.r+.2*fleck);
		vec3 crust = mix(vec3(.195,.122,.074),vec3(.61,.5,.325),salt);
		crust *= chips*(.35+.8*smoothstep(.025,.56,grit.g));
		float cliff = smoothstep(.024,.105,slope+fleck*.018);
		ALBEDO = mix(mix(soil,crust,wash),limestone*vec3(.91,.66,.42)*chips,cliff);
		ALBEDO *= mix(.69,1.06,smoothstep(.22,.72,broad.g+clay.g*.26));
		ROUGHNESS = .74+.24*grit.r;
		normal_rough.xz += (grit.rb-.25)*.42;
	"""
	# Shader coordinates are depot-local. Keep both washes registered to the terrain.
	strata = strata.replace("__DIVIDE__",str(-6000.0-relief.depot.z))
	for i in 2:
		var center: Vector3 = relief.crossings[i]-relief.depot
		strata = strata.replace("__SOUTH__" if i==0 else "__NORTH__","vec2(%f,%f)"%[center.x,center.z])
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
	material.set_shader_param("region_blend",.89)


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
			if abs(u*STEP)<116 and abs(z*STEP)<116:
				h = -.27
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
