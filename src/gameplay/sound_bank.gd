class_name SoundBank
extends Node

# Recorded sounds and music from content/audio/library.json. The files live outside the repository,
# so every call stays silent and harmless when they are missing.
const BOOK := "audio/library.json"
const PLACED := 18
const FLAT := 8
# The same sound is never started twice inside this many milliseconds, nor by more than this many voices at once.
const APART := 28
const CROWD := 5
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
# Set by Acoustics: decides how a placed sound reaches the ear.
var room
var began := {}
var turned_away := 0


func _init(book := {}) -> void:
	name = "SoundBank"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if book.is_empty():
		book = read()
		var exact := preload("res://gameplay/owner_recorded_audio.gd").read()
		for id in exact:
			var recovered: Dictionary = exact[id]
			if book.get("sounds",{}).has(id):
				book.sounds[id]["recovered_files"] = recovered.paths
				book.sounds[id]["recovered_credit"] = recovered.credit
	sounds = book.get("sounds",{})
	tunes = book.get("music",{})


static func read() -> Dictionary:
	var path := preload("res://gameplay/session.gd").content(BOOK)
	var found = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return found if found is Dictionary else {}


func _ready() -> void:
	mute = DisplayServer.get_name()=="headless"
	make_buses()
	for i in PLACED:
		var node := AudioStreamPlayer3D.new()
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
		node.play()


# A sound somewhere in the world. Too far to hear, or one of a crowd, and it takes no voice.
func at(id: String, point: Vector3, gain := 0.0, pitch := 1.0) -> void:
	var stream := pick(id)
	if not stream or placed.is_empty():
		return
	var reach := float(sounds[id].get("reach",REACH))
	var far := 0.0
	if room:
		far = room.ear().distance_to(point)
		if far>reach:
			return
	var now := Time.get_ticks_msec()
	if room and (now-int(began.get(id,-APART))<APART or placed.filter(func(node): return node.playing and node.get_meta("id","")==id).size()>=CROWD):
		turned_away += 1
		return
	var loud := float(sounds[id].get("gain",0))+gain-far*40/reach
	var node: AudioStreamPlayer3D = quiet_voice(loud)
	if not node:
		turned_away += 1
		return
	began[id] = now
	node.set_meta("id",id)
	node.set_meta("loud",loud)
	node.global_position = point
	node.max_distance = reach
	node.unit_size = clampf(reach/9.0,4.0,60.0)
	dress(node,id,stream,gain,pitch)
	if room:
		room.place(node,point)
	node.play()


# An idle voice, else the faintest one sounding, unless the new sound would be fainter still.
func quiet_voice(loud: float) -> AudioStreamPlayer3D:
	var best: AudioStreamPlayer3D
	var least := loud
	for node in placed:
		if not node.playing:
			return node
		var held: float = node.get_meta("loud",0.0)-node.get_playback_position()*9
		if held<=least:
			least = held
			best = node
	return best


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
		if AudioServer.get_bus_index("Air")>=0:
			bed.bus = "Air"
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


# Where the music sits when nothing is ducking it: the mix as made, moved by the player's own slider.
static func full() -> float:
	return LOUD.Music+linear_to_db(maxf(.0001,GameSettings.value("music")/80.0))


# Lowers the music for a line of speech or a blast, then lets it back up.
func duck(db: float, seconds: float) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus<0 or not is_inside_tree():
		return
	if ducking:
		ducking.kill()
	var turn := func(value: float): AudioServer.set_bus_volume_db(bus,value)
	var top := full()
	ducking = create_tween()
	ducking.tween_method(turn,AudioServer.get_bus_volume_db(bus),top-absf(db),.12)
	ducking.tween_interval(maxf(seconds,.05))
	ducking.tween_method(turn,top-absf(db),top,.7)


func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index("Music")
	if ducking and bus>=0:
		ducking.kill()
		AudioServer.set_bus_volume_db(bus,full())


# Counts the call, then returns a variant that is not the one heard last, or null.
func pick(id: String) -> AudioStream:
	counts[id] = counts.get(id,0)+1
	if mute or not sounds.has(id):
		return null
	# A partial install can contain a missing first take or a mixture of
	# present and absent takes. Rotate only among streams that really load.
	var installed := installed_recordings(id)
	return fetch(choose_from(id,installed)) if not installed.is_empty() else null


func installed_recordings(id: String) -> Array:
	var available := []
	if not sounds.has(id):
		return available
	for path in sounds[id].get("files",[]):
		if fetch(path):
			available.append(path)
	if available.is_empty():
		for path in sounds[id].get("recovered_files",[]):
			if fetch(path):
				available.append(path)
	return available


func choose(id: String) -> String:
	return choose_from(id,sounds[id].get("files",[]))


func choose_from(id: String, files: Array) -> String:
	if files.is_empty():
		return ""
	var index := randi()%files.size()
	if files.size()>1 and index==last.get(id,-1):
		index = (index+1+randi()%(files.size()-1))%files.size()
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
	node.pitch_scale = maxf(.05,pitch*randf_range(1-spread,1+spread))
	var bus: String = entry.get("bus","SFX")
	node.bus = bus if AudioServer.get_bus_index(bus)>=0 else "Master"
