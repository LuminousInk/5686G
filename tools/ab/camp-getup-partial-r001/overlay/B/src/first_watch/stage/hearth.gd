extends Node3D

const Kit = preload("res://first_watch/stage/hardware.gd")
const Prefs = preload("res://first_watch/ui/preferences.gd")
const Ember = preload("res://first_watch/stage/ember.gdshader")
var k: Kit
var key: OmniLight3D
var fill: OmniLight3D
var flames: ShaderMaterial
var sparks: ShaderMaterial
var coals: StandardMaterial3D
var clock := .0
var brightness := 1.0
var heat := 1.0


func build(kit: Kit) -> void:
	k = kit
	k.shadow(self,Vector3.ZERO,2.47,2.37,.7)
	k.tube(self,Vector3.UP*.021,Vector3.UP*.069,.543,"322b27",0,.93)
	for i in 11:
		var at := Vector3(.54,.085,0).rotated(Vector3.UP,TAU*i/11.)
		var stone := k.block(self,at,Vector3(.156,.16+sin(i)*.031,.26),["635b50","604d3d","797164","655443"][i%4],0,.051)
		stone.rotation = Vector3(sin(i*3.3)*.176,TAU*i/11.,cos(i*4.9)*.126)
	for i in 6:
		var a := TAU*i/6.
		var base := Vector3(.431,.117,0).rotated(Vector3.UP,a)
		var tip := Vector3(-.18,.209+i*.014,0).rotated(Vector3.UP,a+.49)
		k.tube(self,base,tip,.077,"483526",.03,.8)
		k.tube(self,base.lerp(tip,.36),tip,.079,"231f1c",0,.92)
		k.tube(self,base.lerp(tip,.77),tip,.073,"ed4a14",0,1.,1.35)
	for i in 24:
		var end := Vector3(.196+.14*sin(i*7.3),.092+.024*cos(i*.73),0).rotated(Vector3.UP,i*2.39997)
		var coal := k.ball(self,end,Vector3(.113,.056,.089),"e44c0d",0,1.42)
		coals = coal.material_override
	var mesh := SphereMesh.new()
	mesh.radial_segments = 15
	mesh.rings = 12
	flames = _air(mesh,Ember,9)
	sparks = _air(mesh,Ember,37)
	sparks.set_shader_parameter("spark",true)
	_air(QuadMesh.new(),preload("res://first_watch/stage/smoke.gdshader"),13)
	key = k.lamp(self,Vector3(0,.745,.005),"ff9a46",6.83,7.2,true)
	key.shadow_bias = .061
	key.shadow_normal_bias = .67
	key.shadow_opacity = .71
	fill = k.lamp(self,Vector3(0,1.031,-.224),"ffb568",2.5,5.6)
	k.solid(self,Vector3(0,.308,0),Vector3(.804,.616,.804),"fire")
	kettle()
	k.weld(self)
	set_process(true)


func _air(mesh: Mesh, shader: Shader, count: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var mm := MultiMesh.new()
	mm.mesh = mesh
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
	var part := MultiMeshInstance3D.new()
	part.multimesh = mm
	part.material_override = mat
	part.custom_aabb = AABB(Vector3(-1.91,-.08,-1),Vector3(3.3,4,2))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 51
	add_child(part)
	return mat


func stoke() -> void:
	heat = 1.33


func _process(delta: float) -> void:
	clock += delta
	var slow := bool(Prefs.options.motion)
	var pulse := .059*sin(6.23*clock)+.036*sin(10.917*clock)+.024*sin(14.17*clock)
	var fire := (1.0 if slow else 1.0+pulse)*heat*brightness
	heat = move_toward(heat,1.,delta*.145)
	key.light_energy = fire*6.19
	fill.light_energy = fire*2.5
	coals.emission_energy_multiplier = 1.42*fire
	var speed := .39 if slow else 1.
	if flames.get_shader_parameter("rate")!=speed:
		flames.set_shader_parameter("rate",speed)
		sparks.set_shader_parameter("rate",speed)


func kettle() -> void:
	var rig := k.pivot(self,"Supper",Vector3(.44,.034,.072))
	var pot := k.pivot(rig,"TinPot",Vector3(.177,.132,0))
	k.tube(pot,Vector3.ZERO,Vector3.UP*.239,.141,k.IRON,.65,1.21)
	k.tube(pot,Vector3.UP*.229,Vector3.UP*.253,.179,k.STEEL,.68)
	k.tube(pot,Vector3.UP*.251,Vector3.UP*.268,.181,k.IRON,.58,.36)
	k.tube(pot,Vector3.UP*.265,Vector3.UP*.304,.039,k.LEATHER)
	for sign_z in [-1.,1.]:
		k.tube(rig,Vector3(.42,.014,.25*sign_z),Vector3(.192,.146,.165*sign_z),.016,k.IRON,.6)
		k.tube(rig,Vector3(-.1,.014,.248*sign_z),Vector3(.192,.146,.165*sign_z),.016,k.IRON,.6)
		k.tube(pot,Vector3(.01,.21,.169*sign_z),Vector3(.036,.369,.083*sign_z),.009,k.IRON,.81)
	k.tube(pot,Vector3(.036,.369,.083),Vector3(.036,.369,-.083),.011,k.OAK)
	k.shadow(rig,Vector3(.217,0,0),.84,.82)
