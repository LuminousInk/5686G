extends SceneTree

# Build a private native library outside the checkout. Collision is cut from
# the same metres-space triangles as the render mesh, including openings.
const ROOT := "res://archive/north_route/"
const COUNTRY := "5baeea5c198385ea10c13eab9092737e6c0dc7215305d639c9b725df27b670ff"
var sources: String
var dest: String
var promoted := {}
var max_px := 0
var packed: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3:
		printerr("Expected extracted directory, destination and country.png")
		quit(1)
		return
	sources = args[0]
	dest = args[1]
	if not dest.is_absolute_path() or dest.begins_with(ProjectSettings.globalize_path("res://")):
		printerr("Choose private storage outside the checkout")
		quit(1)
		return
	var rows = JSON.parse_string(FileAccess.get_file_as_string(sources.path_join("parts.json")))
	if not rows is Dictionary or rows.is_empty() or DirAccess.make_dir_recursive_absolute(dest)!=OK:
		quit(1)
		return
	if FileAccess.get_sha256(args[2])!=COUNTRY:
		printerr("Expected the verified 8603000671 road transfers")
		quit(1)
		return
	var keys: Array = rows.keys()
	keys.sort()
	for key: String in keys:
		if not bake(key,rows[key]):
			printerr("Could not bake ",key)
			quit(1)
			return
	var path := dest.path_join("LoneStarNorth.pck")
	var bundle := PCKPacker.new()
	if bundle.pck_start(path)!=OK or bundle.add_file(ROOT+"country.png",args[2])!=OK:
		quit(1)
		return
	for key in packed:
		var file := key+".scn"
		if bundle.add_file(ROOT+file,dest.path_join(file))!=OK:
			quit(1)
			return
	if bundle.flush()!=OK:
		quit(1)
		return
	print("PASS ",packed.size()," scenes, largest texture axis ",max_px,", PCK ",FileAccess.get_sha256(path))
	quit(0)


func promote(texture: Texture2D, normal: bool) -> Texture2D:
	if not texture:
		return null
	if not promoted.has(texture):
		var image := texture.get_image()
		if not image or image.is_empty():
			return null
		max_px = maxi(max_px,maxi(image.get_width(),image.get_height()))
		if max_px>2048 or image.generate_mipmaps(normal)!=OK:
			return null
		promoted[texture] = ImageTexture.create_from_image(image)
	return promoted[texture]


func surfaces(mesh: Mesh) -> bool:
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if not mat:
			return false
		if mat.albedo_texture:
			mat.albedo_texture = promote(mat.albedo_texture,false)
			if not mat.albedo_texture:
				return false
		elif mat.albedo_color.a>=.5:
			return false
		if mat.normal_texture:
			mat.normal_texture = promote(mat.normal_texture,true)
			if not mat.normal_texture:
				return false
	return true


func bake(key: String, spec: Dictionary) -> bool:
	var path := sources.path_join(key+".glb")
	if not key.is_valid_identifier() or FileAccess.get_sha256(path)!=spec.sha256:
		return false
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	state.set_handle_binary_image(GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED)
	state.create_animations = false
	if gltf.append_from_file(path,state)!=OK:
		return false
	var lods := 0
	for row in state.get_meshes():
		var raw := row.get_mesh() as ImporterMesh
		raw.generate_lods(60.,25.,[])
		for i in raw.get_surface_count():
			lods += raw.get_surface_lod_count(i)
	var original := gltf.generate_scene(state)
	if not original:
		return false
	var body: Node3D = Node3D.new() if spec.collision=="none" else StaticBody3D.new()
	body.name = key
	promoted.clear()
	var vertices := PackedVector3Array()
	var pieces := original.find_children("*","MeshInstance3D",true,false)
	if original is MeshInstance3D:
		pieces.append(original)
	for node: MeshInstance3D in pieces:
		if not node.mesh or not surfaces(node.mesh):
			return false
		var pose := node.transform
		var parent := node.get_parent()
		while parent is Node3D:
			pose = parent.transform*pose
			parent = parent.get_parent()
		var part := MeshInstance3D.new()
		part.mesh = node.mesh
		part.name = "Part%d" % body.get_child_count()
		part.transform = pose
		body.add_child(part)
		part.owner = body
		vertices.append_array(pose*part.mesh.get_faces())
	original.free()
	if vertices.size()!=int(spec.triangles)*3 or vertices.is_empty():
		printerr("Imported triangle count ",vertices.size()/3," expected ",spec.triangles)
		return false
	var shape := AABB(vertices[0],Vector3.ZERO)
	for v in vertices:
		shape = shape.expand(v)
	var size := Vector3(spec.size[0],spec.size[1],spec.size[2])
	if shape.size.distance_to(size)>.006 or shape.get_center().distance_to(.5*size.y*Vector3.UP)>.006:
		printerr("Imported metre bounds ",shape," expected ",size)
		return false
	if body is StaticBody3D:
		var hit := CollisionShape3D.new()
		hit.name = "Contact"
		if spec.collision=="hull":
			var hull := ConvexPolygonShape3D.new()
			hull.points = vertices
			hit.shape = hull
		elif spec.collision=="surface":
			var mesh_shape := ConcavePolygonShape3D.new()
			mesh_shape.backface_collision = true
			mesh_shape.set_faces(vertices)
			hit.shape = mesh_shape
		else:
			return false
		body.add_child(hit)
		hit.owner = body
	body.set_meta("asset_id",spec.id)
	body.set_meta("source_node",int(spec.node))
	body.set_meta("grade",spec.grade)
	body.set_meta("part",key)
	body.set_meta("bounds",shape)
	body.set_meta("triangles",vertices.size()/3)
	body.set_meta("lods",lods)
	body.set_meta("collision",spec.collision)
	var scene := PackedScene.new()
	if scene.pack(body)!=OK:
		return false
	body.free()
	assign_ids(scene)
	var out := dest.path_join(key+".scn")
	if ResourceSaver.save(scene,out,ResourceSaver.FLAG_COMPRESS)!=OK or not ResourceLoader.get_dependencies(out).is_empty():
		return false
	packed.append(key)
	print(key," ",shape.size," surfaces ",pieces.size()," lods ",lods," triangles ",vertices.size()/3)
	return true


# Only local editor IDs are randomized by pack(). Assign them in authored
# order so a second build on the pinned Godot release is byte reproducible.
func assign_ids(scene: PackedScene) -> void:
	var rows: Dictionary = scene.get("_bundled")
	var ids: PackedInt32Array = rows.node_ids
	for i in ids.size():
		ids[i] = i+1
	rows.node_ids = ids
	scene.set("_bundled",rows)
	name_resources(scene,{})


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
