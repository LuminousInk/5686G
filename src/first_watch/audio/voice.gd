extends Node

# Captions and turn-taking don't depend on the presence of a sound device.
# A muted voice leaves the reading time and mouth performance intact.
const Prefs = preload("res://first_watch/ui/preferences.gd")
const AUDIO := "res://first_watch/audio/"
var player := AudioStreamPlayer.new()
var actor
var playing := ""
var length := .0
var at := .0
var sounds := {}


func _ready() -> void:
	player.bus = "SFX"
	add_child(player)


func say(character, filename: String, text: String) -> float:
	stop()
	actor = character
	playing = filename
	var file := AUDIO+filename+".ogg"
	var clip := .0
	if ResourceLoader.exists(file):
		player.stream = load(file)
		clip = player.stream.get_length()
		if Prefs.options.speech:
			player.play()
	length = clip if clip>.0 else .35+text.length()*.055
	return maxf(length+.44, .86+text.length()*.052)


func stop() -> void:
	if is_instance_valid(actor):
		actor.talking = 0.
		actor.phoneme = 0.
	actor = null
	player.stop()
	player.stream = null
	playing = ""
	at = .0
	length = .0


func tick(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	at += delta
	var envelope := smoothstep(.0,.073,at)*(1.-smoothstep(length-.116,length,at))
	var voice := .39+.28*sin(22.17*at)+.25*sin(31.26*at)+.11*cos(41.35*at)
	actor.talking = clampf(voice,0.,1.)*envelope
	actor.phoneme = smoothstep(-.36,.68,sin(at*11.23))


func park(paused: bool) -> void:
	player.stream_paused = paused
	if not paused and not Prefs.options.speech:
		player.stop()
