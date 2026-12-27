extends RefCounted

const ROOT := "res://rendering/materials/"
const MAPS := "res://rendering/baked/"
const HYBRID = preload("res://rendering/shaders/roundhouse_hybrid_gi.gdshader")
var probes := ImageTexture3D.new()
var cache := {}
var oil: StandardMaterial3D

func _init() -> void:
	var source: Image = load(MAPS+"Probes.exr").get_image()
	source.convert(Image.FORMAT_RGBF)
	var layers: Array[Image] = []
	for i in 11:
		layers.append(source.get_region(Rect2i(0,i*5,15,5)))
	if probes.create(Image.FORMAT_RGBF,15,5,11,false,layers) != OK:
		push_error("Failed to allocate irradiance grid")


func texture(id: String) -> Texture2D:
	return load(ROOT+id+".png")


func surface(instance: MeshInstance3D, mat: StandardMaterial3D) -> Material:
	var id := mat.resource_name
	var atlas: String = instance.mesh.get_meta("atlas","") if instance.mesh.has_meta("atlas") else ""
	var key := atlas + ":" + str(mat.get_instance_id())
	if cache.has(key):
		return cache[key]
	if id == "Oil":
		oil = mat
		oil.emission_enabled = true
		oil.emission_on_uv2 = true
		oil.emission_texture = load(MAPS+atlas+".exr")
		oil.emission = mat.albedo_color
		oil.roughness_texture = texture("concrete_orm")
		oil.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		oil.uv1_scale = Vector3.ONE*.24
		return oil
	var shader := ShaderMaterial.new()
	shader.shader = HYBRID
	cache[key] = shader
	var train := id.begins_with("SteamLoco")
	var brick := id in ["Brick","BrickDark"]
	var iron := id in ["Rust","Door"]
	var floor_mat := id in ["Wet","Concrete","Stone"]
	var stone := id in ["Mesa","Ochre","Sage","Straw","Ballast"]
	var paint := id in ["Oxide","Canary","Ivory","Turquoise","Tank","RoofTile"]
	var set_id := "cast"
	var tint := Vector3.ONE
	if brick:
		set_id = "brick"
		if id == "BrickDark":
			tint *= .65
	elif iron:
		set_id = "iron"
	elif floor_mat:
		set_id = "concrete"
	elif not train:
		var c := mat.albedo_color.srgb_to_linear()
		tint = Vector3(c.r,c.g,c.b)
		if id == "Rail":
			tint = Vector3(4.4,4.6,4.9)
		elif stone:
			set_id = "soil"
		elif paint:
			set_id = "concrete"
		elif id != "Dummy":
			tint *= 16.0
	var values := {
		"pigment": mat.albedo_texture if train else texture(set_id+"_color"),
		"relief": mat.normal_texture if train else texture(set_id+"_normal"),
		"orm": mat.roughness_texture if train else texture(set_id+"_orm"),
		"soil": texture("soil_color"), "soil_normal": texture("soil_normal"),
		"soil_orm": texture("soil_orm"), "volume": probes,
		"dynamic_probe": atlas.is_empty(), "dummy": id=="Dummy",
		"train": train, "grille": id=="SteamLoco03", "tint": tint,
		"bluff": atlas=="Bluffs", "ballast": id=="Ballast", "stone": stone, "weathered_paint": paint,
		"apron": id=="Concrete", "pit": id=="Wet", "masonry": brick,
		"steel": iron or id=="Truss", "scale_m": 5.5 if floor_mat else 3.2,
		"label": 1 if id=="Stencil" else (2 if id=="Warning" else 0),
		"plate": texture("warning" if id=="Warning" else "shed")
	}
	if not atlas.is_empty():
		values["irradiance"] = load(MAPS+atlas+".exr")
	for param in values:
		shader.set_shader_parameter(param,values[param])
	return shader


func enable(value: bool) -> void:
	for shader in cache.values():
		shader.set_shader_parameter("baked",value)
	if oil:
		oil.emission_enabled = value
