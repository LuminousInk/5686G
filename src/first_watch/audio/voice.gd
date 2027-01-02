extends Node

# Captions and turn-taking don't depend on the presence of a sound device.
# A muted voice leaves the reading time and mouth performance intact.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const AUDIO := "res://first_watch/audio/"
const AMBIENCE_DUCK_DB := -6.0
var player := AudioStreamPlayer.new()
# This relative effect belongs only to the voice. Never write the existing
# Ambience/Air/SFX/Music bus gains or weather filters.
var ambience_duck: AudioEffectAmplify
var ambience_fade: Tween
var ambience_target := 0.0
var actor
var playing := ""
var length := .0
var at := .0
var sounds := {}
# Use the existing authored-caption facial expressions for unrecorded lines.
# This is visible acting only, not synthesized speech or recorded lip sync.
# An explicit diagnostic opt-out keeps the former behavior available.
var caption_acting_override := OS.get_environment("LONESTAR_AFTERSTORM_CAPTION_ACTING")
var caption_acting := false


func _ready() -> void:
	player.bus = "SFX"
	add_child(player)
	player.finished.connect(func(): _set_ambience_duck(false))


func _process(_delta: float) -> void:
	# A setting can change while the current line is parked or playing.
	# Stop only the audio; caption length and mouth timing stay intact.
	if player.playing and not Prefs.options.speech:
		player.stop()
	_sync_ambience_duck()


func _sync_ambience_duck() -> void:
	var audible := bool(Prefs.options.speech) and player.playing and not player.stream_paused and player.stream!=null and player.stream.get_length()>0.0
	if audible:
		var speech_bus := AudioServer.get_bus_index(player.bus)
		var master := AudioServer.get_bus_index("Master")
		audible = speech_bus>=0 and not AudioServer.is_bus_mute(speech_bus) and AudioServer.get_bus_volume_db(speech_bus)>-79.9
		if master>=0:
			audible = audible and not AudioServer.is_bus_mute(master) and AudioServer.get_bus_volume_db(master)>-79.9
	_set_ambience_duck(audible)


func _set_ambience_duck(active: bool) -> void:
	var target := AMBIENCE_DUCK_DB if active else 0.0
	if not ambience_duck:
		if not active:
			return
		var bus := AudioServer.get_bus_index("Ambience")
		if bus<0:
			return
		ambience_duck = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(bus,ambience_duck)
	if is_equal_approx(target,ambience_target):
		return
	ambience_target = target
	if ambience_fade:
		ambience_fade.kill()
	# First Watch pauses the world during dialogue. Fade while that
	# pause is active and retarget from the current gain, never compound.
	ambience_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	ambience_fade.tween_property(ambience_duck,"volume_db",target,.12 if active else .35)


func _exit_tree() -> void:
	if ambience_fade:
		ambience_fade.kill()
	if not ambience_duck:
		return
	var bus := AudioServer.get_bus_index("Ambience")
	if bus>=0:
		for i in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus,i)==ambience_duck:
				AudioServer.remove_bus_effect(bus,i)
				break
	ambience_duck = null


func say(character, filename: String, text: String) -> float:
	stop()
	actor = character
	playing = filename
	var file := AUDIO+filename+".ogg"
	var clip := .0
	if ResourceLoader.exists(file,"AudioStream"):
		player.stream = ResourceLoader.load(file,"AudioStream") as AudioStream
		if player.stream:
			clip = player.stream.get_length()
			if Prefs.options.speech and clip>0.0:
				player.play()
	# Existing recorded clip timing remains authoritative. For caption-only
	# lines, a question, loss, or reassurance now moves the existing face
	# rather than leaving every line with identical expression.
	caption_acting = caption_acting_override=="1" or (caption_acting_override!="0" and clip<=0.0)
	if caption_acting and is_instance_valid(actor) and actor.has_method("caption_line"):
		actor.caption_line(text)
	_sync_ambience_duck()
	length = clip if clip>.0 else .35+text.length()*.055
	return maxf(length+.44, .86+text.length()*.052)


func stop() -> void:
	if is_instance_valid(actor):
		actor.talking = 0.
		actor.phoneme = 0.
		if caption_acting and actor.has_method("clear_caption"):
			actor.clear_caption()
	actor = null
	caption_acting = false
	player.stop()
	player.stream = null
	_set_ambience_duck(false)
	playing = ""
	at = .0
	length = .0


func tick(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	at += delta
	if caption_acting and actor.has_method("caption_step"):
		actor.caption_step(at/maxf(.001,length))
	var envelope := smoothstep(.0,.073,at)*(1.-smoothstep(length-.116,length,at))
	var voice := .39+.28*sin(22.17*at)+.25*sin(31.26*at)+.11*cos(41.35*at)
	actor.talking = clampf(voice,0.,1.)*envelope
	actor.phoneme = smoothstep(-.36,.68,sin(at*11.23))


func park(paused: bool) -> void:
	player.stream_paused = paused
	if not paused and not Prefs.options.speech:
		player.stop()
	_sync_ambience_duck()
