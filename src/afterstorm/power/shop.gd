extends RefCounted

# Keep streamed identity, optional replacements, hit bodies, sector saves and
# interactions on the original props. Decorate only the unfilled silhouettes.
const Tags := preload("plaques.gd")
const Generator := preload("res://afterstorm/workshop/reactor.gltf")
const Inspector := preload("res://afterstorm/workshop/randy.gltf")
const VAPOUR := preload("vacuum.gdshader")
var game
var machine: Node3D
var needle: Node3D
var lamps: Array[StandardMaterial3D] = []
var spill: OmniLight3D
var detector: Node3D
var eye: StandardMaterial3D
var optics: StandardMaterial3D
var glass := ShaderMaterial.new()
var motion := Vector2.ZERO
var attention := 0.
var angle := 0.
var pressure := .07
var hum := 0.


func setup(session) -> void:
	game = session
	var sectors = game.corridor.sectors
	sectors.instantiated.connect(receive)
	if sectors.loaded.has("boneyard"):
		for part in sectors.loaded.boneyard.get_children():
			receive("boneyard",part)
	var zone: Node3D = game.get_parent()
	Tags.plate(game.armory.bench,5,Vector3(0,.155,.433),.61,.25)
	Tags.plate(game.car.bay.terminal,7,Vector3(0,.12,.274),.58,.22)
	var cot := zone.get_node("SaveCot")
	Tags.plate(cot,11,Vector3(-.53,.01,.507),.55,.215)


func receive(id: String, part: Node3D) -> void:
	if id!="boneyard" or not part.get_meta("placeholder_pending",false):
		return
	var kind: String = part.get_meta("asset_tag","")
	var stub := part.get_node_or_null("VisualRoot")
	if not stub:
		return
	match kind:
		"prop.reactor_core":
			stub.hide()
			generator(part)
		"npc.mr_handy_randy":
			stub.hide()
			randy(part)
		"landmark.engine_bay_3","prop.workshop","prop.bay_marker":
			# Their instructions live on the equipment that actually responds to E.
			stub.hide()
		"prop.generator":
			if part.name!=&"generator_06":
				return
			stub.hide()
			var spare: Node3D = Generator.instantiate()
			spare.scale = Vector3(.6,.77,.58)
			part.add_child(spare)
			Tags.plate(spare,9,Vector3(.245,.984,.443),.345,.113)
		"prop.freight_crate":
			var replacement := Visuals.mount(part,{"mesh_path":"res://archive/prop/salvage_crate.gltf"})
			if replacement:
				stub.hide()
			Tags.plate(part,10,Vector3(0,.33,.33),.44,.185)
		_:
			return
	for child in part.get_children():
		if child is Label3D:
			child.hide()


func generator(part: Node3D) -> void:
	machine = Generator.instantiate()
	part.add_child(machine)
	Tags.plate(machine,3,Vector3(.245,.984,.442),.351,.112)
	needle = machine.find_child("Needle",true,false)
	lamps.clear()
	for i in 3:
		lamps.append(Tags.lens(machine,"Pin%d" % i,Color("ff8131") if i<2 else Color("4be6bc")))
	glass.shader = VAPOUR
	machine.find_child("Plasma",true,false).material_override = glass
	spill = part.get_children().filter(func(n): return n is OmniLight3D).front()
	spill.position = Vector3(-.22,.87,.535)
	spill.omni_range = 5.
	spill.light_energy = .13
	spill.light_specular = .7
	spill.light_color = Color("82edcd")
	spill.light_bake_mode = Light3D.BAKE_DISABLED


func randy(part: Node3D) -> void:
	var cart: Node3D = Inspector.instantiate()
	part.add_child(cart)
	detector = cart.find_child("CameraHead",true,false)
	Tags.plate(cart,4,Vector3(0,.409,.288),.274,.129)
	eye = Tags.lens(cart,"Lens",Color("2c7c81"))
	optics = Tags.lens(cart,"Optics",Color("ffbd5e"))


func tick(delta: float, t: float, charge: float, phase: float) -> void:
	if is_instance_valid(machine):
		motion = Feel.spring(Vector2(pressure-charge,motion.y),155.,17.,delta)
		pressure = charge+motion.x
		needle.rotation.z = deg_to_rad(128.-256.*pressure)+.01*sin(t*11.)*charge
		glass.set_shader_parameter("phase",t)
		glass.set_shader_parameter("charge",pressure)
		spill.light_energy = .085+(.95+.035*sin(t*8.))*charge
		for i in 3:
			lamps[i].emission_energy_multiplier = .03+smoothstep(.29*i,.29*i+.32,charge)*2.
	if is_instance_valid(detector):
		var rel: Vector3 = detector.get_parent().to_local(game.player.camera.global_position)
		var target := clampf(atan2(rel.x,rel.z),-1.47,1.47)
		if rel.length_squared()>128.:
			target = .4*sin(t*.57)+.34*phase
		angle = move_toward(angle,target,delta*1.75)
		detector.rotation.y = angle
		detector.rotation.x = lerpf(detector.rotation.x,-.045*sin(t*.76),1.-exp(-3.*delta))
		var active := rel.length_squared()<20.
		if active and attention<=0:
			game.score.bank.at("robot.servo",detector.global_position,-9.)
		attention = 3. if active else maxf(0.,attention-delta)
		eye.emission_energy_multiplier = .056+(.44 if active else .06)+.065*charge
		optics.emission_energy_multiplier = .29+charge+.58*smoothstep(.99,1.,sin(t*4.57))
