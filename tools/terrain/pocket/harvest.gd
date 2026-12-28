extends SceneTree

# Owner build tool. Collect the rendered meshes of the real streamed towns,
# in metres, before reducing them for the small standalone driving viewer.
# Run on the mounted private project. Never put its output in the repository.
var drive
var world
var destination := ""
var manifest := {"v":1,"surfaces":[],"decals":[],"groups":{},"textures":{}}
var geo: FileAccess
var placements: FileAccess
var written := {}
var textures := {}
var models := {}
var group_name := ""
var isolated := Transform3D.IDENTITY
var ids := 0
var start := 0


func _initialize() -> void:
	capture.call_deferred()


func begin(id: String, relative := Transform3D.IDENTITY) -> void:
	group_name = id
	start = ids
	isolated = relative


func finish() -> void:
	manifest.groups[group_name] = [start,ids-start]
	print(group_name,"  poses ",ids-start,"  totals ",ids," placements, ",manifest.surfaces.size(),
		" surfaces, ",textures.size()," maps")


func texture(source: Texture2D) -> int:
	if not source or source is ViewportTexture:
		return -1
	var key := source.resource_path
	if key.is_empty():
		key = str(source.get_instance_id())
	if textures.has(key):
		return textures[key]
	var pixels := source.get_image()
	if pixels==null or pixels.is_empty() or (pixels.is_compressed() and pixels.decompress()!=OK):
		return -1
	pixels.clear_mipmaps()
	if pixels.get_format()!=Image.FORMAT_RGBA8:
		pixels.convert(Image.FORMAT_RGBA8)
	var id := textures.size()
	var path := destination.path_join("albedo%d.png"%id)
	if pixels.save_png(path)!=OK:
		push_error("Texture cannot be written: "+path)
		return -1
	textures[key] = id
	manifest.textures[str(id)] = [source.resource_path,pixels.get_width(),pixels.get_height()]
	return id


func surface(mesh: Mesh,i: int,mat: Material,subject: String) -> int:
	var tint := Color.WHITE
	var image := -1
	var shader := ""
	var transparent := false
	if mat is BaseMaterial3D:
		tint = mat.albedo_color
		image = texture(mat.albedo_texture)
		transparent = mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED
	elif mat is ShaderMaterial and mat.shader:
		shader = mat.shader.resource_path.get_file()
		if shader=="granite.gdshader":
			image = texture(mat.get_shader_parameter("sandstone"))
		if shader in ["pavement.gdshader","ruts.gdshader","scrub.gdshader","contact.gdshader","plume.gdshader"]:
			return -1
	var src := mesh.surface_get_arrays(i)
	if src.is_empty() or src[Mesh.ARRAY_VERTEX]==null or not src[Mesh.ARRAY_VERTEX] is PackedVector3Array:
		return -1
	var row: Dictionary = {"name":subject,"shader":shader,"path":mesh.resource_path,"title":mesh.resource_name,
		"color":[tint.r,tint.g,tint.b,tint.a],"texture":image,"cut":transparent,"part":i,"offset":geo.get_position(),"lengths":[]}
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		var attr = src[slot]
		if attr==null:
			row.lengths.append(0)
		else:
			var bytes: PackedByteArray = attr.to_byte_array()
			row.lengths.append(bytes.size())
			geo.store_buffer(bytes)
	manifest.surfaces.append(row)
	return manifest.surfaces.size()-1


func geometry(node: GeometryInstance3D,mesh: Mesh) -> Array:
	var signature := str(mesh.get_instance_id())+"@"+str(node.material_override.get_instance_id() if node.material_override else 0)
	if node is MeshInstance3D and node.get_surface_override_material_count():
		for i in node.get_surface_override_material_count():
			var override: Material = node.get_surface_override_material(i)
			if override:
				signature += ":"+str(i)+"-"+str(override.get_instance_id())
	if models.has(signature):
		return models[signature]
	var parts := []
	var title := String(node.name).get_slice("@",0)
	if title.is_empty():
		title = node.get_parent().name
	for i in mesh.get_surface_count():
		var mat := node.material_override
		if not mat and node is MeshInstance3D:
			mat = node.get_surface_override_material(i)
		if not mat:
			mat = node.mesh.surface_get_material(i) if node is MeshInstance3D else mesh.surface_get_material(i)
		var index := surface(mesh,i,mat,title)
		if index>=0:
			parts.append(index)
	models[signature] = parts
	return parts


func axes(t: Transform3D) -> PackedFloat32Array:
	var b := t.basis
	var p := t.origin
	return PackedFloat32Array([b.x.x,b.x.y,b.x.z,b.y.x,b.y.y,b.y.z,b.z.x,b.z.y,b.z.z,p.x,p.y,p.z])


func place(indices: Array,pose: Transform3D,tint: Color,reach: float) -> void:
	if not pose.is_finite() or absf(pose.basis.determinant())<1.e-14:
		return
	var data := axes(pose)
	data.append_array(PackedFloat32Array([tint.r,tint.g,tint.b,reach]))
	var payload := data.to_byte_array()
	for index: int in indices:
		placements.store_32(index)
		placements.store_buffer(payload)
		ids += 1


func collect(obj: Node3D) -> void:
	var placed := 0
	for child: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
		if child.get_parent().name.ends_with("Track"):
			continue
		if not child.mesh or not child.is_visible_in_tree() or child.get_parent().name.ends_with("Pavement"):
			continue
		if child.name in ["TireTracks","Blob","Shadow","Dust","Smoke","ContactPatch"]:
			continue
		var mesh: Mesh = child.mesh
		if child.skin and child.get_node_or_null(child.skeleton):
			var neutral := child.bake_mesh_from_current_skeleton_pose()
			if neutral:
				neutral.resource_name = mesh.resource_name
				mesh = neutral
		var indices := geometry(child,mesh)
		if indices.is_empty():continue
		var pose := isolated*child.global_transform
		if group_name=="car" and child.get_parent() is VehicleWheel3D:
			var wheel: VehicleWheel3D = child.get_parent()
			pose = child.transform
			manifest["wheel"+str(indices[0])] = [signf(wheel.position.x),signf(wheel.position.z)]
		place(indices,pose,Color.WHITE,child.visibility_range_end)
	for node: MultiMeshInstance3D in obj.find_children("*","MultiMeshInstance3D",true,false):
		if node.get_parent().name.ends_with("Track"):
			continue
		var group := node.multimesh
		if not group or not group.mesh or not node.is_visible_in_tree() or node.name in ["Prairie","WashGravel","Scree"]:
			continue
		var indices := geometry(node,group.mesh)
		if indices.is_empty():continue
		var parent := isolated*node.global_transform
		var limit := group.visible_instance_count if group.visible_instance_count>=0 else group.instance_count
		for j in limit:
			var t := parent*group.get_instance_transform(j)
			var tint := group.get_instance_color(j) if group.use_colors else Color.WHITE
			place(indices,t,tint,node.visibility_range_end)
			placed += 1
	for text: Label3D in obj.find_children("*","Label3D",true,false):
		if text.is_visible_in_tree() and text.pixel_size>0 and not text.text.is_empty():
			var c := text.modulate
			manifest.decals.append([group_name,text.text,axes(isolated*text.global_transform),
				text.font_size*text.pixel_size,[c.r,c.g,c.b]])
	if placed>0 and ids<=start:
		push_error("No instance data. Use the GL renderer with --resolution 64x64.")


func record_once(key: String,node: Node3D) -> void:
	if written.has(key):
		return
	begin(key)
	collect(node)
	finish()
	written[key] = true


# Streaming a sector from its highway marker can leave the room shells
# unloaded. Use the normal approach path once per door in the paused export.
func enter_rooms(sector: Node3D) -> void:
	for marker in sector.get_children():
		if not marker.is_in_group(&"room_approach") or marker.room:
			continue
		var viewer: Node3D = marker.game.car if marker.game.car.driving else marker.game.player
		var prior := viewer.global_transform
		viewer.global_position = marker.to_global(marker.ENTRY[marker.key])
		marker.check()
		viewer.global_transform = prior


func stream(at: Vector3) -> void:
	drive.eye.position = at+Vector3.UP*8.
	drive.stream(at,true)
	while world.sectors.jobs or world.sectors.building or world.sectors.pending or world.cities.busy():
		for i in 90:
			world.sectors._process(1./24.)
			world.cities._process(1./24.)
		await process_frame
	await process_frame
	for key: int in world.chunks:
		record_once("strip"+str(key),world.chunks[key])
	for key: String in world.sectors.loaded:
		if key!="boneyard" and not written.has("sector_"+key):
			enter_rooms(world.sectors.loaded[key])
			record_once("sector_"+key,world.sectors.loaded[key])
	for key: String in world.population.active:
		record_once("work_"+key,world.population.active[key].body)
	for key in world.cities.active:
		record_once("city_"+str(key),world.cities.active[key])


func freight() -> void:
	var transit = world.population.traffic
	var fleets := []
	for route: Dictionary in transit.routes:
		var trips := []
		for vehicle: Dictionary in route.convoys:
			trips.append([vehicle.key,vehicle.distance])
			var key := "truck_"+str(vehicle.key)
			if written.has(key):
				continue
			var sample: Dictionary = {"tires":[],"rig":null,"key":vehicle.key}
			transit.spawn(sample,route,Transform3D.IDENTITY)
			if sample.rig:
				record_once(key,sample.rig)
				transit.unload(sample)
		fleets.append([route.name,route.speed,route.margin,route.lane,route.length,trips])
	manifest["freight"] = fleets


func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--range-debug" in args or args.size()<2 or not args[1].is_absolute_path() or args[1].begins_with(ProjectSettings.globalize_path("res://")):
		push_error("Use -- --range-debug /absolute/private/path [sunset]")
		quit(1)
		return
	destination = args[1]
	DirAccess.make_dir_recursive_absolute(destination)
	geo = FileAccess.open(destination.path_join("meshes.bin"),FileAccess.WRITE)
	placements = FileAccess.open(destination.path_join("layout.bin"),FileAccess.WRITE)
	if not geo or not placements:
		push_error("Could not open intermediate files")
		quit(1)
		return
	root.disable_3d = true
	var scene := load("res://main.tscn").instantiate() as Node
	root.add_child(scene)
	current_scene = scene
	drive = scene.get_node("RangeDrive")
	world = drive.world
	paused = true
	for j in 3:await process_frame
	manifest.destinations = drive.atlas
	manifest.start = axes(drive.car.global_transform)
	begin("car",drive.car.global_transform.affine_inverse())
	collect(drive.car)
	finish()
	freight()
	await stream(drive.car.global_position)
	if not "sunset" in args:
		for id: String in drive.atlas:
			if id in ["boneyard","sunset"] or id in drive.stops.posts:continue
			var row: Array = drive.atlas[id]
			await stream(Vector3(row[1],0.,row[2]))
		for k in range(0,29,4):
			var t: Vector3 = world.roads[0].at_north((k+.46)*500.)+world.position
			await stream(t)
	geo.close()
	placements.close()
	var index := FileAccess.open(destination.path_join("source.json"),FileAccess.WRITE)
	index.store_string(JSON.stringify(manifest))
	index.close()
	print("Scene saved")
	quit()
