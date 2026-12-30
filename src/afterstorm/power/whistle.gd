extends Node3D

# No. 6 is a stationary boiler. The pressure and light circuits can be restored
# across a save without replaying either the release or its sound.
const Roof := preload("res://afterstorm/workshop/arrester.gltf")
const Lamp := preload("res://afterstorm/workshop/whistle.gltf")
const Steam := preload("expansion.gdshader")
const Lens := preload("fresnel.gdshader")
const SOCKET := Vector3(-3.,5.86,-17.23)
const TERMINAL := Vector3(-2.918,9.042,-17.233)
const CENTRE := Vector3(1.416281,0,-16.188164)
const PORT := Vector3(0,4.995,3.63)
const NOZZLE := Vector3(1.291,.89,5.325)
var station
var train: Node3D
var stop: Node3D
var projector := SpotLight3D.new()
var headlight: Array[ShaderMaterial] = []
var releases: Array[MeshInstance3D] = []
var pressure := 0.
var age := 10.
var heat := -1.


func setup(host) -> void:
	name = "NumberSix"
	station = host
	train = Lamp.instantiate()
	train.position = CENTRE
	train.rotation_degrees.y = -5.
	add_child(train)
	var rod: Node3D = Roof.instantiate()
	rod.position = SOCKET
	add_child(rod)
	for part in find_children("*","MeshInstance3D",true,false):
		part.layers |= Visuals.BOUNCED
		part.visibility_range_end = 91.
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	stop = train.find_child("Tap",true,false)
	for i in 2:
		var mat := ShaderMaterial.new()
		mat.shader = Lens
		headlight.append(mat)
		train.find_child("Globe%d" % i,true,false).material_override = mat
	projector.position = Vector3(0.,4.056,4.514)
	projector.rotation_degrees = Vector3(-11.2,180.,0.)
	projector.spot_range = 31.
	projector.spot_angle = 15.
	projector.spot_angle_attenuation = 1.66
	projector.spot_attenuation = .54
	projector.light_color = Color("ffcb84")
	projector.light_indirect_energy = 0.
	projector.light_volumetric_fog_energy = .64
	projector.light_bake_mode = Light3D.BAKE_DISABLED
	projector.light_cull_mask = 1 | Visuals.BOUNCED
	projector.shadow_enabled = true
	projector.distance_fade_enabled = true
	projector.distance_fade_begin = 37.
	projector.distance_fade_length = 12.
	train.add_child(projector)
	make_jet(PORT,Vector3.UP,3.57,.98,2.65)
	for side in [-1.,1.]:
		make_jet(NOZZLE*Vector3(side,1,1),Vector3(.976*side,-.275,.385),3.44+side*.23,.804+side*.045,1.53-side*.14)
	level(0.)
	close()


func make_jet(at: Vector3, axis: Vector3, high: float, spread: float, duration: float) -> void:
	var jet := MeshInstance3D.new()
	var proxy := BoxMesh.new()
	proxy.size = Vector3(3.82,high,3.82)
	# Offset the vertices, so the rotation pivots at the nozzle, not the centre.
	var build := SurfaceTool.new()
	build.append_from(proxy,0,Transform3D(Basis.IDENTITY,Vector3.UP*high*.5))
	jet.mesh = build.commit()
	var mat := ShaderMaterial.new()
	mat.shader = Steam
	mat.render_priority = -1
	mat.set_shader_parameter("eddies",preload("../weather/outflow.png"))
	mat.set_shader_parameter("seed",.14+.237*releases.size())
	jet.set_meta("model",Vector4(0.,duration,high,spread))
	jet.material_override = mat
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	jet.visibility_range_end = 62.
	jet.position = at
	jet.basis = Basis(Quaternion(Vector3.UP,axis.normalized()))
	jet.hide()
	releases.append(jet)
	train.add_child(jet)


func level(value: float) -> void:
	if is_equal_approx(value,heat):
		return
	heat = value
	var high := smoothstep(.23,.76,value)
	var low := smoothstep(.41,1.,value)
	headlight[0].set_shader_parameter("power",high)
	headlight[1].set_shader_parameter("power",low)
	projector.light_energy = 34.*high+22.*low
	projector.visible = high>.003


func open() -> void:
	age = 0.
	pressure = 0.
	for release in releases:
		release.material_override.set_shader_parameter("budget",[9,14,21][int(GameSettings.value("quality"))])


func close() -> void:
	age = 10.
	pressure = 0.
	stop.rotation.z = 0.
	for jet in releases:
		jet.hide()


func tick(delta: float) -> void:
	if age>5.:
		return
	age += delta
	pressure = smoothstep(0.,.34,age)*(1.-smoothstep(2.7,3.61,age))
	stop.rotation.z = pressure*2.91
	var sun: DirectionalLight3D = station.skyline.rig.sun
	var day: float = station.daylight*(1.-station.cloud*.38)
	for i in releases.size():
		var nozzle := releases[i]
		var spec: Vector4 = nozzle.get_meta("model")
		spec.x = age-[.31,.0,.17][i]
		nozzle.visible = spec.x>.0 and spec.x<spec.y+1.22
		if not nozzle.visible:
			continue
		var light := nozzle.global_basis.transposed()*sun.global_basis.z
		var lift: Vector3 = station.wind*(.100 if i==0 else .044)
		if i!=0:
			lift.y += 1.17
		var mat: ShaderMaterial = nozzle.material_override
		mat.set_shader_parameter("vent",spec)
		mat.set_shader_parameter("lift",nozzle.global_basis.transposed()*lift.limit_length(1.31))
		mat.set_shader_parameter("illumination",Vector4(light.x,light.y,light.z,day))
