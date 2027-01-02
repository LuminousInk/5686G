class_name StormSound
extends Node3D

# Heard coming from two miles off, then all round, then through a tin roof. Between gusts it drops, and that is when to listen.
const BUS := "Storm"
const HALL := "res://archive/audio/storm/%s.ogg"
var storm
var game
var beds := {}
var shade := AudioEffectLowPassFilter.new()
var dull := AudioEffectLowPassFilter.new()
var rolls := []
var clank := 2.0
var closeness := 0.0
var muted := false


func _init(owner) -> void:
	storm = owner
	game = storm.game


func _ready() -> void:
	muted = game.score.bank.mute
	SoundBank.make_buses()
	if AudioServer.get_bus_index(BUS)<0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,BUS)
		AudioServer.set_bus_send(AudioServer.bus_count-1,"SFX")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS),-5)
	shade.cutoff_hz = 18000
	AudioServer.add_bus_effect(AudioServer.get_bus_index(BUS),shade)
	storm.struck.connect(func(away): rolls.append([minf(away/340.0,7),away]))
	for id in ["roar","wind","grit","moan"]:
		bed(id)


func bed(id: String) -> void:
	if muted:
		return
	var source: AudioStream
	if ResourceLoader.exists(HALL % id,"AudioStream"):
		source = load(HALL % id) as AudioStream
	elif id=="wind":
		# The owner build has an original strong wind take even when the
		# dedicated archive storm stem is absent. Use it on the actual storm
		# clock, gust and shelter curve, not a new synthetic sound.
		source = game.score.bank.recording("ambience.wind")
	if not source or source.get_length()<=0:
		return
	var node: Node = AudioStreamPlayer3D.new() if id=="roar" else AudioStreamPlayer.new()
	node.stream = SoundBank.Mix.loop_copy(source)
	node.volume_db = -60
	node.bus = BUS
	if node is AudioStreamPlayer3D:
		node.unit_size = 60
		node.max_distance = 0
		node.attenuation_filter_cutoff_hz = 20500
		node.panning_strength = 1.6
	add_child(node)
	node.play(randf()*minf(4,source.get_length()))
	beds[id] = node


func jumped() -> void:
	rolls.clear()


func level(id: String, amount: float) -> void:
	if beds.has(id):
		beds[id].volume_db = linear_to_db(clampf(amount,.0008,1.2))+Feel.live.sfx_gain


func _process(delta: float) -> void:
	var clock: float = storm.clock
	var eye := get_viewport().get_camera_3d()
	var at: Vector3 = eye.global_position if eye else game.player.global_position
	var deep: float = storm.depth_at(at)
	var fade: float = storm.fade()
	closeness = move_toward(closeness,1.0 if storm.sheltered else 0.0,delta*1.6)
	if beds.has("roar"):
		# It has a direction until it has you.
		beds.roar.global_position = at-Vector3(Weather.HEADING.x,-.1,Weather.HEADING.y)*lerpf(50,3,deep)
	var coming := pow(clampf(1+clock/110.0,0,1),2.2)
	level("roar",(coming*.9 if clock<0 else lerpf(.95,.42,deep))*fade)
	level("wind",(storm.wind*(.35+.65*storm.gust))*lerpf(1,.32,closeness)*.85)
	level("grit",deep*(.15+.85*storm.gust)*lerpf(.7,.2,closeness))
	level("moan",storm.wind*closeness*.8*(.4+.6*storm.gust))
	shade.cutoff_hz = lerpf(18000,1500,closeness)
	muffle(deep)
	for row in rolls.duplicate():
		row[0] -= delta
		if row[0]<=0:
			rolls.erase(row)
			game.score.bank.play("thunder.near" if row[1]<500 else "thunder.far",-clampf(row[1]/260.0,0,9))
	listen(delta,deep)


# Muffle the world without filtering dialogue or the panel controls.
func muffle(deep: float) -> void:
	var bus := AudioServer.get_bus_index("World")
	var at := effect_slot(bus,dull)
	if deep>.05 and at<0 and not muted:
		AudioServer.add_bus_effect(bus,dull)
	elif deep<=.05 and at>=0:
		AudioServer.remove_bus_effect(bus,at)
	dull.cutoff_hz = lerpf(18000,5200,deep*storm.gust)


static func effect_slot(bus: int, effect: AudioEffect) -> int:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus,i)==effect:
			return i
	return -1


# Whoever is out there wears buckles, chain and plate. The nearest one gives himself away every second or two.
func listen(delta: float, deep: float) -> void:
	clank -= delta
	if clank>0 or deep<.3:
		return
	clank = randf_range(1.1,2.3)
	var best := 34.0
	var who: Node3D
	for body in game.yard.defense.attackers:
		if is_instance_valid(body) and body.visible and game.targets.has(body):
			var away: float = body.global_position.distance_to(game.player.global_position)
			if away<best:
				best = away
				who = body
	if who:
		game.score.bank.at("storm.buckle",who.global_position+Vector3.UP,4,randf_range(.8,1.1))


func finish() -> void:
	for pair in [["World",dull],[BUS,shade]]:
		var bus := AudioServer.get_bus_index(pair[0])
		var at := effect_slot(bus,pair[1]) if bus>=0 else -1
		if at>=0:
			AudioServer.remove_bus_effect(bus,at)
