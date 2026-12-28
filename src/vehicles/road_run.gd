class_name RoadRun
extends Node3D
signal done(time: float)
signal failed
static func begin(game, _points: Array, _limit: float) -> RoadRun:
	var it := RoadRun.new()
	game.add_child(it)
	it.finish.call_deferred()
	return it
func finish() -> void: done.emit(50.0)
func end() -> void: queue_free()
