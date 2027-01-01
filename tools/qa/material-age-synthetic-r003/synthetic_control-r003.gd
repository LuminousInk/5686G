extends SceneTree
# Detached PUBLIC-SAFE SYNTHETIC shader control only. No game/source mesh/art.
# No run until root approves exact staging and actual graphical renderer.
var out := ""
var candidate := false
var variant := ""
var expected_renderer := ""
var viewport: SubViewport
var model: MeshInstance3D
var shader: Shader
var uniforms: Dictionary = {}
var source_pins: Dictionary = {}
var flag_uniform_support: Dictionary = {}
var native_default_strength: Variant = null
var receipt: Dictionary = {}
var failed := false
var rows: Array = []
const SIZE := Vector2i(192,192)
const CONTROL_FLAGS := ["scanned","steel","masonry","label","stone","train","grille","dummy","weathered_paint","roof_weathered","apron","pit","ballast","sleeper","rail"]
const PUBLIC_COMMON_PINS := {
	"res://world/yard_ground.gdshaderinc":"4c1c9c229d9b2b4b8100d8f97a942952c64d3ca6842b675b75b44af265819162",
	"res://rendering/shaders/roundhouse_compat_atlas_plain.gdshader":"4e731f196df8a548093119ce163c8c83704622214e63981e1db14d44c2786b2a",
	"res://rendering/shaders/roundhouse_compat_atlas_plate.gdshader":"e869bdfc20e698e3ef93706d96abd2641dd0b17fbaacdba5fbd411dd1a8062f3",
	"res://rendering/shaders/roundhouse_compat_atlas_soil.gdshader":"116016332bc92947ea606672fff56f9380068f5e1fe2dd23d593457bd6ac9089",
	"res://rendering/shaders/roundhouse_compat_probe_plain.gdshader":"e979c732622a6d199ef86501c0ef3f4eddf18a68d5a42a11c67e7c6a6e3153e6",
	"res://rendering/shaders/roundhouse_compat_probe_plate.gdshader":"a7347416865bb165e31835ac48ddb5d6ebb29452caddc5324e7ad297d921078a",
	"res://rendering/shaders/roundhouse_compat_probe_soil.gdshader":"bf3a0f58837a8a080aba8f995f85f3bd207d94e6b32c6e8c3e51e8b526af0138",
}
const FORWARD_FILE := "res://rendering/shaders/roundhouse_hybrid_gi.gdshader"
const COMPAT_FILE := "res://rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc"
const AGE_HELPER := "res://rendering/shaders/material_age_detail.gdshaderinc"

func _initialize() -> void:
	run.call_deferred()

func hold(msg: String) -> void:
	printerr("SYNTHETIC_SHADER_HOLD "+msg)
	failed = true
	quit(3)

func rgba(c:Color) -> ImageTexture:
	var im := Image.create_empty(4,4,false,Image.FORMAT_RGBA8)
	im.fill(c)
	return ImageTexture.create_from_image(im)

func volume() -> ImageTexture3D:
	var layers: Array[Image] = []
	for i in 2:
		var im := Image.create_empty(2,2,false,Image.FORMAT_RGBA8)
		im.fill(Color(.16,.16,.16,1.0))
		layers.append(im)
	var result := ImageTexture3D.new()
	if result.create(Image.FORMAT_RGBA8,2,2,2,false,layers)!=OK:
		hold("synthetic 3D texture")
	return result

func pin_bytes(im: Image) -> String:
	var c := HashingContext.new()
	c.start(HashingContext.HASH_SHA256)
	c.update(im.get_data())
	return c.finish().hex_encode()

func construct_shader() -> Shader:
	if variant=="forward":
		return load("res://rendering/shaders/roundhouse_hybrid_gi.gdshader") as Shader
	if variant.begins_with("compat_"):
		return load("res://rendering/shaders/roundhouse_"+variant+".gdshader") as Shader
	if variant.begins_with("mobile_"):
		# Exact declaration sequence from current Hybrid.mobile_role; no translated equations.
		var role := variant.trim_prefix("mobile_")
		var code := "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley, specular_schlick_ggx;\n#define LS_DIRECT_MOBILE\n"
		if role.begins_with("probe_"):
			code += "#define LS_DYNAMIC_PROBE\n"
		if role.ends_with("soil"):
			code += "#define LS_SOIL_NORMAL\n"
		elif role.ends_with("plate"):
			code += "#define LS_PLATE\n"
		code += "#include \"res://rendering/shaders/roundhouse_hybrid_compat_object.gdshaderinc\"\n"
		var s := Shader.new()
		s.code = code
		return s
	return null

func apply_param(value: ShaderMaterial, key: String, data: Variant) -> void:
	if uniforms.has(key):
		value.set_shader_parameter(key,data)

func material(case: Dictionary) -> ShaderMaterial:
	var value := ShaderMaterial.new()
	value.shader = shader
	var pigment := rgba(Color(.55,.40,.27,1.0))
	var relief := rgba(Color(.5,.5,1.0,1.0))
	var orm := rgba(Color(.18,.56,.55,1.0))
	if case.get("open",false):
		relief = rgba(Color(.77,.27,.9,1.0))
		orm = rgba(Color(.97,.56,.55,1.0))
	var soil := rgba(Color(.50,.46,.35,1.0))
	var soil_orm := rgba(Color(.45,.54,.1,1.0))
	var baked_map := rgba(Color(.16,.16,.16,1.0))
	for k in ["pigment","dirt_color","sand_color","stone_color","plate"]:
		apply_param(value,k,pigment)
	for k in ["relief","soil_normal","dirt_normal","sand_normal","stone_normal"]:
		apply_param(value,k,relief)
	for k in ["orm","dirt_orm"]:
		apply_param(value,k,orm)
	apply_param(value,"soil",soil)
	apply_param(value,"soil_orm",soil_orm)
	apply_param(value,"irradiance",baked_map)
	apply_param(value,"marks",rgba(Color(0,0,0,1.0)))
	if uniforms.has("volume"):
		apply_param(value,"volume",volume())
	apply_param(value,"scanned",true)
	apply_param(value,"steel",true)
	apply_param(value,"scale_m",2.0)
	apply_param(value,"tint",Vector3.ONE)
	apply_param(value,"baked",true)
	for k in case.get("overrides",{}):
		apply_param(value,k,case["overrides"][k])
	return value

func wait_draws() -> void:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw

func capture(name: String) -> Dictionary:
	await wait_draws()
	var im := viewport.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=SIZE:
		hold("real graphical frame unavailable "+name)
		return {}
	im.convert(Image.FORMAT_RGBA8)
	var fn := name+".png"
	var err := im.save_png(out.path_join(fn))
	if err!=OK:
		hold("capture write "+name)
		return {}
	return {"file":fn,"rgba_sha256":pin_bytes(im),"png_sha256":FileAccess.get_sha256(out.path_join(fn)),"bytes":FileAccess.get_file_as_bytes(out.path_join(fn)).size()}

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			out=arg.trim_prefix("--output-dir=")
		elif arg.begins_with("--variant="):
			variant=arg.trim_prefix("--variant=")
		elif arg.begins_with("--expected-renderer="):
			expected_renderer=arg.trim_prefix("--expected-renderer=")
		elif arg=="--candidate":
			candidate=true
	# Explicit real graphical backend. Never silently substitute headless.
	if out.is_empty() or not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out) or DisplayServer.get_name()=="headless" or expected_renderer!=RenderingServer.get_current_rendering_method() or expected_renderer not in ["forward_plus","gl_compatibility"]:
		hold("explicit real graphics backend and fresh dedicated output required")
		return
	if (variant=="forward")!=(expected_renderer=="forward_plus") or (not variant in ["forward","compat_atlas_plain","compat_probe_plain","compat_atlas_plate","compat_probe_plate","compat_atlas_soil","compat_probe_soil","mobile_atlas_plain","mobile_probe_plain","mobile_atlas_plate","mobile_probe_plate","mobile_atlas_soil","mobile_probe_soil"]):
		hold("unsupported role/backend pair")
		return
	if DirAccess.get_files_at(out).size()!=0 or DirAccess.get_directories_at(out).size()!=0:
		hold("output not empty")
		return
	source_pins=PUBLIC_COMMON_PINS.duplicate()
	source_pins[FORWARD_FILE]="8f2b1a6c5412ec8d0be4baf1583bd314fe26b19f9f7518ff7b821207fe41abc3" if candidate else "d63c136a245a7c1d7fd97e7639ec48096a6780ec99bcb23fd90b690fc6b131c1"
	source_pins[COMPAT_FILE]="4590cc8923120e72a38fb30e6ef31adbd53d9ac7c22d24b9f28584f8c9b963d3" if candidate else "2b936875366b6b9a81629c1efeb98d6bb855c08c041989cab653b367a0764f78"
	if candidate:
		source_pins[AGE_HELPER]="1fe01a5cd5f642cdb37d120aa0c7f60376c335d473d5bf0072c098f7b5020817"
	elif FileAccess.file_exists(AGE_HELPER):
		hold("baseline age helper must be absent")
		return
	for path in source_pins:
		if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=source_pins[path]:
			hold("exact shader pin "+path)
			return
	shader=construct_shader()
	if shader==null:
		hold("exact shader path missing")
		return
	for row in shader.get_shader_uniform_list():
		uniforms[String(row["name"])]=true
	if uniforms.has("material_age_strength")!=candidate or not uniforms.has("pigment") or not uniforms.has("orm") or not uniforms.has("scanned") or not uniforms.has("steel"):
		hold("actual shader uniform interface")
		return
	for key in CONTROL_FLAGS:
		flag_uniform_support[key]=uniforms.has(key)
	print("R003_SYNTHETIC_ACTUAL_FLAG_SUPPORT ",JSON.stringify(flag_uniform_support))
	if candidate:
		native_default_strength=RenderingServer.shader_get_parameter_default(shader.get_rid(),&"material_age_strength")
		if typeof(native_default_strength)!=TYPE_FLOAT or float(native_default_strength)!=0.0:
			hold("candidate actual native default strength must be zero")
			return
		print("R003_SYNTHETIC_NATIVE_DEFAULT_STRENGTH ",native_default_strength)

	viewport=SubViewport.new()
	viewport.size=SIZE
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d=Viewport.MSAA_DISABLED
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.transparent_bg=false
	root.add_child(viewport)
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(.07,.075,.08)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(.8,.8,.8)
	env.environment.ambient_light_energy=.8
	env.environment.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	viewport.add_child(env)
	var cam := Camera3D.new()
	cam.position=Vector3(0,0,3)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=2.5
	cam.current=true
	viewport.add_child(cam)
	cam.look_at(Vector3.ZERO,Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-22,-15,0)
	sun.light_energy=1.0
	sun.shadow_enabled=false
	viewport.add_child(sun)
	model=MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size=Vector2(1.4,1.4)
	model.mesh=quad
	viewport.add_child(model)
	var cases: Array[Dictionary]=[
		{"id":"steel_cavity","kind":"positive","overrides":{}},
		{"id":"steel_open","kind":"diagnostic_open","open":true,"overrides":{}},
		{"id":"masonry_cavity","kind":"positive","overrides":{"steel":false,"masonry":true}},
		{"id":"legacy_unscanned","kind":"negative","overrides":{"scanned":false}},
		{"id":"ineligible_role","kind":"negative","overrides":{"steel":false,"masonry":false}},
		{"id":"label","kind":"negative","overrides":{"label":1}},
	]
	for flag in ["stone","train","grille","dummy","weathered_paint","roof_weathered","apron","pit","ballast","sleeper","rail"]:
		cases.append({"id":flag,"kind":"negative","overrides":{flag:true}})
	# Core roles run all controls; other exact variants compile and run steel cavity plus a negative.
	if not variant in ["forward","compat_atlas_plain","compat_probe_plain","mobile_atlas_plain","mobile_probe_plain"]:
		cases=[cases[0],cases[3]]
	for case in cases:
		# A missing flag is N/A, never silently count an ignored override as a PASS.
		var missing: Array = []
		var requested: Dictionary = case.get("overrides",{})
		for key in requested:
			if not uniforms.has(key):
				missing.append(key)
		if not missing.is_empty():
			print("R003_SYNTHETIC_CONTROL_NA ",case.id," missing_uniforms=",missing)
			rows.append({"id":case.id,"kind":case.kind,"overrides":requested,"status":"N/A_UNSUPPORTED_UNIFORM","missing_uniforms":missing})
			continue
		var mat := material(case)
		if failed:
			return
		var expected_binding := {"scanned":true,"steel":true}
		for key in requested:
			expected_binding[key]=requested[key]
		var bindings: Dictionary = {}
		for key in expected_binding:
			var actual: Variant = mat.get_shader_parameter(key)
			if typeof(actual)!=typeof(expected_binding[key]) or actual!=expected_binding[key]:
				hold("actual shader uniform binding mismatch "+String(case.id)+":"+String(key))
				return
			bindings[key]=actual
		model.material_override=mat
		# New material has never set material_age_strength: capture its real default first.
		var native_default_capture: Dictionary = {}
		if candidate:
			native_default_capture=await capture(case.id+"_native_default")
			if failed:
				return
			apply_param(mat,"material_age_strength",0.0)
		var a0 := await capture(case.id+"_a0")
		var a1 := await capture(case.id+"_a1")
		if failed:
			return
		var record := {"id":case.id,"kind":case.kind,"overrides":requested,"status":"CAPTURED","missing_uniforms":[],"actual_bindings":bindings,"a0":a0,"a1":a1}
		if candidate:
			record["native_default"]=native_default_capture
			apply_param(mat,"material_age_strength",.55)
			record["b"]=await capture(case.id+"_b")
			apply_param(mat,"material_age_strength",0.0)
			record["restore"]=await capture(case.id+"_restore")
		if failed:
			return
		rows.append(record)
	receipt={"scope":"PUBLIC SYNTHETIC CONTROL ONLY, not current game or artwork","candidate":candidate,"variant":variant,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"engine":Engine.get_version_info(),"adapter":RenderingServer.get_video_adapter_name(),"adapter_vendor":RenderingServer.get_video_adapter_vendor(),"adapter_api":RenderingServer.get_video_adapter_api_version(),"source_pins":source_pins,"flag_uniform_support":flag_uniform_support,"native_default_strength":native_default_strength,"size":[SIZE.x,SIZE.y],"rows":rows}
	var f := FileAccess.open(out.path_join("receipt.json"),FileAccess.WRITE)
	if f==null:
		hold("receipt write")
		return
	f.store_string(JSON.stringify(receipt,"  "))
	f.close()
	print("R003_SYNTHETIC_SHADER_CAPTURE_ONLY_READY ",variant," candidate=",candidate," cases=",rows.size())
	quit(0)
