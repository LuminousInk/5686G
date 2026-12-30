class_name Acoustics
extends Node

# How the place answers: which bus a sound leaves by, what a gun gets back from the yard or the shed, the wind outside
# and in, tin that ticks and groans overhead, and life a long way off. One short ray every sixth tick does the listening.
const FEELERS := [Vector3(0,1,0),Vector3(.7,.7,0),Vector3(0,.85,.5),Vector3(-.7,.7,0),Vector3(.02,1,.1),Vector3(0,.7,-.7),Vector3(-.4,.85,.3),Vector3(.4,.85,-.3)]
const REACH := 17.0
const TAILS := 3
const HUMS := [Vector3(29.2,1,17.5),Vector3(-32,1,12.3)]
const FAR := [["far.crow",.8],["far.dog",.6],["work.hammer",.7],["wood.creak",.3]]
const ORIGINAL_SHUDDER := "yard.shudder"
const SHUDDER_SOURCE := preload("res://afterstorm/audio/grid_effects_current.gd")
const SHUDDER_FILES := ["res://afterstorm/audio/yard_shudder_1.ogg","res://afterstorm/audio/yard_shudder_2.ogg","res://afterstorm/audio/yard_shudder_3.ogg"]
const SHUDDER_PINS := [{"bytes":6697,"git_blob":"b59a1893580bdeef08f37e7e647a52dd760836fc"},{"bytes":6218,"git_blob":"5c6304644a8d2e0ea27ab55349ad1cdc38bb88fd"},{"bytes":5897,"git_blob":"f79ff39f9134c013e7b4fead0867db9902ee312c"}]
var game
var bank: SoundBank
var heard := PackedByteArray()
var beat := 0
# Nought under open sky, one with a roof and walls on every side.
var shelter := 0.0
var tails: Array[AudioStreamPlayer] = []
var tail := 0
var tail_wait := 0.0
var hush: AudioEffectLowPassFilter
var shed_wind: AudioStreamPlayer
var gusts := FastNoiseLite.new()
var clock := 0.0
var creak := 6.0
var life := 9.0
var shudder_checked := false
var shudder_ready := false


func _init(session, book: SoundBank) -> void:
	name = "Acoustics"
	game = session
	bank = book
	heard.resize(FEELERS.size())
	gusts.frequency = .11
	YardSurfaces.plan(session.data("zones/roundhouse_greybox").yard)


func _ready() -> void:
	var walls := AudioEffectLowPassFilter.new()
	walls.cutoff_hz = 950
	add_bus("Behind","SFX",walls)
	var hall := AudioEffectReverb.new()
	hall.room_size = .62
	hall.damping = .42
	hall.spread = .8
	hall.hipass = .12
	hall.dry = .92
	hall.wet = .17
	hall.predelay_msec = 22
	add_bus("Hall","SFX",hall)
	add_bus("Air","Ambience",AudioEffectLowPassFilter.new())
	hush = AudioServer.get_bus_effect(AudioServer.get_bus_index("Air"),0)
	for i in TAILS:
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		tails.append(voice)
		add_child(voice)
	shed_wind = AudioStreamPlayer.new()
	shed_wind.bus = "Ambience"
	add_child(shed_wind)
	bank.room = self
	game.armory.vfx.passed.connect(whip)
	hum.call_deferred()


# Machines that are drawn running are heard running, from where they stand.
func hum() -> void:
	for spot in HUMS:
		var post := Node3D.new()
		post.position = spot
		game.add_child(post)
		bank.loop_at("machine.hum",post)


static func add_bus(id: String, into: String, effect: AudioEffect) -> void:
	if AudioServer.get_bus_index(id)>=0:
		return
	AudioServer.add_bus()
	var at := AudioServer.bus_count-1
	AudioServer.set_bus_name(at,id)
	AudioServer.set_bus_send(at,into)
	AudioServer.add_bus_effect(at,effect)


func ear() -> Vector3:
	var eye := get_viewport().get_camera_3d()
	return eye.global_position if eye else game.player.global_position+Vector3.UP*1.6


func inside() -> bool:
	return shelter>.55


# The way in for every placed sound. A wall between takes the top off it and some of the level.
func place(voice: AudioStreamPlayer3D, point: Vector3) -> void:
	if voice.bus!="SFX":
		return
	if inside():
		voice.bus = "Hall"
	var from := ear()
	var far := from.distance_to(point)
	if far<3 or far>140:
		return
	var hit: Dictionary = game.ray(from,point,[game.player.get_rid()])
	if hit and hit.position.distance_to(point)>1.35:
		voice.bus = "Behind"
		voice.volume_db -= 5


# What comes back after a shot. Rapid fire shares three voices, so a burst rolls instead of piling up.
func answer_shot(gain: float) -> void:
	if tail_wait>0:
		return
	tail_wait = .2
	var id := "tail.shed" if inside() else "tail.yard"
	var stream := bank.pick(id)
	if stream:
		var voice := tails[tail]
		tail = (tail+1)%TAILS
		bank.dress(voice,id,stream,gain+(0.0 if inside() else -4.0*shelter),1.0)
		voice.play()


# A round that went by close enough to hear.
func whip(from: Vector3, to: Vector3) -> void:
	var here := ear()
	if from.distance_squared_to(here)<25:
		return
	var near := Geometry3D.get_closest_point_to_segment(here,from,to)
	var gap := near.distance_to(here)
	if gap<2.6 and near.distance_squared_to(from)>4:
		bank.at("near.crack",near,-gap*2.2)


func _physics_process(delta: float) -> void:
	beat += 1
	if beat%6:
		return
	var i := (beat/6)%FEELERS.size()
	var from := ear()
	heard[i] = 1 if game.ray(from,from+FEELERS[i].normalized()*REACH,[game.player.get_rid()]) else 0
	var roof := 0
	for flag in heard:
		roof += flag
	shelter = lerpf(shelter,smoothstep(.25,.9,roof/float(FEELERS.size())),1-exp(-delta*6*2.2))


func _process(delta: float) -> void:
	tail_wait = maxf(0,tail_wait-delta)
	if bank.mute or get_tree().paused:
		return
	clock += delta
	var gust := gusts.get_noise_1d(clock)
	var air := AudioServer.get_bus_index("Air")
	AudioServer.set_bus_volume_db(air,gust*5-9.0*shelter)
	hush.cutoff_hz = lerpf(9500+gust*4500,850,sqrt(shelter))
	breeze(gust)
	creak -= delta*(1+maxf(0,gust)*3)
	life -= delta
	if creak<=0:
		creak = randf_range(7,19)
		var hit: Dictionary = game.ray(ear(),ear()+Vector3(randf_range(-1,1),.8,randf_range(-1,1)).normalized()*26,[game.player.get_rid()])
		if hit and Feel.surface(hit.collider) in ["tin","metal"]:
			# One existing real roof event. A severe dust front may choose the
			# historical shudder instead; never start an extra sound or timer.
			var cue := roof_cue()
			var pitch := randf_range(.85,1.1)
			bank.at(cue,hit.position,gust*4-(5. if cue==ORIGINAL_SHUDDER else 0.),pitch*(.87 if cue==ORIGINAL_SHUDDER else 1.))
	if life<=0:
		life = randf_range(16,44)
		if not game.yard.defense.active and not game.car.driving:
			distant()


# Original severe-front sound only, against the sole current Weather clock.
# Calmer conditions, default opt-out, missing or changed source always retain
# the current original tin.creak cue. No duplicate bank IDs or ambient beds.
func roof_cue() -> String:
	if OS.get_environment("LONESTAR_AFTERSTORM_ROOF_SHUDDER")!="1" or not is_instance_valid(game.storm):
		return "tin.creak"
	if game.storm.phase!=Weather.Phase.INSIDE or game.storm.core()<.48 or game.storm.wind<.55:
		return "tin.creak"
	if not shudder_checked:
		shudder_checked = true
		if not bank.has(ORIGINAL_SHUDDER):
			shudder_ready = exact_shudder()
			if shudder_ready:
				bank.sounds[ORIGINAL_SHUDDER] = {"gain":-13,"reach":69,"bus":"Ambience","credit":"100 CC0 metal and wood SFX by rubberduck (CC0 1.0)","files":Array(SHUDDER_FILES)}
	return ORIGINAL_SHUDDER if shudder_ready else "tin.creak"


func exact_shudder() -> bool:
	for i in SHUDDER_FILES.size():
		var path: String = SHUDDER_FILES[i]
		var pin: Dictionary = SHUDDER_PINS[i]
		if not ResourceLoader.exists(path,"AudioStream"):
			return false
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.size()!=pin.bytes or SHUDDER_SOURCE.git_blob(raw)!=pin.git_blob:
			return false
	return true


# The shed's own low moan comes up as the open wind goes down.
func breeze(gust: float) -> void:
	if shelter>.06 and not shed_wind.playing:
		var stream := bank.pick("wind.shed")
		if stream:
			shed_wind.stream = bank.looped("wind.shed",stream)
			shed_wind.play()
	elif shelter<=.02 and shed_wind.playing:
		shed_wind.stop()
	if shed_wind.playing:
		shed_wind.volume_db = float(bank.sounds["wind.shed"].gain)+linear_to_db(maxf(.001,shelter))+gust*4


func distant() -> void:
	var night: bool = game.director.hours.goal in ["night","small"]
	var row: Array = FAR.pick_random()
	if randf()>row[1] or (night and row[0] in ["far.crow","work.hammer"]):
		return
	var way := Vector3.FORWARD.rotated(Vector3.UP,randf()*TAU)
	bank.at(row[0],ear()+way*randf_range(45,80)+Vector3.UP*randf_range(0,8),0,1)
