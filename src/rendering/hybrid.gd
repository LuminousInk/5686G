extends RefCounted

const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const ROOT := "res://rendering/materials/"
const MAPS := "res://rendering/baked/"
const HYBRID = preload("res://rendering/shaders/roundhouse_hybrid_gi.gdshader")
const COMPAT_OBJECT := {
	"atlas_plain": preload("res://rendering/shaders/roundhouse_compat_atlas_plain.gdshader"),
	"atlas_plate": preload("res://rendering/shaders/roundhouse_compat_atlas_plate.gdshader"),
	"atlas_soil": preload("res://rendering/shaders/roundhouse_compat_atlas_soil.gdshader"),
	"probe_plain": preload("res://rendering/shaders/roundhouse_compat_probe_plain.gdshader"),
	"probe_plate": preload("res://rendering/shaders/roundhouse_compat_probe_plate.gdshader"),
	"probe_soil": preload("res://rendering/shaders/roundhouse_compat_probe_soil.gdshader")
}
# Optional photographed surfaces. Without them every surface keeps its painted map.
const SCANS := "res://archive/yardlook/"
var scanned := Landscape.validate() if Landscape.requested() else ResourceLoader.exists(SCANS+"dirt_color.webp","Texture2D") and ResourceLoader.exists(SCANS+"scrub_cards.webp","Texture2D")
const CompatTerrain = preload("res://rendering/compat_terrain_maps.gd")
var compat_terrain := CompatTerrain.new()
var compat_packs := {}
var compat_ready := true
var direct_mobile := false
var mobile_roles := {}
var probes := ImageTexture3D.new()
var cache := {}
var oil: StandardMaterial3D

# The optional constructor argument lets a graphical fixture exercise the same
# bounded material path as Android without changing OS features or project settings.
func _init(mobile_path: Variant = null) -> void:
	direct_mobile = (OS.has_feature("android") if mobile_path==null else bool(mobile_path)) and not Landscape.requested()
	var source: Image = load(MAPS+"Probes.exr").get_image()
	source.convert(Image.FORMAT_RGBF)
	var layers: Array[Image] = []
	for i in 11:
		layers.append(source.get_region(Rect2i(0,i*5,15,5)))
	if probes.create(Image.FORMAT_RGBF,15,5,11,false,layers) != OK:
		push_error("Failed to allocate irradiance grid")
	if scanned and compat_rendering() and not direct_mobile:
		compat_ready = prepare_compat_terrain()


# Dummy/headless testing does not have an actual GPU texture-array path.
# All graphical Compatibility (desktop, Android, web) uses the real bounded graph.
func compat_rendering() -> bool:
	return DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility"


func texture(id: String) -> Texture2D:
	var scan := SCANS+id+".webp"
	if scanned and Landscape.has_texture(scan):
		return Landscape.load_texture(scan)
	var original := ROOT+id+".png"
	# Only the optional loose mobile photographs may be incomplete; the exact
	# explicit owner resource provider still uses its existing validated path.
	if direct_mobile and not Landscape.requested() and not ResourceLoader.exists(original,"Texture2D"):
		original = ROOT+("soil_"+id.get_slice("_",1))+".png"
	return load(original)


# Same proven Compatibility role shader with at most six material samplers.
# Mobile reuses the original ORM map for the secondary wear sample, avoiding
# a seventh texture unit; no runtime GPU texture readback or array allocation.
func mobile_role(role: String) -> Shader:
	if not mobile_roles.has(role):
		var shader := Shader.new()
		var code := "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley, specular_schlick_ggx;\n#define LS_DIRECT_MOBILE\n"
		if role.begins_with("probe_"):
			code += "#define LS_DYNAMIC_PROBE\n"
		if role.ends_with("soil"):
			code += "#define LS_SOIL_NORMAL\n"
		elif role.ends_with("plate"):
			code += "#define LS_PLATE\n"
		code += "#include \"res://rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc\"\n"
		shader.code = code
		mobile_roles[role] = shader
	return mobile_roles[role]


# Direct sampled soil uses actual original colors/marks, sharing the existing
# dirt relief across the sand and ballast on low-sampler mobile devices.
func mobile_earth(skin: ShaderMaterial) -> void:
	for row in [["dirt_color","dirt_color","soil_color"],["dirt_normal","dirt_normal","soil_normal"],["dirt_orm","dirt_orm","soil_orm"],["sand_color","soil_color","soil_color"],["stone_color","ballast_color","soil_color"]]:
		var path: String = SCANS+row[1]+".webp"
		var map: Texture2D = Landscape.load_texture(path) if scanned and Landscape.has_texture(path) else load(ROOT+row[2]+".png")
		skin.set_shader_parameter(row[0],map)


# Source role layout exactly mirrors earth() and surface() below.
func compat_ground_inputs(set_id := "") -> Dictionary:
	var inputs := {}
	for row in [["dirt","dirt"],["sand","soil"],["stone","ballast"]]:
		inputs[row[0]+"_color"] = Landscape.load_texture(SCANS+row[1]+"_color.webp")
		inputs[row[0]+"_normal"] = Landscape.load_texture(SCANS+row[1]+"_normal.webp")
	inputs["dirt_orm"] = Landscape.load_texture(SCANS+"dirt_orm.webp")
	if set_id:
		inputs["pigment"] = texture(set_id+"_color")
		inputs["relief"] = texture(set_id+"_normal")
		inputs["orm"] = texture(set_id+"_orm")
		inputs["soil"] = load(ROOT+"soil_color.png")
		inputs["soil_normal"] = load(ROOT+"soil_normal.png")
		inputs["soil_orm"] = load(ROOT+"soil_orm.png")
	return inputs


func prepare_compat_terrain() -> bool:
	var strict := OS.get_environment("LONESTAR_COMPAT_VERIFY_ARRAYS")=="1"
	for key in ["concrete","soil","soil_only"]:
		var soil_only: bool = key=="soil_only"
		var packed := compat_terrain.pack(compat_ground_inputs("" if soil_only else key),soil_only,strict)
		if packed.is_empty():
			compat_terrain.release_images()
			compat_packs.clear()
			return false
		if compat_terrain.shader_for(packed.counts,soil_only,false)==null or (not soil_only and compat_terrain.shader_for(packed.counts,false,true)==null):
			push_error("COMPAT_TERRAIN_HOLD exact bounded shader variant did not parse")
			compat_terrain.release_images()
			compat_packs.clear()
			return false
		compat_packs[key] = packed
	compat_terrain.release_images()
	return true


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
	# Stock/Forward+ original stays exact. Compatibility scanned terrain needs a separate low-sampler variant.
	var compat := compat_rendering()
	var mobile := compat and direct_mobile
	var packed_ground := compat and scanned and not mobile and id in ["Concrete","Ballast"]
	var compat_object := compat and not packed_ground
	var compat_role := ""
	if compat_object:
		compat_role = ("probe_" if atlas.is_empty() else "atlas_")+("plate" if id in ["Stencil","Warning"] else "soil" if id in ["Concrete","Ballast"] else "plain")
		shader.shader = mobile_role(compat_role) if mobile else COMPAT_OBJECT[compat_role]
		shader.set_meta("compat_object",true)
		shader.set_meta("compat_direct_mobile",mobile)
	elif not packed_ground:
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
	# Keep the real photographed ground available directly, without constructing
	# GPU arrays on Android. This is a reduced blend, never substitute geometry.
	if mobile and scanned and id in ["Concrete","Ballast"]:
		set_id = "dirt" if id=="Concrete" else "ballast"
	var values := {
		"pigment": mat.albedo_texture if train else texture(set_id+"_color"),
		"relief": mat.normal_texture if train else texture(set_id+"_normal"),
		"orm": mat.roughness_texture if train else texture(set_id+"_orm"),
		"soil": load(ROOT+"soil_color.png"), "soil_normal": null if mobile and not compat_role.ends_with("soil") else load(ROOT+"soil_normal.png"),
		"soil_orm": null if mobile else load(ROOT+"soil_orm.png"), "scanned": scanned, "sleeper": id=="Timber", "rail": id=="Rail", "volume": probes,
		"dynamic_probe": atlas.is_empty(), "dummy": id=="Dummy",
		"train": train, "grille": id=="SteamLoco03", "tint": tint,
		"ballast": id=="Ballast", "stone": stone, "weathered_paint": paint,
		"apron": id=="Concrete", "pit": id=="Wet", "masonry": brick,
		"roof_weathered": roof_weathered,
		"steel": iron or id=="Truss" or roof_weathered, "scale_m": (2.6 if set_id=="dirt" else 1.35) if mobile and scanned and id in ["Concrete","Ballast"] else size(set_id) if scanned else 5.5 if floor_mat else 3.2,
		"label": 1 if id=="Stencil" else (2 if id=="Warning" else 0),
		"plate": null if mobile and not compat_role.ends_with("plate") else texture("warning" if id=="Warning" else "shed")
	}
	if packed_ground:
		if not compat_ready or not compat_terrain.bind_maps(shader,compat_packs[set_id],false,atlas.is_empty()):
			push_error("COMPAT_TERRAIN_HOLD exact prepared terrain binding failed")
			return null
	elif not compat and scanned and id in ["Concrete","Ballast"]:
		earth(shader)
	if not atlas.is_empty():
		values["irradiance"] = load(MAPS+atlas+".exr")
	for param in values:
		if packed_ground and (param in ["pigment","relief","orm","soil","soil_normal","soil_orm","plate","dynamic_probe","label"] or (param=="volume" and not atlas.is_empty()) or (param=="irradiance" and atlas.is_empty())):
			continue
		if compat_object and ((mobile and param=="soil_orm") or param=="dynamic_probe" or (param=="volume" and not atlas.is_empty()) or (param=="irradiance" and atlas.is_empty()) or (param=="plate" and not compat_role.ends_with("plate")) or (param=="soil_normal" and not compat_role.ends_with("soil"))):
			continue
		shader.set_shader_parameter(param,values[param])
	return shader


# Soil for whatever lies on top of the baked floor. Kept with the other skins, so evening turns it down with them.
func soil() -> ShaderMaterial:
	if not cache.has("soil"):
		var skin := ShaderMaterial.new()
		if compat_rendering() and direct_mobile:
			skin.shader = preload("res://rendering/shaders/yard_soil_mobile.gdshader")
			mobile_earth(skin)
		elif scanned and compat_rendering():
			if not compat_ready or not compat_terrain.bind_maps(skin,compat_packs["soil_only"],true):
				push_error("COMPAT_TERRAIN_HOLD exact prepared soil binding failed")
				return null
		else:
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
