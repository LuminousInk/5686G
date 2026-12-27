extends RefCounted

# Materials and geometry are shared by all neighbourhoods. A missing kit or
# piece lets Blocks build the original street shell at the very same address.
const ROOT := "res://texas_ruins/"
const PACK := "LoneStarCities.pck"
const Stock = preload("res://world/model_stock.gd")
const Batch = preload("res://world/static_batch.gd")
static var records := {}
static var meshes := {}
static var shapes := {}
static var loaded := {}
static var checked := false


static func ready() -> bool:
	if checked:
		return not records.is_empty()
	checked = true
	var sources: Array[String] = ["res://archive/private","user://"]
	if not OS.has_feature("editor"):
		sources.push_front(OS.get_executable_path().get_base_dir())
	elif OS.has_environment("LONESTAR_MODELS"):
		sources.push_front(OS.get_environment("LONESTAR_MODELS"))
	for dir: String in sources:
		var path := dir.path_join(PACK)
		if FileAccess.file_exists(path) and ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path),false):
			break
	if not FileAccess.file_exists(ROOT+"index.json"):
		return false
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"index.json"))
	if not index is Dictionary or index.get("version")!=1 or not index.get("models") is Dictionary:
		push_warning("Unsupported city kit")
		return false
	Stock.register_textures(index.get("textures",{}),ROOT)
	for key: String in index.models:
		var row: Dictionary = index.models[key]
		var group: String = row.get("group","")
		if not group.is_valid_filename() or group.begins_with("."):
			continue
		if row.get("dims",[]).size()==3 and row.get("origin",[]).size()==3:
			records[key] = row
	print("Lone Star • ",records.size()," city pieces indexed")
	return not records.is_empty()


static func vec(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])


static func dimensions(key: String) -> Vector3:
	return vec(records[key].dims) if records.has(key) else Vector3.ZERO


static func prepare(mesh: Mesh,group: String) -> void:
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as BaseMaterial3D
		if group=="town" and mat:
			if mat.resource_name.begins_with("rocklopoly") or mat.resource_name=="blinn24":
				mesh.surface_set_material(i,preload("res://world/sediment.gd").material())
				continue
			mat.metallic = minf(.21,mat.metallic)
			mat.roughness = maxf(.78,mat.roughness)
		if not mat or mat.has_meta(&"texas_street"):
			continue
		mat.set_meta(&"texas_street",true)
		# Window dividers and wire have UVs with no area. Trilinear
		# samples stay finite when a diagonal footprint collapses to a line.
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if group=="large-buildings" and mat.resource_name=="Glass_window":
			mat.albedo_color = Color(.21,.26,.27,.46)
		mat.vertex_color_use_as_albedo = true
		if group in ["city","large-buildings","industrial-wasteland-pack"]:
			mat.roughness = maxf(.39 if mat.resource_name=="Glass_window" else .71,mat.roughness)
		if mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS


static func acquire(key: String) -> Mesh:
	if not records.has(key):
		return null
	var group: String = records[key].group
	if not loaded.has(group):
		loaded[group] = true
		var path := ROOT+group+"/model.glb"
		if ResourceLoader.exists(path,"PackedScene"):
			var scene := load(path) as PackedScene
			if scene:
				var root := scene.instantiate()
				var nodes := root.find_children("*","MeshInstance3D",true,false)
				if root is MeshInstance3D:
					nodes.append(root)
				for piece: MeshInstance3D in nodes:
					var id := String(piece.name)
					if not records.has(id) and piece.mesh:
						id = piece.mesh.resource_name
					if records.has(id) and records[id].group==group and piece.mesh:
						prepare(piece.mesh,group)
						meshes[id] = piece.mesh
				root.free()
	return meshes.get(key)


static func add(job: Dictionary,key: String,pose: Transform3D,tint: Color,solid := false) -> bool:
	var mesh := acquire(key)
	if not mesh:
		return false
	if not job.parts.has(key):
		var batch := Batch.new()
		batch.template = mesh
		job.parts[key] = batch
	# The cook measures the post-simplification bottom centre for each piece.
	pose = pose.translated_local(vec(records[key].origin))
	job.parts[key].add(pose,tint)
	if solid:
		# A single concave shape per unique shell. Preserve the actual openings,
		# stairs and balconies, even when nearby lots face a different street.
		if not shapes.has(key):
			var collision := mesh.create_trimesh_shape()
			if collision:
				collision.backface_collision = true
			shapes[key] = collision
		if shapes[key]:
			var body: StaticBody3D = job.body
			var owner := body.create_shape_owner(body)
			body.shape_owner_set_transform(owner,pose)
			body.shape_owner_add_shape(owner,shapes[key])
	return true


static func publish(job: Dictionary) -> void:
	if job.parts.is_empty():
		return
	var counts := {}
	for key: String in job.parts:
		var batch = job.parts[key]
		counts[key] = batch.poses.size()
		var span := 174.
		if key.begins_with("municipal_") or key.begins_with("tower_") or key in ["drygoods","shelter","exchange"]:
			span = 875.
		elif key in ["bluff","breaker","redoubt","lookout"]:
			span = 965.
		elif key in ["hauler","roadster","crawler","feeder","junction"] or key.begins_with("lamp_"):
			span = 315.
		batch.publish(job.body,key,null,span)
	job.body.set_meta("street_pieces",counts)
