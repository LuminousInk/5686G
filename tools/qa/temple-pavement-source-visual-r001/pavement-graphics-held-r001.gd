extends SceneTree
# Real detached original TownStreets on original public Temple plan and Relief.
# Genuine graphical detached source study; no live game, private deck or S25 claim.
const Relief = preload("res://world/relief.gd")
const Content = preload("res://content_path.gd")
const Roads = preload("res://world/south/roads.gd")
const SOURCE := "res://gameplay/town_streets.gd"
const SHADER := "res://world/pavement.gdshader"
const ORIGINAL := "11737422526c7d1dce3055b46cc5d1c3d4cfe4cfa1d1684f2de9f6927a5fc099"
const CANDIDATE := "b35cf5c7273d7ca28b73285473e0baf5a680206f0521e1fca31e92a3e65819cf"
const MAPS := {"wear":"res://world/materials/wash.png","normal_tex":"res://rendering/materials/soil_normal.png","flint":"res://rendering/materials/concrete_color.png","chippings":"res://rendering/materials/concrete_normal.png","earth":"res://rendering/materials/soil_color.png"}
var failed := 0
var checks := 0
func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failed += 1
		push_error("TEMPLE_PAVEMENT_NATIVE_HOLD "+label)
	return ok
func digest(data: Variant) -> String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(var_to_bytes(data))
	return h.finish().hex_encode()
func data(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Content.file(path+".json")))
func mesh_row(node: MeshInstance3D) -> Array:
	var rows: Array=[]
	for i in node.mesh.get_surface_count():
		rows.append([node.mesh.surface_get_primitive_type(i),digest(node.mesh.surface_get_arrays(i))])
	return [str(node.transform),str(node.mesh.get_aabb()),node.layers,node.cast_shadow,node.mesh.get_faces().size(),rows]
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var mode := OS.get_environment("TEMPLE_PAVEMENT_EXPECT")
	var scratch := OS.get_environment("XDG_DATA_HOME").trim_suffix("/")
	if not check(mode in ["original","candidate"] and OS.get_environment("TEMPLE_PAVEMENT_GRAPHICS_GRANT")=="1" and OS.has_feature("editor") and DisplayServer.get_name()!="headless" and not scratch.is_empty() and ProjectSettings.globalize_path("user://").begins_with(scratch+"/") and not FileAccess.file_exists(ConvoyState.SLOT),"fresh explicitly selected graphical detached test"):
		quit(2);return
	if not check(FileAccess.get_sha256(SOURCE)==(ORIGINAL if mode=="original" else CANDIDATE) and FileAccess.get_sha256(SHADER)=="b6fc17e0b0809118cc8626b46f9b1a1e9db115c4b125b53ee4d96a9b9a0d33a0" and FileAccess.get_sha256("res://world/south/roads.gd")=="ae4c96c21256d523b64e8cedda5950e71d5552a304af53752154152f3a32075b","native exact source, shader and private-deck logic unchanged"):
		quit(2);return
	if not check(OS.get_environment("LONESTAR_ROADS").is_empty() and OS.get_environment("LONESTAR_MODELS").is_empty(),"no owner road source requested"):
		quit(2);return
	var town_plan := data("towns/temple")
	var corridor_plan := data("zones/i35_corridor")
	var relief := Relief.new(corridor_plan)
	var stops: Array=JSON.parse_string(FileAccess.get_file_as_string("res://world/waystops.json"))
	relief.prepare_pads(stops)
	var parent := Node3D.new()
	root.add_child(parent)
	var builder := TownStreets.new(relief,relief.depot,town_plan)
	builder.build(parent)
	var body := parent.get_node_or_null("Streets") as StaticBody3D
	if not check(body!=null and body.get_child_count()==3,"actual original two road/sidewalk meshes and collision"):
		parent.free();quit(2);return
	var road := body.get_child(0) as MeshInstance3D
	var sidewalk := body.get_child(1) as MeshInstance3D
	var hit := body.get_child(2) as CollisionShape3D
	if not check(road!=null and sidewalk!=null and hit!=null and hit.shape is ConcavePolygonShape3D and road.mesh!=null and sidewalk.mesh!=null,"actual authored native street structure"):
		parent.free();quit(2);return
	var tar := road.material_override as ShaderMaterial
	var slab := sidewalk.material_override as StandardMaterial3D
	if not check(tar!=null and slab!=null and tar.shader.resource_path==SHADER,"actual source pavement and sidewalk materials"):
		parent.free();quit(2);return
	# ShaderMaterial reports only the assigned value. An unset Variant is not
	# a zero and must not be converted. Read the exact shader declaration and
	# the backend's documented default API separately (Dummy may have no value).
	var raw_style: Variant=tar.get_shader_parameter("road_style")
	var native_default: Variant=RenderingServer.shader_get_parameter_default(tar.shader.get_rid(),&"road_style")
	var exact_declaration := "uniform int road_style = 0;"
	var shader_declared := FileAccess.get_file_as_string(SHADER).split("\n").count(exact_declaration)==1 and tar.shader.code.split("\n").count(exact_declaration)==1
	var default_evidence := {"raw":raw_style,"raw_type":type_string(typeof(raw_style)),"native_default":native_default,"native_default_type":type_string(typeof(native_default)),"source_declared_zero":shader_declared,"scope":"source declared default and actual native property; not framebuffer effective value"}
	print("TEMPLE_PAVEMENT_STYLE_DEFAULT ",JSON.stringify(default_evidence))
	check(Roads.maps.is_empty() and tar.get_shader_parameter("road_deck")==null and shader_declared and (raw_style==null or (typeof(raw_style)==TYPE_INT and raw_style==0)) and (native_default==null or (typeof(native_default)==TYPE_INT and native_default==0)),"actual no-private fallback branch, explicit source default evidence and unconverted backend value")
	var observed: Dictionary={}
	for key: String in MAPS:
		var t: Texture2D=tar.get_shader_parameter(key) as Texture2D
		var should_bind := key in ["wear","normal_tex"] or mode=="candidate"
		check((t!=null and t.resource_path==MAPS[key] and t.get_width()>0 and t.get_height()>0) if should_bind else t==null,"actual native map binding "+key)
		observed[key]=null if t==null else {"path":t.resource_path,"size":str(t.get_size()),"uid":ResourceUID.id_to_text(ResourceLoader.get_resource_uid(t.resource_path))}
	var solid := hit.shape as ConcavePolygonShape3D
	var rows: Array=[mesh_row(road),mesh_row(sidewalk),str(hit.transform),hit.disabled,solid.backface_collision,digest(solid.get_faces()),str(body.transform),body.collision_layer,body.collision_mask,str(slab.albedo_color),slab.albedo_texture.resource_path,slab.normal_enabled,slab.normal_texture.resource_path,slab.vertex_color_use_as_albedo,slab.uv1_triplanar,slab.uv1_world_triplanar,str(slab.uv1_scale),slab.roughness,slab.cull_mode,tar.get_shader_parameter("road_radius"),tar.get_shader_parameter("graded_verge"),tar.get_shader_parameter("road_style"),tar.get_shader_parameter("road_south_z"),tar.get_shader_parameter("road_access_x")]
	check(road.mesh.get_faces().size()>0 and sidewalk.mesh.get_faces().size()>0 and solid.get_faces().size()>0 and solid.backface_collision,"actual nonempty authored geometry and collider")
	print("TEMPLE_PAVEMENT_NATIVE_RESULT ",JSON.stringify({"mode":mode,"checks":checks,"failed":failed,"bound":observed,"road_style_default_evidence":default_evidence,"street_count":town_plan.streets.size(),"road_triangles":road.mesh.get_faces().size()/3,"walk_triangles":sidewalk.mesh.get_faces().size()/3,"collision_triangles":solid.get_faces().size()/3,"protected_geometry_paint_collision_sha256":digest(rows),"scope":"detached actual original Temple plan/Relief and class, public fallback property only"}))
	var tag:=OS.get_environment("TEMPLE_PAVEMENT_CAPTURE")
	var output:=OS.get_environment("TEMPLE_PAVEMENT_OUTPUT")
	if failed!=0 or not ((tag in ["A","R"] and mode=="original") or (tag=="B" and mode=="candidate")) or output.is_empty() or not DirAccess.dir_exists_absolute(output):
		parent.free();quit(2);return
	if town_plan.streets.size()!=5 or road.mesh.get_faces().size()/3!=414 or sidewalk.mesh.get_faces().size()/3!=1720 or solid.get_faces().size()/3!=2134:
		parent.free();quit(2);return
	root.size=Vector2i(960,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d=Viewport.MSAA_DISABLED
	var env:=WorldEnvironment.new()
	var settings:=Environment.new()
	settings.background_mode=Environment.BG_COLOR
	settings.background_color=Color(.16,.18,.19)
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color=Color(.86,.83,.78)
	settings.ambient_light_energy=.7
	settings.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	env.environment=settings
	root.add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-47,32,0)
	sun.light_energy=1.05
	sun.shadow_enabled=false
	root.add_child(sun)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.fov=68.
	for i in 3:
		await physics_frame
	var main:Dictionary=town_plan.streets[0]
	var avenue:Dictionary=town_plan.streets[1]
	if main.name!="Main Street" or avenue.name!="Avenue B" or main.from!=[150,40] or main.to!=[150,75.3] or avenue.from!=[100,80] or avenue.to!=[208,80]:
		parent.free();quit(2);return
	var main_a:=Vector2(main.from[0],main.from[1]);var main_b:=Vector2(main.to[0],main.to[1])
	var street_a:=Vector2(avenue.from[0],avenue.from[1]);var street_b:=Vector2(avenue.to[0],avenue.to[1])
	var near:=street_a.lerp(street_b,.23)+Vector2(0,avenue.half-.6)
	var views: Array[Dictionary]=[{"name":"road","from":main_a.lerp(main_b,.35),"toward":main_a.lerp(main_b,.69)},{"name":"kerb","from":near,"toward":near+Vector2(8,-5)}]
	var exact_sig:=digest(rows)
	for view in views:
		var anchor:Vector2=view.from
		var toward:Vector2=view.toward
		var floor_hit:=ground_at(body,anchor)
		var target_hit:=ground_at(body,toward)
		if floor_hit.is_empty() or target_hit.is_empty():
			parent.free();quit(2);return
		camera.position=floor_hit.position+Vector3.UP*1.65
		camera.look_at(target_hit.position+Vector3.UP*.12,Vector3.UP)
		var hashes:Dictionary={}
		var name:String=view.name
		hashes[tag]=await frame(output,name+"-"+tag)
		if tag=="A":hashes["AA"]=await frame(output,name+"-AA")
		if tag=="R":
			# Actual visible road-ID mask, same camera and native mesh/depth.
			# Temporary diagnostic materials only, never source/game modification.
			var white:=StandardMaterial3D.new()
			white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			white.albedo_color=Color.WHITE
			white.cull_mode=BaseMaterial3D.CULL_DISABLED
			var black:=white.duplicate() as StandardMaterial3D
			black.albedo_color=Color.BLACK
			var bg:=settings.background_color
			settings.background_color=Color.BLACK
			road.material_override=white
			sidewalk.material_override=black
			hashes["mask"]=await frame(output,name+"-mask")
			road.material_override=tar
			sidewalk.material_override=slab
			settings.background_color=bg
			hashes["R2"]=await frame(output,name+"-R2")
			if road.material_override!=tar or sidewalk.material_override!=slab or hashes["R"]!=hashes["R2"]:
				parent.free();quit(2);return
		for value in hashes.values():
			if value=="":parent.free();quit(2);return
		print("TEMPLE_PAVEMENT_RENDER_VIEW ",JSON.stringify({"view":name,"tag":tag,"hashes":hashes,"camera":str(camera.global_transform),"fov":camera.fov,"ground":str(floor_hit.position),"target":str(target_hit.position),"protected":exact_sig,"scope":"actual detached source streets, no player or live city"}))
	parent.free()
	quit(0)

func ground_at(body: StaticBody3D, at: Vector2) -> Dictionary:
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(at.x,100.,at.y),Vector3(at.x,-100.,at.y),1)
	var actual:=body.get_world_3d().direct_space_state.intersect_ray(ray)
	if actual.is_empty() or actual.collider!=body or actual.normal.y<.7:
		return {}
	return actual

func frame(output:String,name:String) -> String:
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:Image=root.get_texture().get_image()
	if image==null or image.get_size()!=Vector2i(960,720):return ""
	var path:=output.path_join(name+".png")
	if FileAccess.file_exists(path) or image.save_png(path)!=OK:return ""
	return FileAccess.get_sha256(path)
