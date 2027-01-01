extends Node

# Street dressing and the sound of each travel stop.
const Media = preload("res://beta/media.gd")
const Streets = preload("res://beta/streets.gd")
# Where each stop is heard from, in its own sector.
const SOUND := {"mission":[56,0,-28],"river_walk":[-42.4,.38,11],"capitol":[-51,0,-64],"stockyards":[-2,0,25],"dealey":[92,0,-11]}
# Saves from when these stops paid out a side quest can hold this record. It
# does nothing now, and must not stop the save from loading.
const RETIRED := "night_mail"
var game


func setup(session) -> void:
	game = session
	for id in SOUND:
		Media.sound(id)
	game.corridor.sectors.prepare_sector = Streets.prepare.bind(game.corridor.sectors,SOUND)
	game.corridor.sectors.sector_started.connect(build)


func build(id: String, entries: Array) -> void:
	if not SOUND.has(id):
		return
	var w = game.corridor
	var root: Node3D = w.sectors.loaded[id]
	var first: Dictionary = entries[0]
	var dressing := Node3D.new()
	var spec: Dictionary = w.resolver.spec("landmark.city_ruin",Vector3.ONE,Color.WHITE,"Station approach")
	w.resolver.tag(dressing,spec,"")
	root.add_child(dressing)
	Streets.mount(dressing,first.furniture,w.sectors.steps)
	w.sectors.steps.append(add_sound.bind(id,root,first.sound_point))


func add_sound(id: String, root: Node3D, at: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	var stream: AudioStreamWAV = Media.sound(id)
	preload("res://beta/ambience_loop.gd").configure(stream)
	sound.name = "StopSound"
	sound.stream = stream
	sound.unit_size = 11
	sound.max_distance = 75
	sound.volume_db = -3
	root.add_child(sound)
	sound.global_position = at+Vector3(-4,3,-4)
	sound.play()
