extends Node3D

# A separate dry battery runs these semaphores even before No. 6 is live.
# A horizontal blade protects an occupied approach. One bell starts an attack,
# then the signals clear independently, including after reinforcements.
const Lamp := preload("plaques.gd")
const Flag := preload("res://afterstorm/workshop/semaphore.gltf")
const Bell := preload("res://afterstorm/workshop/bell.gltf")
const BRACKET := Vector3(-3.59,6.05,-16.966)
const ALARM := Color("ff3618")
const SOURCES := ["East","West","South"]
const ACCENT := {"ghoul":"ghoul.screech","human.male":"human.male.shout","mutant":"mutant.attack"}
var game
var bank: SoundBank
var blades: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var glass: Array[StandardMaterial3D] = []
var pitch := [1.,1.,1.]
var velocity := [0.,0.,0.]
var warning := [0.,0.,0.]
var occupied := [false,false,false]
var warning_pos := Vector3.ZERO
var yoke: Node3D
var hammer: Node3D
var previous := false
var run := 0.
var sample := 0.
var siren := false
var notified := false
var rings := 0
var notices := 0


func setup(host) -> void:
	name = "GateIndicators"
	game = host.game
	bank = game.score.bank
	for i in 3:
		var mast: Node3D = Flag.instantiate()
		mast.name = SOURCES[i]
		add_child(mast)
		if i<2:
			var post: Node3D = host.grid.boxes[1-i]
			mast.transform = post.transform*Transform3D(Basis(),Vector3(0,2.97,-.136))
			if i==1:
				mast.scale.x = -1.
		else:
			mast.position = Vector3(-2.918,6.895,-17.233)
		blades.append(mast.find_child("Blade",true,false))
		blades[i].rotation.z = -1.05
		glass.append(Lamp.lens(mast,"Lantern",ALARM))
		lamps.append(Lamp.lamp(mast,Vector3(0,.025,.605),4.92 if i<2 else 6.85,Color("ff5836")))
		lamps[i].hide()
	var bell: Node3D = Bell.instantiate()
	add_child(bell)
	bell.position = BRACKET
	bell.rotation.y = .21
	yoke = bell.find_child("Yoke",true,false)
	hammer = bell.find_child("Clapper",true,false)
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		mesh.layers |= Visuals.BOUNCED
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh.visibility_range_end = 92.
		mesh.lod_bias = .63
		if mesh.name!=&"Housing":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.story.fired.connect(reset)


func reset(id: String) -> void:
	if id!="restored":
		return
	previous = false
	notified = false
	run = 0.
	sample = 0.
	siren = false
	for i in 3:
		occupied[i] = false
		warning[i] = 0.
		velocity[i] = 0.
		pitch[i] = 1.
		move(i)
	swing(0.)


func ring() -> void:
	previous = true
	notified = false
	siren = false
	run = 0.
	sample = 0.
	rings += 1
	bank.at("bell.big",BRACKET,1.)
	bank.duck(9,3)


func tick(dt: float) -> void:
	var wave = game.yard.defense
	if wave.active and not previous:
		ring()
	if not wave.active and not previous:
		return
	run += dt
	sample -= dt
	if sample<=0:
		sample = .093
		var counts: Array = wave.counts() if wave.active else [0,0,0]
		for i in 3:
			var now: bool = counts[i]>0
			if occupied[i]!=now:
				bank.at("grid.relay",lamps[i].global_position,-1.,.72+.08*i)
			occupied[i] = now
		if not notified and wave.active and run>.57:
			call_gate(wave)
	if not siren and run>1.04 and wave.active and wave.label!="raid_prologue":
		siren = true
		bank.at("siren.raid",BRACKET+Vector3.UP,-3.,.94)
	var rolling := false
	for i in 3:
		var here := 0. if occupied[i] else 1.
		var axis := Feel.spring(Vector2(pitch[i]-here,velocity[i]),119.,13.3,minf(.05,dt))
		pitch[i] = here+axis.x
		velocity[i] = axis.y
		warning[i] = move_toward(warning[i],1.-here,dt*(6.8 if occupied[i] else 2.9))
		move(i)
		rolling = rolling or absf(axis.x)+absf(axis.y)>.001 or warning[i]>0.
	if run<4.5:
		swing(run)
	else:
		swing(0.)
		if not rolling and not wave.active:
			previous = false


func move(i: int) -> void:
	blades[i].rotation.z = -1.05*pitch[i]
	var power: float = warning[i]
	if GameSettings.value("lightning")>=.5:
		power *= 1.-.455*pow(.5-.5*cos(5.35*run+i*.58),2.)
	glass[i].emission_energy_multiplier = .012+power*9.2
	lamps[i].light_energy = 1.78*power
	lamps[i].visible = power>.01


func swing(t: float) -> void:
	var pull := smoothstep(0.,.15,t)*exp(-1.19*maxf(0.,t-1.12))
	yoke.rotation.z = .58*sin(7.94*t)*pull
	hammer.rotation.z = yoke.rotation.z+.52*sin(7.94*t-1.45)*pull


func call_gate(wave) -> void:
	var ear: Vector3 = game.player.camera.global_position
	var closest: Node3D
	var best := 110.
	for actor in wave.attackers:
		if not is_instance_valid(actor) or not actor.visible or not game.targets.has(actor):
			continue
		var d := ear.distance_to(actor.global_position)
		if d<best:
			best = d
			closest = actor
	if not closest:
		return
	notified = true
	notices += 1
	var id := String(closest.get_meta("enemy",""))
	var species := String(Score.VOICES.get(id,""))
	var cue: String = ACCENT.get(species,species+".attack")
	warning_pos = closest.global_position+Vector3.UP*1.48
	if bank.has(cue):
		# A loud warning has a longer reach than incidental combat grunts.
		var gap := ear.distance_to(warning_pos)
		var at := ear+ear.direction_to(warning_pos)*minf(11.,gap)
		bank.at(cue,at,clampf(5.-linear_to_db(maxf(1.,gap/18.)),-10.,5.),.89)
	else:
		game.score.cry(closest,"roar")
