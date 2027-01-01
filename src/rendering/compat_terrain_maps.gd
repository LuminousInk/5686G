extends RefCounted

# Compatibility-only. Never resize, regenerate or convert source images.
# Keep color separate. Share exact linear descriptors only on overflow.
const SEMANTIC := {
	"pigment":"color","soil":"color","dirt_color":"color","sand_color":"color","stone_color":"color",
	"relief":"normal","soil_normal":"normal","dirt_normal":"normal","sand_normal":"normal","stone_normal":"normal",
	"orm":"data","soil_orm":"data","dirt_orm":"data",
}
const BASE_NAMES := ["dirt_color","dirt_normal","dirt_orm","sand_color","sand_normal","stone_color","stone_normal"]
const OBJECT_NAMES := ["pigment","relief","orm","soil","soil_normal","soil_orm"]
const TERRAIN_INCLUDE = preload("res://rendering/shaders/roundhouse_hybrid_compat_terrain.gdshaderinc")
const SOIL_INCLUDE = preload("res://rendering/shaders/yard_soil_compat.gdshaderinc")
var images := {}
var array_cache := {}
var shader_cache := {}
var shared_layouts := {}


func fail(reason: String) -> Dictionary:
	push_error("COMPAT_TERRAIN_HOLD "+reason)
	return {}


func pack(inputs: Dictionary, soil_only: bool, verify_layers := false) -> Dictionary:
	return _pack(inputs,soil_only,verify_layers,false)


func _pack(inputs: Dictionary, soil_only: bool, verify_layers: bool, shared: bool) -> Dictionary:
	var names: Array = BASE_NAMES.duplicate()
	if not soil_only:
		names.append_array(OBJECT_NAMES)
	if inputs.size()!=names.size():
		return fail("exact source role count mismatch")
	var groups := {"color":[],"normal":[],"data":[]}
	var refs := {}
	for key: String in names:
		var texture := inputs.get(key) as Texture2D
		if texture==null:
			return fail("missing actual terrain map "+key)
		var id := texture.get_instance_id()
		if not images.has(id):
			var source_image := texture.get_image()
			if source_image==null or source_image.is_empty() or source_image.get_size()!=Vector2i(texture.get_width(),texture.get_height()):
				return fail("actual source image unavailable or wrong dimensions "+key)
			images[id] = source_image
		var image: Image = images[id]
		var signature := "%dx%d/%d/%d" % [image.get_width(),image.get_height(),image.get_format(),image.get_mipmap_count()]
		var category: String = SEMANTIC[key]
		if shared and category=="data":
			category="normal"
		var bins: Array = groups[category]
		var index := -1
		for i in bins.size():
			if bins[i].signature==signature:
				index=i
				break
		if index<0:
			index=bins.size()
			bins.append({"signature":signature,"images":[],"ids":[],"names":[]})
		var bin: Dictionary = bins[index]
		var layer: int = bin.ids.find(id)
		if layer<0:
			layer=bin.images.size()
			bin.images.append(image)
			bin.ids.append(id)
			bin.names.append(key)
		refs[key] = Vector2i(index,layer)
	var counts := Vector3i(groups.color.size(),groups.normal.size(),groups.data.size())
	var total := counts.x+counts.y+counts.z
	var maximum := 6 if soil_only else 5
	# Both linear roles use identical filter and repeat state. Only retry
	# when every data descriptor has an exact normal counterpart.
	if not shared and total>maximum and counts.x+counts.y<=maximum and counts.z>0:
		var signatures := {}
		for bin in groups.normal:
			signatures[bin.signature] = true
		var matches := true
		for bin in groups.data:
			if not signatures.has(bin.signature):
				matches = false
		if matches:
			return _pack(inputs,soil_only,verify_layers,true)
	if counts.x<1 or counts.y<1 or (counts.z==0)!=shared or total>maximum or maxi(counts.x,maxi(counts.y,counts.z))>4:
		return fail("actual original map descriptors exceed safe sampler groups "+str(counts)+" limit "+str(maximum))
	# The shader declares up to four arrays per category.
	var textures := {}
	for category: String in ["color","normal","data"]:
		var bins: Array = groups[category]
		for n in bins.size():
			var bin: Dictionary = bins[n]
			var layers: Array[Image] = []
			layers.assign(bin.images)
			var first: Image = layers[0]
			var cache_key := category+"/"+String(bin.signature)+"/"+str(bin.ids)
			var array := array_cache.get(cache_key) as Texture2DArray
			if array==null:
				array=Texture2DArray.new()
				if array.create_from_images(layers)!=OK:
					return fail("array upload failed "+category+" "+bin.signature)
				array_cache[cache_key] = array
			if array.get_width()!=first.get_width() or array.get_height()!=first.get_height() or array.get_format()!=first.get_format() or array.get_layers()!=layers.size() or array.has_mipmaps()!=first.has_mipmaps():
				return fail("GPU array descriptor differs from actual source "+category+" "+bin.signature)
			if verify_layers:
				for i in layers.size():
					var read: Image = array.get_layer_data(i)
					var source: Image = layers[i]
					if read==null or read.is_empty() or read.get_size()!=source.get_size() or read.get_format()!=source.get_format() or read.get_mipmap_count()!=source.get_mipmap_count() or read.get_data()!=source.get_data():
						return fail("actual GPU array layer differs from original map "+category+" "+bin.names[i])
			textures["ls_"+category+"_"+str(n)] = array
			print("COMPAT_TERRAIN_GROUP role=", "soil" if soil_only else "hybrid", " semantic=",category," descriptor=",bin.signature," layers=",layers.size()," original_roles=",bin.names)
	if shared:
		shared_layouts[Vector4i(counts.x,counts.y,counts.z,int(soil_only))] = true
	return {"counts":counts,"textures":textures,"refs":refs}


func release_images() -> void:
	# Texture2DArray resources own uploaded copies. Don't retain CPU image copies.
	images.clear()


func shader_for(counts: Vector3i, soil_only: bool, dynamic: bool) -> Shader:
	var maximum := 6 if soil_only else 5
	if counts.z==0 and not shared_layouts.has(Vector4i(counts.x,counts.y,counts.z,int(soil_only))):
		return null
	if mini(counts.x,counts.y)<1 or counts.z<0 or counts.x+counts.y+counts.z>maximum or maxi(counts.x,maxi(counts.y,counts.z))>4:
		return null
	var key := "%d_%d_%d_%d_%d" % [counts.x,counts.y,counts.z,int(soil_only),int(dynamic)]
	if shader_cache.has(key):
		return shader_cache[key]
	# Closed compile-time source variants: no sampler arrays indexed dynamically
	# and no unused role samplers. Texture2DArray layer is a regular texcoord.
	var text := "shader_type spatial;\n"
	text += "render_mode diffuse_burley, cull_disabled;\n" if soil_only else "render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;\n"
	text += "#define LS_COLOR_GROUPS %d\n#define LS_NORMAL_GROUPS %d\n#define LS_DATA_GROUPS %d\n" % [counts.x,counts.y,counts.z]
	if soil_only:
		text += "#define LS_SOIL_ONLY\n#include \"res://rendering/shaders/yard_soil_compat.gdshaderinc\"\n"
	else:
		if dynamic:
			text += "#define LS_DYNAMIC_PROBE\n"
		text += "#include \"res://rendering/shaders/roundhouse_hybrid_compat_terrain.gdshaderinc\"\n"
	var shader := Shader.new()
	shader.code = text
	var actual := {}
	for row: Dictionary in shader.get_shader_uniform_list():
		actual[String(row.name)] = true
	for category: String in ["color","normal","data"]:
		var count: int = counts.x if category=="color" else counts.y if category=="normal" else counts.z
		for i in count:
			if not actual.has("ls_"+category+"_"+str(i)):
				return null
	if not actual.has("marks") or (not soil_only and not actual.has("volume" if dynamic else "irradiance")):
		return null
	shader_cache[key] = shader
	return shader


func bind_maps(skin: ShaderMaterial, pack: Dictionary, soil_only: bool, dynamic := false) -> bool:
	if pack.is_empty():
		return false
	var shader := shader_for(pack.counts,soil_only,dynamic)
	if shader==null:
		return false
	skin.shader = shader
	for name: String in pack.textures:
		skin.set_shader_parameter(name,pack.textures[name])
	for name: String in pack.refs:
		skin.set_shader_parameter("ls_ref_"+name,pack.refs[name])
	return true
