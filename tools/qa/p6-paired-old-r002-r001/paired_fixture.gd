extends SceneTree
# Detached P6 synthetic graphical QA. Exact old R002 atlas/scene basis; not R021.
# No actual vegetation, geometry enhancement, game/device or visual-quality claim.
const OLD := preload("res://qa/yard_scrub_original.gdshader")
const CANDIDATE := preload("res://qa/yard_scrub_candidate.gdshader")
const SIZE := Vector2i(640,360)
const ORIGINAL_SHA := "a32bff9d6016e009a8574d3cfe150c106025f26bd18b402f1bfc8b1a5a779e19"
const CANDIDATE_SHA := "fe1f4feebef6bd4a7a885be460779d3cfcc7624df6e6b8a5a9248e4812a5c350"
var output:String
var token:=0
func _initialize()->void:
	run.call_deferred()
func hold(reason:String)->void:
	printerr("P6_PAIRED_HOLD ",reason)
	quit(2)
func on_post_draw()->void:
	token+=1
func hash_image(im:Image)->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(im.get_data())
	return h.finish().hex_encode()
func make_test_atlas()->ImageTexture:
	# Deliberately synthetic eight-cell colored alpha pattern for shader branch
	# observability. Not a vegetation asset and not used by gameplay.
	var im:=Image.create(2048,1024,false,Image.FORMAT_RGBA8)
	var colors:=[Color(.2,.6,.18),Color(.78,.3,.12),Color(.08,.45,.78),Color(.72,.67,.1),Color(.32,.15,.62),Color(.45,.75,.25),Color(.8,.28,.45),Color(.13,.65,.63)]
	for i in 8:
		var base:=Vector2i((i%4)*512,floori(float(i)/4.0)*512)
		im.fill_rect(Rect2i(base,Vector2i(512,512)),Color(colors[i],0.))
		im.fill_rect(Rect2i(base+Vector2i(37,54),Vector2i(438,458)),Color(colors[i],.8))
		im.fill_rect(Rect2i(base+Vector2i(180,0),Vector2i(160,512)),Color(colors[i],.92))
		im.fill_rect(Rect2i(base+Vector2i(0,270),Vector2i(512,60)),Color(colors[i],.25))
	if im.generate_mipmaps()!=OK:return null
	return ImageTexture.create_from_image(im)

func make_view(material:ShaderMaterial)->Dictionary:
	var view:=SubViewport.new()
	view.size=SIZE
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var stage:=Node3D.new()
	view.add_child(stage)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.06,.08,.12)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(.6,.6,.6)
	env.environment.ambient_light_energy=.45
	stage.add_child(env)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-42,35,0)
	light.light_energy=1.2
	stage.add_child(light)
	var cam:=Camera3D.new()
	cam.position=Vector3(0,2.3,8)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=5.0
	stage.add_child(cam)
	cam.look_at(Vector3(0,0,0),Vector3.UP)
	cam.current=true
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(.9,1.6)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=mesh
	batch.instance_count=8
	for i in 8:
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(float(i%4)*1.1-1.65,float(floori(float(i)/4.0))*1.7-.85,0)))
		batch.set_instance_custom_data(i,Color(i,.5,0,0))
	var display:=MultiMeshInstance3D.new()
	display.multimesh=batch
	display.material_override=material
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(display)

	return {"view":view,"stage":stage,"cam":cam,"batch":batch,"display":display,"env":env.environment,"light":light}
func material_for(shader:Shader,texture:ImageTexture)->ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.shader=shader
	material.set_shader_parameter("cards",texture)
	return material
func uniforms_of(shader:Shader)->Dictionary:
	var result:Dictionary={}
	for row in shader.get_shader_uniform_list():
		result[String(row.name)]=true
	return result
func seal(v:Dictionary)->Array:
	var cam:Camera3D=v.cam
	var batch:MultiMesh=v.batch
	var env:Environment=v.env
	var light:DirectionalLight3D=v.light
	var display:MultiMeshInstance3D=v.display
	var data:Array=[cam.global_transform,cam.projection,cam.size,cam.near,cam.far,batch.instance_count,batch.mesh.get_aabb(),display.global_transform,display.cast_shadow,env.background_mode,env.background_color,env.ambient_light_source,env.ambient_light_color,env.ambient_light_energy,light.global_transform,light.light_energy]
	for i in batch.instance_count:
		data.append(batch.get_instance_transform(i))
		data.append(batch.get_instance_custom_data(i))
	return data
func rects(v:Dictionary)->Array:
	var cam:Camera3D=v.cam
	var batch:MultiMesh=v.batch
	var display:MultiMeshInstance3D=v.display
	var result:Array=[]
	for i in batch.instance_count:
		var lo:=Vector2(INF,INF)
		var hi:=Vector2(-INF,-INF)
		for x in [-.462,.462]:
			for y in [-.8,.8]:
				for z in [-.006,.006]:
					var world:Vector3=display.global_transform*batch.get_instance_transform(i)*Vector3(x,y,z)
					if cam.is_position_behind(world):return []
					var p:=cam.unproject_position(world)
					lo=lo.min(p)
					hi=hi.max(p)
		# Conservative original wind and 2px raster coverage; frozen before branches.
		var lx:=floori(lo.x)-2
		var ly:=floori(lo.y)-2
		var hx:=ceili(hi.x)+2
		var hy:=ceili(hi.y)+2
		if lx<0 or ly<0 or hx>SIZE.x or hy>SIZE.y or hx<=lx or hy<=ly:return []
		result.append([lx,ly,hx,hy])
	return result
func pixels(im:Image)->bool:
	if im==null or im.is_empty() or im.get_size()!=SIZE or im.has_mipmaps():return false
	if im.get_format() not in [Image.FORMAT_RGB8,Image.FORMAT_RGBA8]:return false
	im.convert(Image.FORMAT_RGBA8)
	return im.get_data().size()==SIZE.x*SIZE.y*4
func save_row(im:Image, label:String)->Dictionary:
	var path:=output.path_join(label+".png")
	if FileAccess.file_exists(path) or im.save_png(path)!=OK:return {}
	var colors:Dictionary={}
	for y in range(0,SIZE.y,8):
		for x in range(0,SIZE.x,8):colors[im.get_pixel(x,y)]=true
	if colors.size()<4:return {}
	return {"file":label+".png","pixel_sha256":hash_image(im),"file_sha256":FileAccess.get_sha256(path),"coarse_color_count":colors.size()}
func pair(label:String,a:Dictionary,b:Dictionary,expected_seal:Array,texture:ImageTexture,atlas_sha:String,old_order:bool)->Dictionary:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var before:=token
	var process_before:=Engine.get_process_frames()
	var av:SubViewport=a.view
	var bv:SubViewport=b.view
	var ai:Image
	var bi:Image
	if old_order:
		ai=av.get_texture().get_image()
		bi=bv.get_texture().get_image()
	else:
		bi=bv.get_texture().get_image()
		ai=av.get_texture().get_image()
	if before<=0 or before!=token or process_before!=Engine.get_process_frames():return {}
	if not pixels(ai) or not pixels(bi):return {}
	if seal(a)!=expected_seal or seal(b)!=expected_seal:return {}
	var ad:MultiMeshInstance3D=a.display
	var bd:MultiMeshInstance3D=b.display
	var am:=ad.material_override as ShaderMaterial
	var bm:=bd.material_override as ShaderMaterial
	if am==null or bm==null or am.get_shader_parameter("cards")!=texture or bm.get_shader_parameter("cards")!=texture:return {}
	if hash_image(texture.get_image())!=atlas_sha:return {}
	var ar:=save_row(ai,label+"_reference")
	var br:=save_row(bi,label+"_test")
	if ar.is_empty() or br.is_empty():return {}
	return {"label":label,"post_draw_token":before,"process_frame":process_before,"read_reference_first":old_order,"reference":ar,"test":br,
		"reference_visible_draws":av.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"test_visible_draws":bv.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"reference_visible_primitives":av.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		"test_visible_primitives":bv.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)}
func flags(mat:ShaderMaterial,edge:bool,light:bool)->void:
	mat.set_shader_parameter("leaf_edge_detail",edge)
	mat.set_shader_parameter("leaf_light_detail",light)
func run()->void:
	output=OS.get_environment("YARD_SCRUB_SYNTHETIC_OUT")
	if DisplayServer.get_name().to_lower()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):
		hold("actual Forward+ graphical and fresh output");return
	if FileAccess.get_sha256(CANDIDATE.resource_path)!=CANDIDATE_SHA or FileAccess.get_sha256(OLD.resource_path)!=ORIGINAL_SHA:
		hold("exact source shader bytes");return
	var old_uniforms:=uniforms_of(OLD)
	var candidate_uniforms:=uniforms_of(CANDIDATE)
	if old_uniforms.has("leaf_edge_detail") or old_uniforms.has("leaf_light_detail") or not candidate_uniforms.has("leaf_edge_detail") or not candidate_uniforms.has("leaf_light_detail"):
		hold("actual renderer-specific uniform gate");return
	if RenderingServer.shader_get_parameter_default(CANDIDATE.get_rid(),"leaf_edge_detail")!=false or RenderingServer.shader_get_parameter_default(CANDIDATE.get_rid(),"leaf_light_detail")!=false:
		hold("default switches false");return
	var texture:=make_test_atlas()
	if texture==null or texture.get_width()!=2048 or texture.get_height()!=1024 or not texture.get_image().has_mipmaps():
		hold("original synthetic atlas");return
	var atlas_sha:=hash_image(texture.get_image())
	var old_a:=material_for(OLD,texture)
	var old_b:=material_for(OLD,texture)
	var ca:=material_for(CANDIDATE,texture)
	var cb:=material_for(CANDIDATE,texture)
	var a:=make_view(old_a)
	var b:=make_view(old_b)
	RenderingServer.frame_post_draw.connect(on_post_draw)
	await process_frame
	var source_seal:=seal(a)
	if seal(b)!=source_seal:
		hold("equal source synthetic worlds");return
	var roi:=rects(a)
	if roi.size()!=8 or rects(b)!=roi:
		hold("fixed original geometry ROI");return
	var ad:MultiMeshInstance3D=a.display
	var bd:MultiMeshInstance3D=b.display
	var rows:Array=[]
	# A/A exact and swapped material assignment plus opposite read order.
	var row:=await pair("aa",a,b,source_seal,texture,atlas_sha,true)
	if row.is_empty() or row.reference.pixel_sha256!=row.test.pixel_sha256:hold("same-frame full-buffer A/A");return
	rows.append(row)
	ad.material_override=old_b
	bd.material_override=old_a
	row=await pair("aa_swapped",a,b,source_seal,texture,atlas_sha,false)
	if row.is_empty() or row.reference.pixel_sha256!=row.test.pixel_sha256:hold("same-frame swapped A/A");return
	rows.append(row)
	# Original/Candidate defaults: do not write candidate flags first.
	bd.material_override=cb
	row=await pair("default_off",a,b,source_seal,texture,atlas_sha,true)
	if row.is_empty() or row.reference.pixel_sha256!=row.test.pixel_sha256:hold("old/default-off full-buffer");return
	rows.append(row)
	ad.material_override=ca
	flags(ca,false,false)
	for test in [[true,false,"edge_only"],[false,true,"light_only"],[true,true,"both"]]:
		flags(cb,test[0],test[1])
		if cb.get_shader_parameter("leaf_edge_detail")!=test[0] or cb.get_shader_parameter("leaf_light_detail")!=test[1]:hold("branch readback");return
		row=await pair(test[2],a,b,source_seal,texture,atlas_sha,true)
		if row.is_empty():hold("actual branch pair "+test[2]);return
		rows.append(row)
		flags(cb,false,false)
		row=await pair(test[2]+"_restore",a,b,source_seal,texture,atlas_sha,false)
		if row.is_empty() or row.reference.pixel_sha256!=row.test.pixel_sha256:hold("same-frame full-buffer restore "+test[2]);return
		rows.append(row)
	if FileAccess.get_sha256(CANDIDATE.resource_path)!=CANDIDATE_SHA or FileAccess.get_sha256(OLD.resource_path)!=ORIGINAL_SHA:
		hold("source shader unchanged");return
	var path:=output.path_join("paired-native-receipt.json")
	if FileAccess.file_exists(path):hold("fresh receipt required");return
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:hold("receipt");return
	f.store_string(JSON.stringify({"scope":"P6_PAIRED_SYNTHETIC_OLD_R002_BASIS","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"size":[SIZE.x,SIZE.y],"original_sha":FileAccess.get_sha256(OLD.resource_path),"candidate_sha":CANDIDATE_SHA,"atlas_with_mips_sha":atlas_sha,"card_rects":roi,"rows":rows}))
	f.close()
	print("P6_PAIRED_NATIVE_DRAWS_ONLY pairs=",rows.size())
	quit(0)
