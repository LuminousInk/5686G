extends SceneTree

const Kit = preload("res://first_watch/stage/hardware.gd")
const Workshop = preload("res://first_watch/stage/workshop.gd")
const N := "res://rendering/materials/iron_normal.png"
const ORM := "res://rendering/materials/iron_orm.png"
var bad := 0

func require(ok: bool, label: String) -> void:
	if not ok:
		bad += 1
		push_error("RATION_PBR_HOLD "+label)

func sha_bytes(data: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode()

# Stable traversal by child order, not generated object instance names.
func signature(node: Node, doors: Array[MeshInstance3D], rows: Array) -> void:
	var row := {"type":node.get_class()}
	if node is Node3D:
		var spatial := node as Node3D
		row["transform"] = str(spatial.transform)
		row["visible"] = spatial.visible
	if node is MeshInstance3D:
		var m := node as MeshInstance3D
		var parts: Array = []
		for i in m.mesh.get_surface_count():
			parts.append(sha_bytes(var_to_bytes(m.mesh.surface_get_arrays(i))))
		row["mesh_source_arrays_sha256"] = parts
		row["cast_shadow"] = m.cast_shadow
		var material := m.material_override as StandardMaterial3D
		if material:
			var mat := {"albedo":str(material.albedo_color),"metallic":material.metallic,"specular":material.metallic_specular,"glow":material.emission_enabled,"emission":str(material.emission),"emission_energy":material.emission_energy_multiplier}
			if node not in doors:
				mat["roughness"] = material.roughness
				mat["normal"] = material.normal_enabled
				mat["ao"] = material.ao_enabled
				mat["triplanar"] = material.uv1_triplanar
			row["material"] = mat
	if node is Label3D:
		var label := node as Label3D
		row["text"] = label.text
		row["font"] = label.font.resource_path
		row["font_size"] = label.font_size
		row["pixel_size"] = label.pixel_size
	if node is OmniLight3D:
		var light := node as OmniLight3D
		row["color"] = str(light.light_color)
		row["energy"] = light.light_energy
		row["range"] = light.omni_range
		row["shadow"] = light.shadow_enabled
	rows.append(row)
	for child in node.get_children():
		signature(child,doors,rows)

var output: String
var camera: Camera3D
var sun: DirectionalLight3D
var scene_environment: Environment

func _initialize() -> void:
	call_deferred("run")

func frame(tag: String) -> String:
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image==null or image.get_size()!=Vector2i(960,720):
		require(false,"real framebuffer dimensions "+tag)
		return ""
	var file := output.path_join(tag+".png")
	require(not FileAccess.file_exists(file) and image.save_png(file)==OK,"fresh actual PNG "+tag)
	return FileAccess.get_sha256(file)

func compare_view(tag: String, work: Node3D, body: StaticBody3D, doors: Array[MeshInstance3D], ambient_only: bool) -> void:
	sun.visible=not ambient_only
	var original: Array[Material] = []
	for door in doors:
		original.append(door.material_override)
	var baseline: Array = []
	signature(body,doors,baseline)
	var bounds: Rect2
	var started := false
	for door in doors:
		var box := door.mesh.get_aabb()
		for corner in 8:
			var world := door.global_transform*box.get_endpoint(corner)
			var pixel := camera.unproject_position(world)
			require(not camera.is_position_behind(world) and Rect2(48,36,864,648).has_point(pixel),"both full doors framed")
			if not started:
				bounds=Rect2(pixel,Vector2.ZERO)
				started=true
			else:
				bounds=bounds.expand(pixel)
	var a: String = await frame(tag+"-A")
	var aa: String = await frame(tag+"-AA")
	OS.set_environment("LONESTAR_RATION_PBR_STUDY","1")
	for door in doors:
		work.call("_ration_finish_study",door)
		var m := door.material_override as StandardMaterial3D
		require(m!=null and m!=original[0] and m.normal_enabled and m.normal_texture.resource_path==N and m.roughness_texture.resource_path==ORM and m.ao_texture.resource_path==ORM and m.uv1_triplanar,"selected exact native materials")
	OS.unset_environment("LONESTAR_RATION_PBR_STUDY")
	var changed: Array = []
	signature(body,doors,changed)
	require(sha_bytes(var_to_bytes(baseline))==sha_bytes(var_to_bytes(changed)),"native geometry and protected props exact")
	var b: String = await frame(tag+"-B")
	for i in doors.size():
		doors[i].material_override=original[i]
	var restored: String = await frame(tag+"-R")
	require(a.length()==64 and a==aa and a==restored and b.length()==64,"exact A/A/restore PNG identity")
	print("RATION_RENDER_VIEW ",JSON.stringify({"view":tag,"scope":"detached original source method, fixed studio lighting, not gameplay", "A":a,"AA":aa,"B":b,"R":restored,"roi":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"geometry":sha_bytes(var_to_bytes(baseline)),"camera":str(camera.global_transform)}))

func run() -> void:
	output=OS.get_environment("RATION_RENDER_OUTPUT")
	if DisplayServer.get_name()=="headless" or output.is_empty() or not DirAccess.dir_exists_absolute(output) or not OS.has_feature("editor"):
		quit(2)
		return
	root.size=Vector2i(960,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d=Viewport.MSAA_DISABLED
	OS.unset_environment("LONESTAR_RATION_PBR_STUDY")
	var body := StaticBody3D.new()
	body.name="SupplyLocker"
	root.add_child(body)
	var work := Workshop.new()
	work.k=Kit.new()
	work._locker(body)
	var doors: Array[MeshInstance3D] = []
	var chest:=body.get_node("RationChest")
	for node in chest.get_children():
		if node is MeshInstance3D and node.mesh.get_aabb().size.distance_to(Vector3(.46,1.73,.042))<.00001:
			doors.append(node)
	var rows:Array=[]
	signature(body,doors,rows)
	require(doors.size()==2 and rows.size()==31 and sha_bytes(var_to_bytes(rows))=="1c48004ca4b8d9965de9d9aeeae95fa68c6bcd1401fbdfac6b09d9cebd1e83fd","exact actual native original property receipt")
	if bad:
		work.free()
		body.free()
		quit(2)
		return
	var env := WorldEnvironment.new()
	scene_environment=Environment.new()
	scene_environment.background_mode=Environment.BG_COLOR
	scene_environment.background_color=Color(.11,.12,.13)
	scene_environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	scene_environment.ambient_light_color=Color(.82,.83,.85)
	scene_environment.ambient_light_energy=.75
	scene_environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	env.environment=scene_environment
	root.add_child(env)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-45,-140,0)
	sun.light_energy=.85
	sun.shadow_enabled=false
	root.add_child(sun)
	camera=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(1.1,.25,-3.5)
	camera.look_at(Vector3(0,0,-.30),Vector3.UP)
	camera.fov=45.
	camera.current=true
	await compare_view("sunlit",work,body,doors,false)
	await compare_view("shade",work,body,doors,true)
	work.free()
	body.free()
	quit(0 if bad==0 else 2)
