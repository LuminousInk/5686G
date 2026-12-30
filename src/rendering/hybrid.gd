extends RefCounted

const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const ROOT := "res://rendering/materials/"
const MAPS := "res://rendering/baked/"
const HYBRID = preload("res://rendering/shaders/roundhouse_hybrid_gi.gdshader")
# Optional photographed surfaces. Without them every surface keeps its painted map.
const SCANS := "res://archive/yardlook/"
var scanned := Landscape.validate() if Landscape.requested() else ResourceLoader.exists(SCANS+"dirt_color.webp","Texture2D") and ResourceLoader.exists(SCANS+"scrub_cards.webp","Texture2D")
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
	var scan := SCANS+id+".webp"
	return Landscape.load_texture(scan) if scanned and Landscape.has_texture(scan) else load(ROOT+id+".png")


# The yard floor's own maps, shared by the baked apron, the berms and the sidings.
func earth(skin: ShaderMaterial) -> void:
	for row in [["dirt","dirt"],["sand","soil"],["stone","ballast"]]:
		skin.set_shader_parameter(row[0]+"_color",Landscape.load_texture(SCANS+row[1]+"_color.webp"))
		skin.set_shader_parameter(row[0]+"_normal",Landscape.load_texture(SCANS+row[1]+"_normal.webp"))
	skin.set_shader_parameter("dirt_orm",Landscape.load_texture(SCANS+"dirt_orm.webp"))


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
			tint = Vector3(1.15,1.05,.98) if scanned else Vector3(4.4,4.6,4.9)
		elif stone:
			set_id = "soil"
		elif paint:
			set_id = "iron" if scanned else "concrete"
		elif scanned and id == "Timber":
			set_id = "timber"
			tint = Vector3(.8,.78,.76)
		elif id != "Dummy":
			tint *= 16.0
	# Owner-private exact Roundhouse roof surface only; never touch other scanned materials.
	var roof_weathered := atlas=="Trusses" and id=="RoofTile" and (OS.has_feature("owner_roof_weathered") or (DisplayServer.get_name()=="headless" and OS.get_environment("LONESTAR_PRIVATE_ROOF_WEATHERED")=="1"))
	if roof_weathered:
		set_id = "iron"
	var values := {
		"pigment": mat.albedo_texture if train else texture(set_id+"_color"),
		"relief": mat.normal_texture if train else texture(set_id+"_normal"),
		"orm": mat.roughness_texture if train else texture(set_id+"_orm"),
		"soil": load(ROOT+"soil_color.png"), "soil_normal": load(ROOT+"soil_normal.png"),
		"soil_orm": load(ROOT+"soil_orm.png"), "scanned": scanned, "sleeper": id=="Timber", "rail": id=="Rail", "volume": probes,
		"dynamic_probe": atlas.is_empty(), "dummy": id=="Dummy",
		"train": train, "grille": id=="SteamLoco03", "tint": tint,
		"ballast": id=="Ballast", "stone": stone, "weathered_paint": paint,
		"apron": id=="Concrete", "pit": id=="Wet", "masonry": brick,
		"roof_weathered": roof_weathered,
		"steel": iron or id=="Truss" or roof_weathered, "scale_m": size(set_id) if scanned else 5.5 if floor_mat else 3.2,
		"label": 1 if id=="Stencil" else (2 if id=="Warning" else 0),
		"plate": texture("warning" if id=="Warning" else "shed")
	}
	if scanned and id in ["Concrete","Ballast"]:
		earth(shader)
	if not atlas.is_empty():
		values["irradiance"] = load(MAPS+atlas+".exr")
	for param in values:
		shader.set_shader_parameter(param,values[param])
	return shader


# Soil for whatever lies on top of the baked floor. Kept with the other skins, so evening turns it down with them.
func soil() -> ShaderMaterial:
	if not cache.has("soil"):
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://world/yard_soil.gdshader")
		earth(skin)
		cache["soil"] = skin
	return cache["soil"]


# Metres covered by one repeat of each photographed surface.
func size(id: String) -> float:
	return {"brick":3.0,"iron":2.0,"cast":2.2,"concrete":3.0,"timber":.9}.get(id,3.2)


func enable(value: bool) -> void:
	for shader in cache.values():
		shader.set_shader_parameter("baked",value)
	if oil:
		oil.emission_enabled = value
