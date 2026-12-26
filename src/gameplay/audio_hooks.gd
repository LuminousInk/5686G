extends Node

signal triggered(id: String)
var slots := {}
var unresolved := {}
var counts := {}


func _ready() -> void:
	for slot in get_parent().data("audio/sfx_manifest").assets:
		slots[slot.id] = slot


func cue(id: String) -> void:
	if not slots.has(id):
		return
	counts[id] = counts.get(id,0)+1
	triggered.emit(id)
	var slot: Dictionary = slots[id]
	var path = slot.asset.local_path
	if not path is String or not path.begins_with("res://") or not ResourceLoader.exists(path,"AudioStream"):
		unresolved[id] = true
		return
	if get_child_count()>=8:
		return
	var player := AudioStreamPlayer.new()
	player.stream = load(path)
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
	var path = slot.asset.local_path
	if not emitters.has(id):
		var source := SpatialAudio3D.new()
		source.volume_db = slot.gain_db
		if path is String and path.begins_with("res://") and ResourceLoader.exists(path,"AudioStream"):
			source.stream = load(path)
		else:
			unresolved[id] = true
			source.reverb_enabled = false
			source.process_mode = Node.PROCESS_MODE_DISABLED
		emitters[id] = source
		add_child(source)
	var emitter: SpatialAudio3D = emitters[id]
	emitter.global_position = point
	if emitter.stream:
		emitter.do_play()
