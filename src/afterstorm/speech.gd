extends Node3D

# Dialogue Manager still owns every choice, payoff and subtitle. A performance
# is valid only for the exact line shown, so edited text always falls back.
const Company := preload("res://afterstorm/cast/company.gd")
const LIBRARY := "res://afterstorm/dialogue/"
const RATE := 50.
var game
var bank: SoundBank
var tracks := {}
var channels: Array[AudioStreamPlayer3D] = []
var actor: Node3D
var speaker := ""
var phrase := ""
var mouth := PackedFloat32Array()
var started := 0
var index := 0
var fading: Tween
var active := false
var clock := 0.
var level := 0.


func setup(session) -> void:
	game = session
	bank = game.score.bank
	var path := LIBRARY+"index.json"
	if not FileAccess.file_exists(path):
		return
	var rows = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not rows is Dictionary:
		return
	tracks = rows
	name = "Dialogue"
	for i in 2:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Voice%d" % i
		voice.max_distance = 22.
		voice.unit_size = 2.7
		voice.max_db = -1.4
		voice.panning_strength = .71
		voice.attenuation_filter_cutoff_hz = 13400
		voice.bus = &"SFX"
		add_child(voice)
		channels.append(voice)
		voice.finished.connect(ended.bind(i))
	game.conversation.performance = self


func get_line(id: String, words: String) -> Array:
	return tracks.get(id.to_lower(),{}).get(words,[])


func say(body: Node3D, id: String, words: String) -> bool:
	stop()
	if not is_instance_valid(body) or not body.is_inside_tree():
		return false
	var row := get_line(id,words)
	if row.size()!=2:
		return false
	var file := LIBRARY+str(row[0])
	if not ResourceLoader.exists(file,"AudioStream"):
		return false
	var stream := load(file) as AudioStream
	if not stream or stream.get_length()<=0:
		return false
	actor = body
	speaker = id
	phrase = words
	mouth = PackedFloat32Array(row[1])
	for i in mouth.size():
		mouth[i] /= 255.
	clock = 0.
	active = true
	started += 1
	index = 1-index
	var channel := channels[index]
	channel.stop()
	channel.global_position = lips()
	channel.stream = stream
	channel.pitch_scale = 1.
	channel.volume_db = Feel.live.sfx_gain-1.
	channel.bus = &"SFX"
	if not bank.mute:
		if bank.acoustics:
			bank.acoustics.route(channel,"dialogue")
		channel.play()
	Company.voice(actor,words,mouth,RATE,channel if not bank.mute else null)
	return true


func lips() -> Vector3:
	var figure := actor.get_node_or_null("VisualRoot") as Node3D
	var at := figure.global_position if figure else actor.global_position
	return at+Vector3.UP*(float(actor.get_meta("eyes",1.48))-.084)


func ended(channel: int) -> void:
	if channel==index:
		clear()


func clear() -> void:
	active = false
	level = 0.
	speaker = ""
	phrase = ""
	mouth.clear()
	if is_instance_valid(actor):
		Company.stop_voice(actor)
	actor = null


func stop() -> void:
	if not active:
		return
	if fading and fading.is_valid():
		fading.kill()
	var current := channels[index]
	if current.playing:
		fading = create_tween()
		fading.tween_property(current,"volume_db",-60.,.042)
		fading.tween_callback(current.stop)
	clear()


func _physics_process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(actor) or not actor.is_inside_tree() or not game.conversation.active:
		stop()
		return
	var source := channels[index]
	source.global_position = lips()
	# Audio is clocked independently when the renderer stalls. Never cut off a
	# slow mixer with the game clock. Only the silent test driver uses delta.
	if bank.mute:
		clock += delta
	elif source.playing:
		clock = preload("res://afterstorm/cast/voice.gd").playhead(source)
	else:
		clear()
		return
	if floori(clock*RATE)<mouth.size():
		level = mouth[floori(clock*RATE)]
	elif bank.mute:
		stop()
	else:
		level = 0.
