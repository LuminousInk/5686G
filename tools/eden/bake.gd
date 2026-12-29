extends SceneTree

# Convert the CC0 trees once, outside res://. No in-game glTF parsing.
const ROOT := "res://archive/eden_canopy/"
const OUT := "LoneStarEden.pck"
const LAYERS := 3
var promoted := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3:
		printerr("Supply the prepared GLB directory, output directory and source manifest")
		quit(1)
		return
	var dest := args[1]
	if not dest.is_absolute_path() or dest.begins_with(ProjectSettings.globalize_path("res://")):
		printerr("Bake into an absolute directory outside the project")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(dest)!=OK:
		quit(1)
		return
	var spec = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	var bundle := PCKPacker.new()
	var archive := dest.path_join(OUT)
	if not spec is Dictionary or bundle.pck_start(archive)!=OK:
		quit(1)
		return
	var keys: Array = spec.models.keys()
	keys.sort()
	for key: String in keys:
		var filename := key+".res"
		var path := dest.path_join(filename)
		if not bake(args[0].path_join(key+".glb"),spec.models[key],path):
			printerr("Cannot bake tree ",key)
			quit(1)
			return
		if bundle.add_file(ROOT+filename,path)!=OK:
			quit(1)
			return
	if bundle.flush()!=OK:
		quit(1)
		return
	print("Eden canopy ",keys.size()," trees, ",LAYERS," mesh levels and 64 angular views each, SHA256 ",FileAccess.get_sha256(archive))
	quit(0)


func bake(path: String, entry: Dictionary, dest: String) -> bool:
	var reader := GLTFDocument.new()
	var state := GLTFState.new()
	state.create_animations = false
	if reader.append_from_file(path,state)!=OK:
		return false
	var model := reader.generate_scene(state)
	if not model:
		return false
	var levels: Array[Mesh] = []
	levels.resize(LAYERS)
	for child: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var index := child.name.trim_prefix("TreeLOD").to_int()
		if index<0 or index>=LAYERS or levels[index] or not child.transform.is_equal_approx(Transform3D.IDENTITY):
			model.free()
			return false
		levels[index] = child.mesh
	model.free()
	if levels.has(null):
		return false
	var main := levels[0] as ArrayMesh
	var surface := main.surface_get_material(0) as StandardMaterial3D
	if not surface or not surface.albedo_texture or not surface.normal_texture or not surface.normal_enabled:
		return false
	var albedo := surface.albedo_texture.get_image().duplicate() as Image
	promoted.clear()
	for field in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture"]:
		var tex: Texture2D = surface.get(field)
		if not tex:
			return false
		if not promoted.has(tex):
			var img := tex.get_image().duplicate() as Image
			var normal: bool = field=="normal_texture"
			if img.get_width()>1024 or img.get_height()>1024 or img.generate_mipmaps(normal)!=OK:
				return false
			var source := Image.COMPRESS_SOURCE_NORMAL if normal else Image.COMPRESS_SOURCE_GENERIC
			if img.compress(Image.COMPRESS_S3TC,source)!=OK:
				return false
			promoted[tex] = ImageTexture.create_from_image(img)
		surface.set(field,promoted[tex])
	var counts := PackedInt32Array()
	for i in LAYERS:
		var mesh := levels[i] as ArrayMesh
		var bounds := mesh.get_aabb()
		if mesh.get_surface_count()!=1 or absf(bounds.position.y)>.001 or bounds.size.y<.57:
			printerr("Invalid root at ",entry.file," level ",i,": ",bounds)
			return false
		var faces: int = mesh.surface_get_array_index_len(0)/3
		if i>0 and faces>=counts[-1]:
			return false
		counts.append(faces)
		if i==0:
			if not is_equal_approx(bounds.size.y,1.) or faces<90000:
				return false
		else:
			levels[i] = distance_mesh(mesh,albedo,i==1)
	var extent := FileAccess.get_file_as_string(path.get_basename()+".extent").to_float()
	var color := tile_sheet(path.get_basename()+".color",false)
	var direction := tile_sheet(path.get_basename()+".normal",true)
	if not color or not direction or extent<1. or extent>2.1:
		return false
	main.set_meta("extent",extent)
	main.set_meta("views",color)
	main.set_meta("normals",direction)
	main.set_meta("source",entry.file)
	main.set_meta("sha256",entry.sha256)
	main.set_meta("faces",counts)
	main.set_meta("levels",levels.slice(1))
	name_resources(main,{})
	print(entry.file," ",counts)
	return ResourceSaver.save(main,dest,ResourceSaver.FLAG_COMPRESS)==OK and ResourceLoader.get_dependencies(dest).is_empty()


# Never interpolate across unrelated leaves of a UV atlas at distance. Use
# the original albedo sampled at each remaining vertex of the reduced mesh.
func tile_sheet(path: String, normal: bool) -> Texture2D:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size()!=2048*2048*4:
		return null
	var img := Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,bytes)
	img.fix_alpha_edges()
	if normal:
		img.convert(Image.FORMAT_RGB8)
	if img.generate_mipmaps(normal)!=OK or img.compress(Image.COMPRESS_S3TC)!=OK:
		return null
	return ImageTexture.create_from_image(img)


func distance_mesh(mesh: Mesh, albedo: Image, full: bool) -> Mesh:
	var data := mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var colors := PackedColorArray()
	colors.resize(uv.size())
	var width := albedo.get_width()
	var height := albedo.get_height()
	for j in uv.size():
		var u := clampi(int(uv[j].x*width),0,width-1)
		var v := clampi(int(uv[j].y*height),0,height-1)
		colors[j] = albedo.get_pixel(u,v)
	if full:
		# Mark every triangle that straddles two atlas islands. At these
		# vertices the material uses the sampled surface colour instead.
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for k in range(0,indices.size(),3):
			var a := indices[k]
			var b := indices[k+1]
			var c := indices[k+2]
			if maxf(uv[a].distance_squared_to(uv[b]),maxf(uv[b].distance_squared_to(uv[c]),
					uv[c].distance_squared_to(uv[a])))>.0049:
				colors[a].a = 0.
				colors[b].a = 0.
				colors[c].a = 0.
	else:
		data[Mesh.ARRAY_TEX_UV] = null
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TANGENT] = null
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .93
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	result.surface_set_material(0,mat)
	return result


func name_resources(value: Variant, seen: Dictionary) -> void:
	if value is Array:
		for item in value:
			name_resources(item,seen)
	elif value is Dictionary:
		for key in value:
			name_resources(value[key],seen)
	elif value is Resource and not seen.has(value):
		seen[value] = true
		value.resource_scene_unique_id = "%s_%04d" % [value.get_class(),seen.size()]
		for field in value.get_property_list():
			if field.usage & PROPERTY_USAGE_STORAGE:
				name_resources(value.get(field.name),seen)
