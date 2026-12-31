extends RefCounted

# Sends run from the higher bus index to the lower one. Keep the user's
# Effects control over all environmental audio, including the air bed.
const LEVELS := {"Music":-8.0,"SFX":0.0,"World":0.0,"Ambience":-6.0}
const SENDS := {"World":"SFX","Ambience":"World"}
# Cue variation must not consume the simulation's global random sequence.
static var dice := RandomNumberGenerator.new()


static func install() -> void:
	for id in LEVELS:
		if AudioServer.get_bus_index(id)>=0:
			continue
		AudioServer.add_bus()
		var at := AudioServer.bus_count-1
		AudioServer.set_bus_name(at,id)
		AudioServer.set_bus_send(at,SENDS.get(id,"Master"))
		AudioServer.set_bus_volume_db(at,LEVELS[id])
	# Several banks can coexist, and the AudioServer survives scene changes.
	# Leave the player's gains alone. Catch summed transients at the output.
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0,i) is AudioEffectHardLimiter:
			return
	var protector := AudioEffectHardLimiter.new()
	protector.ceiling_db = -3.0 # content/audio/sfx_manifest.json
	AudioServer.add_bus_effect(0,protector)


# Voices and panel feedback stay clear of the storm's World filter.
static func output(bus: String, id: String, spatial: bool) -> String:
	var panel := bus=="UI" or id.begins_with("ui.") or id in ["click","move"]
	if bus!="SFX" and AudioServer.get_bus_index(bus)>=0:
		return bus
	if (spatial or not panel) and AudioServer.get_bus_index("World")>=0:
		return "World"
	return "SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"


static func dress(node: Node, id: String, entry: Dictionary, stream: AudioStream, gain: float, pitch: float) -> void:
	var spread := float(entry.get("spread",0.0 if entry.get("loop",false) else .05))
	node.stream = stream
	node.volume_db = float(entry.get("gain",0))+gain+Feel.live.sfx_gain
	node.pitch_scale = maxf(.05,pitch*dice.randf_range(1-spread,1+spread))
	node.bus = output(entry.get("bus","SFX"),id,node is AudioStreamPlayer3D)


# A file can be both a one-shot and a continuous bed. Never mutate its source.
static func loop_copy(stream: AudioStream) -> AudioStream:
	var copy := stream.duplicate() as AudioStream
	if copy is AudioStreamWAV:
		if copy.loop_mode==AudioStreamWAV.LOOP_DISABLED:
			copy.loop_begin = 0
			preload("res://beta/ambience_loop.gd").configure(copy)
	elif "loop" in copy:
		copy.loop = true
	return copy


# The first idle voice, else the one that has been sounding longest.
static func free_voice(pool: Array) -> Node:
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
