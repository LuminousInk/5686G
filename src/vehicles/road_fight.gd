class_name RoadFight
extends Node3D
signal cleared
static func begin(game, _rows: Array, _at: Vector3) -> RoadFight:
	var it := RoadFight.new()
	game.add_child(it)
	it.finish.call_deferred()
	return it
func finish() -> void: cleared.emit()
func end() -> void: queue_free()
