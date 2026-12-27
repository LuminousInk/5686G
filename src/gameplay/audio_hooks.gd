extends Node

signal triggered(id: String)
var slots := {}
var unresolved := {}
var counts := {}
var local := {}


func _ready() -> void:
	for slot in get_parent().data("audio/sfx_manifest").assets:
		slots[slot.id] = slot
		var path = slot.asset.local_path
		if path is String and path.begins_with("res://") and ResourceLoader.exists(path,"AudioStream"):
			local[slot.id] = load(path)
		else:
			unresolved[slot.id] = true
			local[slot.id] = preload("res://beta/media.gd").sound(slot.id)


func cue(id: String) -> void:
	if not slots.has(id):
		return
	counts[id] = counts.get(id,0)+1
	triggered.emit(id)
	var slot: Dictionary = slots[id]
	if get_child_count()>=8:
		return
	var player := AudioStreamPlayer.new()
	player.stream = local[id]
	player.volume_db = slot.gain_db
	if AudioServer.get_bus_index(slot.bus)>=0:
		player.bus = slot.bus
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


var emitters := {}


func spatial(id: String, point: Vector3) -> void:
	if not slots.has(id):
		return
	counts[id] = counts.get(id,0)+1
	triggered.emit(id)
	var slot: Dictionary = slots[id]
	if not emitters.has(id):
		var source := AudioStreamPlayer3D.new()
		source.volume_db = slot.gain_db
		source.stream = local[id]
		emitters[id] = source
		add_child(source)
	var emitter: AudioStreamPlayer3D = emitters[id]
	emitter.global_position = point
	if emitter.stream:
		emitter.play()
