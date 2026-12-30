class_name SoundBank
extends Node

# User-mounted recordings keep priority. The desktop effects provide a portable
# mix for unfilled slots without changing the optional archive or its music list.
const BOOK := "audio/library.json"
const PLACED := 14
const FLAT := 6
const REACH := 90.0
const LOUD := {"Music":-8.0,"SFX":0.0,"Ambience":-6.0}

var sounds := {}
var tunes := {}
var streams := {}
var counts := {}
var last := {}
var placed: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var decks: Array[AudioStreamPlayer] = []
var deck := 0
var playing := ""
var fading: Tween
var ducking: Tween
var mute := false
var acoustics
var takes := RandomNumberGenerator.new()


func _init(book := {}) -> void:
	name = "SoundBank"
	takes.seed = 56862254
	process_mode = Node.PROCESS_MODE_ALWAYS
	if book.is_empty():
		book = read()
	sounds = book.get("sounds",{})
	tunes = book.get("music",{})


static func read() -> Dictionary:
	var path := preload("res://gameplay/session.gd").content(BOOK)
	var found = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	var book: Dictionary = found if found is Dictionary else {"sounds":{}}
	var desktop := "res://afterstorm/audio/effects.json"
	if FileAccess.file_exists(desktop):
		var stock: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(desktop))
		for id in stock:
			var files: Array = book.sounds.get(id,{}).get("files",[])
			if files.is_empty() or not ResourceLoader.exists(files[0],"AudioStream"):
				book.sounds[id] = stock[id]
	return book


func _ready() -> void:
	mute = DisplayServer.get_name()=="headless"
	make_buses()
	for i in PLACED:
		var node := AudioStreamPlayer3D.new()
		node.max_db = 0.0
		node.unit_size = 9
		node.attenuation_filter_cutoff_hz = 9000
		placed.append(node)
		add_child(node)
	for i in FLAT:
		flat.append(AudioStreamPlayer.new())
		add_child(flat[i])
	for i in 2:
		decks.append(AudioStreamPlayer.new())
		decks[i].bus = "Music"
		add_child(decks[i])


static func make_buses() -> void:
	for id in LOUD:
		if AudioServer.get_bus_index(id)<0:
			AudioServer.add_bus()
			var at := AudioServer.bus_count-1
			AudioServer.set_bus_name(at,id)
			AudioServer.set_bus_send(at,"Master")
			AudioServer.set_bus_volume_db(at,LOUD[id])


func has(id: String) -> bool:
	return sounds.has(id)


# A menu or first-person sound, the same in both ears.
func play(id: String, gain := 0.0, pitch := 1.0) -> void:
	var stream := pick(id)
	if stream and flat.size()>0:
		var node: AudioStreamPlayer = free_voice(flat)
		dress(node,id,stream,gain,pitch)
		if acoustics:
			acoustics.route(node,id)
		node.play()


# A sound somewhere in the world.
func at(id: String, point: Vector3, gain := 0.0, pitch := 1.0) -> void:
	var stream := pick(id)
	if stream and placed.size()>0:
		var node: AudioStreamPlayer3D = free_voice(placed)
		node.global_position = point
		node.max_distance = float(sounds[id].get("reach",REACH))
		node.unit_size = clampf(node.max_distance/9.0,4.0,60.0)
		dress(node,id,stream,gain,pitch)
		if acoustics:
			acoustics.route(node,id)
		node.play()


# A steady sound that follows a node and goes with it. Null when there is nothing to hear.
func loop_at(id: String, node: Node3D) -> AudioStreamPlayer3D:
	if not is_instance_valid(node):
		return null
	var tag := "Loop_"+id.replace(".","_")
	var running := node.get_node_or_null(tag) as AudioStreamPlayer3D
	if running:
		return running
	var stream := pick(id)
	if not stream:
		return null
	var voice := AudioStreamPlayer3D.new()
	voice.name = tag
	voice.max_distance = float(sounds[id].get("reach",REACH))
	voice.unit_size = clampf(voice.max_distance/9.0,4.0,60.0)
	voice.attenuation_filter_cutoff_hz = 9000
	dress(voice,id,looped(id,stream),0.0,1.0)
	voice.autoplay = true
	node.add_child(voice)
	return voice


# The bed under a place: wind by day, crickets by night. An empty id clears it.
func ambience(id: String, fade := 3.0) -> void:
	var old := get_node_or_null("Bed")
	if old:
		if old.get_meta("id")==id:
			return
		old.name = "OldBed"
		var gone := create_tween()
		gone.tween_property(old,"volume_db",-60.0,maxf(fade,.05))
		gone.tween_callback(old.queue_free)
	var stream := pick(id) if not id.is_empty() else null
	if stream:
		var bed := AudioStreamPlayer.new()
		bed.name = "Bed"
		bed.set_meta("id",id)
		dress(bed,id,looped(id,stream),0.0,1.0)
		var full := bed.volume_db
		bed.volume_db = -60
		add_child(bed)
		bed.play()
		create_tween().tween_property(bed,"volume_db",full,maxf(fade,.05))


# Crossfades to a mood. The same mood again changes nothing; an empty id fades to silence.
func music(id: String, fade := 2.0) -> void:
	if id==playing:
		return
	counts[id] = counts.get(id,0)+1
	playing = id
	var entry: Dictionary = tunes.get(id,{})
	var stream := fetch(entry.get("file","")) if not mute else null
	if decks.is_empty():
		return
	if fading:
		fading.kill()
	fading = create_tween().set_parallel()
	fade = maxf(fade,.05)
	var old := decks[deck]
	deck = 1-deck
	var next := decks[deck]
	next.stop()
	fading.tween_property(old,"volume_db",-60.0,fade)
	fading.tween_callback(old.stop).set_delay(fade)
	if stream:
		if entry.get("loop",true) and "loop" in stream:
			stream.loop = true
		next.stream = stream
		next.volume_db = -40
		next.play()
		fading.tween_property(next,"volume_db",float(entry.get("gain",0)),fade*.7)


# Lowers the music for a line of speech or a blast, then lets it back up.
func duck(db: float, seconds: float) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus<0 or not is_inside_tree():
		return
	if ducking:
		ducking.kill()
	var turn := func(value: float): AudioServer.set_bus_volume_db(bus,value)
	var full: float = LOUD.Music
	ducking = create_tween()
	ducking.tween_method(turn,AudioServer.get_bus_volume_db(bus),full-absf(db),.12)
	ducking.tween_interval(maxf(seconds,.05))
	ducking.tween_method(turn,full-absf(db),full,.7)


func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index("Music")
	if ducking and bus>=0:
		ducking.kill()
		AudioServer.set_bus_volume_db(bus,LOUD.Music)


# Counts the call, then returns a variant that is not the one heard last, or null.
func pick(id: String) -> AudioStream:
	counts[id] = counts.get(id,0)+1
	if mute or not sounds.has(id):
		return null
	return fetch(choose(id))


func choose(id: String) -> String:
	var files: Array = sounds[id].get("files",[])
	if files.is_empty():
		return ""
	var index := takes.randi()%files.size()
	if files.size()>1 and index==last.get(id,-1):
		index = (index+1+takes.randi()%(files.size()-1))%files.size()
	last[id] = index
	return files[index]


func fetch(path: String) -> AudioStream:
	if not streams.has(path):
		streams[path] = load(path) as AudioStream if ResourceLoader.exists(path,"AudioStream") else null
	return streams[path]


# One-shots and loops may share a file, so the loop gets its own copy.
func looped(id: String, stream: AudioStream) -> AudioStream:
	var key := "loop:"+id
	if not streams.has(key):
		var copy := stream.duplicate() as AudioStream
		if "loop" in copy:
			copy.loop = true
		streams[key] = copy
	return streams[key]


# The first idle voice, else the one that has been sounding longest.
func free_voice(pool: Array) -> Node:
	var best: Node = pool[0]
	var oldest := -1.0
	for node in pool:
		if not node.playing:
			return node
		var age: float = node.get_playback_position()
		if age>oldest:
			oldest = age
			best = node
	return best


func dress(node: Node, id: String, stream: AudioStream, gain: float, pitch: float) -> void:
	var entry: Dictionary = sounds[id]
	var spread := float(entry.get("spread",0.0 if entry.get("loop",false) else .05))
	node.stream = stream
	node.volume_db = float(entry.get("gain",0))+gain+Feel.live.sfx_gain
	node.pitch_scale = maxf(.05,pitch*takes.randf_range(1-spread,1+spread))
	var bus: String = entry.get("bus","SFX")
	node.bus = bus if AudioServer.get_bus_index(bus)>=0 else "Master"
