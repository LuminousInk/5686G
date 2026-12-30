extends Node3D

# Outdoor, roof and vehicle layers follow the active camera. Physical steps use
# the same foot plant as the player's body and leave the enemy pace logic intact.
signal footfall(stood: Vector3, strength: float, side: int, pool: bool, surface: StringName)
const Echo := preload("res://afterstorm/echo.gd")
var game
var bank: SoundBank
var room := Echo.new()
var beds := {}
var tracks_steps := false
var wet := 0.
var effort := 0.
var recovery := 0.
var clock := 5.8
var sleeper := 0.
var rustle := 0.
var walking := 0
var last_ground := ""
var boiler: AudioStreamPlayer3D
var drive := preload("drivetrain.gd").new()
var random := RandomNumberGenerator.new()
var speech := preload("speech.gd").new()


func setup(session) -> void:
	name = "FieldRecordings"
	game = session
	bank = game.score.bank
	random.seed = 157468
	room.setup(game)
	bank.acoustics = self
	bank.ambience("",.18)
	tracks_steps = game.player.has_signal("step_contact")
	if tracks_steps:
		game.player.connect("step_contact",contact)
	if not bank.mute:
		for kind in ["wind","night","rain","front","shelter"]:
			var id: String = "ambience."+kind
			var stream := bank.pick(id)
			if not stream:
				continue
			var source := AudioStreamPlayer.new()
			source.stream = bank.looped(id,stream)
			source.bus = &"Ambience"
			source.volume_db = -70
			beds[kind] = source
			add_child(source)
			if kind=="wind":
				source.play()
		var loco: Node3D = game.get_parent().get_node("Locomotive6")
		boiler = bank.loop_at("machine.hum",loco)
		if boiler:
			boiler.position = Vector3(0,1.6,1)
			boiler.volume_db = -14
	drive.setup(game.car,bank)
	add_child(speech)
	speech.setup(game)


func _exit_tree() -> void:
	if is_instance_valid(bank) and bank.acoustics==self:
		bank.acoustics = null


func route(voice: Node, id: String) -> void:
	room.route(voice,id)


func mix(kind: String, gain: float, delta: float) -> void:
	var loop: AudioStreamPlayer = beds.get(kind)
	if loop==null:
		return
	var level := gain*db_to_linear(float(bank.sounds["ambience."+kind].gain)+Feel.live.sfx_gain)
	loop.volume_linear = maxf(.00003,lerpf(loop.volume_linear,level,1.-exp(-3.9*delta)))
	if not loop.playing and level>.001:
		loop.play(random.randf_range(0,loop.stream.get_length()*.3))
	elif loop.playing and level<.0005 and loop.volume_linear<.001:
		loop.stop()


func tick(delta: float, daylight: float, front: float, rain: float, wetness: float) -> void:
	room.tick(delta)
	var outside := 1.-room.shelter
	var night := 1.-smoothstep(.02,.52,daylight)
	wet = wetness
	mix("wind",(.26+.74*outside)*(1.-.62*night)*(1.-.76*front),delta)
	mix("night",night*(.27+.73*outside)*(1.-.9*rain),delta)
	mix("rain",rain*(.25+.75*outside),delta)
	mix("shelter",rain*room.shelter,delta)
	mix("front",front*(.34+.66*outside),delta)
	body(delta)
	drive.tick(delta)
	if bank.mute:
		return
	sleeper -= delta
	if sleeper<=0:
		sleeper = .4
		if boiler:
			var blocked := room.position_is_blocked(boiler.global_position)
			boiler.bus = Echo.BLOCKED if blocked else &"Ambience"
			boiler.volume_db = (-20. if blocked else -12.)+Feel.live.sfx_gain
	clock -= delta
	if clock<=0:
		clock = random.randf_range(7,18)*lerpf(1.,.33,front)
		if room.ear.length()<81.:
			var at: Vector3 = [Vector3(-21,2,3),Vector3(22,3,-3),Vector3(9,2,11),Vector3(-8,4,-16)][random.randi()%4]
			bank.at("yard.shudder" if front>.48 else "yard.creak",at,-5.,random.randf_range(.73,.96))


func body(delta: float) -> void:
	var pace: float = game.player.velocity.slide(Vector3.UP).length()
	var running: bool = game.player.sprinting and pace>5.4 and not game.car.driving
	effort = move_toward(effort,1. if running else 0.,delta*(.35 if running else .145))
	rustle -= delta
	recovery -= delta
	if effort>.29 and recovery<=0 and not game.car.driving:
		recovery = lerpf(2.53,1.66,effort)+random.randf_range(-.09,.12)
		bank.play("body.exertion",lerpf(-12.,1.,effort),lerpf(.93,1.03,effort))


func contact(point: Vector3, strength: float, side: int) -> void:
	if game.car.driving or game.hp<=0:
		return
	var result := room.hit(point+Vector3.UP*.29,point+Vector3.DOWN*.74)
	var actor: Object = result.get("collider")
	if not actor:
		return
	var material := Feel.surface(actor)
	var kind: String = Score.GROUND.get(material,"step.gravel")
	if actor is Node and actor.name==&"Rails":
		kind = "step.metal" if absf(absf(point.x)-.718)<.16 else "step.wood"
	var stood: Vector3 = result.position
	var pool := stood.y<-.105 and Vector2(stood.x,stood.z).length()<6.5
	footfall.emit(stood,strength,side,pool,actor.name)
	var landing := strength>1.5
	var gain := linear_to_db(clampf(strength,.37,1.6))+(2.5 if landing else 0.)
	var place: Vector3 = stood+Vector3.UP*.15
	var moisture: float = get_parent().moisture_at(stood)
	bank.at(kind,place,gain-5.,random.randf_range(.91,1.04)-(.16 if landing else 0.))
	if pool or moisture>.27:
		bank.at("step.splash" if pool else "step.wet",place,gain-5.-(0. if pool else (1.-moisture)*19.),.88)
	if landing or rustle<=0:
		bank.play("body.strap" if landing or walking%5==2 else "body.canvas",gain-3.,.95)
		rustle = random.randf_range(.39,.72)
	walking += 1
	last_ground = "water" if pool else kind
