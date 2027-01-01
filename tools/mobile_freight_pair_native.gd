extends SceneTree

# Standalone source-matched existing freight 2K/1K pair fixture. Run only in a fresh
# isolated copy with original GLTF/bin/color/normal/ORM source bytes, and
# exactly the two reviewed import size limits. No campaign or owner source.
const SIZE := Vector2i(960,540)
const ASSETS := {
	"boxcar_gate": {"indices":72510,"vertices":37410,"shots":[["wide",Vector3(7.92,6.2022,9.68),Vector3(0.,1.778,0.),45.],["close",Vector3(2.,3.2,6.5),Vector3(1.,1.9,3.),45.]]},
	"tankcar_soot": {"indices":61662,"vertices":29274,"shots":[["wide",Vector3(5.1,4.8,7.2),Vector3(0.,1.8845,0.),45.],["close",Vector3(1.7,3.38,5.1),Vector3(1.2,1.88,0.),45.]]},
	"flatcar_load": {"indices":57024,"vertices":27508,"shots":[["wide",Vector3(7.37,5.471,10.72),Vector3(0.,1.25,0.),45.],["close",Vector3(3.,2.75,6.1),Vector3(2.5,1.25,0.),45.]]},
	"tanker_bone": {"indices":76224,"vertices":36184,"shots":[["wide",Vector3(7.37,6.2785,10.72),Vector3(0.,2.0575,0.),45.],["close",Vector3(3.,3.5575,6.1),Vector3(2.5,2.0575,0.),45.]]},
	"tanker_soot": {"indices":75852,"vertices":36137,"shots":[["wide",Vector3(7.37,6.2785,10.72),Vector3(0.,2.0575,0.),45.],["close",Vector3(3.,3.5575,6.1),Vector3(2.5,2.0575,0.),45.]]}
}
var asset_id := OS.get_environment("FREIGHT_QA_ID")
var source_path := ""
var color_path := ""
var normal_path := ""
var orm_path := ""
var failure := 0
var success := 0
var out := OS.get_environment("FLATCAR_QA_DIR")
var cap := int(OS.get_environment("FLATCAR_QA_LIMIT"))
var frames: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	print("FREIGHT_PAIR ", "PASS " if ok else "FAIL ", label)
	if ok:
		success+=1
	else:
		failure+=1
	return ok

func digest(value: Variant) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(value))
	return context.finish().hex_encode()

func texture_info(texture: Texture2D) -> Dictionary:
	if texture==null:
		return {}
	var image := texture.get_image()
	return {"path":texture.resource_path,"size":[texture.get_width(),texture.get_height()],
		"format":int(image.get_format()) if image else -1,"compressed":image.is_compressed() if image else false,
		"has_mipmaps":image.has_mipmaps() if image else false}

func texture_exact(texture: Texture2D,path: String,edge: int) -> bool:
	return texture!=null and texture.resource_path==path and texture.get_width()==edge and texture.get_height()==edge

func capture(camera: Camera3D,label: String) -> bool:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image==null or image.get_size()!=SIZE or image.is_empty():
		return false
	var path := out.path_join(label+".png")
	if image.save_png(path)!=OK:
		return false
	frames.append({"id":label,"sha256":FileAccess.get_sha256(path),
		"eye":[camera.global_position.x,camera.global_position.y,camera.global_position.z],
		"forward":[-camera.global_transform.basis.z.x,-camera.global_transform.basis.z.y,-camera.global_transform.basis.z.z],
		"fov":camera.fov,"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)})
	return true

func run() -> void:
	if not check(ASSETS.has(asset_id) and cap in [1024,2048] and not out.is_empty() and DirAccess.dir_exists_absolute(out) and DisplayServer.get_name()!="headless","bounded isolated actual display/config"):
		finish()
		return
	if not check(RenderingServer.get_current_rendering_method()=="gl_compatibility","actual Compatibility renderer"):
		finish()
		return
	var base := "res://archive/freight/"+asset_id
	source_path=base+".gltf"
	color_path=base+"_color.png"
	normal_path=base+"_normal.png"
	orm_path=base+"_orm.png"
	var packed := load(source_path) as PackedScene
	if not check(packed!=null,"original named freight packed scene"):
		finish()
		return
	var model := packed.instantiate()
	root.add_child(model)
	var visuals: Array[Node]=model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		visuals.push_front(model)
	if not check(visuals.size()==1 and visuals[0] is MeshInstance3D,"one native original mesh"):
		finish()
		return
	var mesh_node := visuals[0] as MeshInstance3D
	var mesh: Mesh=mesh_node.mesh
	if not check(mesh!=null and mesh.get_surface_count()==1 and mesh_node.material_override==null,"one original native surface"):
		finish()
		return
	var arrays: Array=mesh.surface_get_arrays(0)
	if not check(arrays.size()==Mesh.ARRAY_MAX and not arrays[Mesh.ARRAY_VERTEX].is_empty() and not arrays[Mesh.ARRAY_TEX_UV].is_empty() and not arrays[Mesh.ARRAY_TANGENT].is_empty() and arrays[Mesh.ARRAY_INDEX].size()==ASSETS[asset_id].indices and arrays[Mesh.ARRAY_VERTEX].size()==ASSETS[asset_id].vertices,"actual native source geometry, UV, tangents and indices"):
		finish()
		return
	var geometry := digest(arrays)
	var transform_hash := digest(mesh_node.global_transform)
	var box := mesh.get_aabb()
	var material := mesh.surface_get_material(0) as BaseMaterial3D
	if not check(material!=null and material.normal_enabled,"original native PBR material"):
		finish()
		return
	var orm: Texture2D
	var channels := {}
	if material is ORMMaterial3D:
		orm=material.orm_texture
	elif material is StandardMaterial3D:
		orm=material.ao_texture
		if not check(material.ao_enabled and orm!=null and material.roughness_texture==orm and material.metallic_texture==orm and material.ao_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_RED and material.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and material.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE,"actual source packed AO/roughness/metal channels"):
			finish()
			return
		channels={"ao":int(material.ao_texture_channel),"roughness":int(material.roughness_texture_channel),"metallic":int(material.metallic_texture_channel)}
	else:
		check(false,"unsupported native material class")
		finish()
		return
	if not check(texture_exact(material.albedo_texture,color_path,2048) and texture_exact(material.normal_texture,normal_path,cap) and texture_exact(orm,orm_path,cap),"exact original source map paths and expected native dimensions"):
		finish()
		return
	var bindings := {"material_class":material.get_class(),"albedo":texture_info(material.albedo_texture),"normal":texture_info(material.normal_texture),"orm":texture_info(orm),"channels":channels,"normal_enabled":material.normal_enabled,"normal_scale":material.normal_scale,"ao_enabled":material.ao_enabled,"metallic":material.metallic,"roughness":material.roughness,"uv1_scale":str(material.uv1_scale),"uv1_offset":str(material.uv1_offset),"cull_mode":int(material.cull_mode),"texture_filter":int(material.texture_filter),"texture_repeat":material.texture_repeat}
	var lights := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.12,.14,.15)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.78,.83,.91)
	env.ambient_light_energy=.7
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	lights.environment=env
	root.add_child(lights)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-43.,-30.,0.)
	sun.light_energy=1.4
	sun.light_color=Color(1.,.92,.8)
	sun.shadow_enabled=true
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-22.,135.,0.)
	fill.light_energy=.35
	fill.light_color=Color(.8,.89,1.)
	root.add_child(fill)
	var camera := Camera3D.new()
	root.add_child(camera)
	var mask := StandardMaterial3D.new()
	mask.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mask.albedo_color=Color.WHITE
	mask.cull_mode=material.cull_mode
	for shot in ASSETS[asset_id].shots:
		camera.global_position=shot[1]
		camera.look_at(shot[2])
		camera.fov=shot[3]
		camera.make_current()
		for version in ["first","repeat"]:
			if not check(await capture(camera,shot[0]+"_"+version),"actual original beauty "+shot[0]+" "+version):
				finish()
				return
		mesh_node.material_override=mask
		env.background_color=Color.BLACK
		if not check(await capture(camera,shot[0]+"_mask"),"actual original geometry silhouette "+shot[0]):
			finish()
			return
		mesh_node.material_override=null
		env.background_color=Color(.12,.14,.15)
	if not check(digest(mesh.surface_get_arrays(0))==geometry and mesh.get_aabb()==box and digest(mesh_node.global_transform)==transform_hash and mesh_node.material_override==null and mesh.surface_get_material(0)==material,"unchanged native geometry and original material restored"):
		finish()
		return
	var file := FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
	if not check(file!=null,"actual native receipt"):
		finish()
		return
	var receipt := {"asset":asset_id,"limit":cap,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"geometry_sha256":geometry,"transform_sha256":transform_hash,"aabb":[[box.position.x,box.position.y,box.position.z],[box.size.x,box.size.y,box.size.z]],"vertices":arrays[Mesh.ARRAY_VERTEX].size(),"triangles":int(arrays[Mesh.ARRAY_INDEX].size()/3.),"bindings":bindings,"frames":frames,"passed":success,"failed":failure}
	file.store_string(JSON.stringify(receipt))
	file.close()
	finish()

func finish() -> void:
	print("FREIGHT_PAIR_RESULT passed=",success," failed=",failure," frames=",frames.size())
	quit(1 if failure else 0)
