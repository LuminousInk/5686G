class_name Departure
extends Node

# The canonical No. 6 reactor stays in the roundhouse.
# This Act One branch transfers the existing sealed tanker off-screen;
# no new vehicle, route physics, or reactor movement is implied.
signal gone
var game


static func begin(session) -> Departure:
	var scene := Departure.new()
	scene.game = session
	session.add_child(scene)
	scene.handoff.call_deferred()
	return scene


func handoff() -> void:
	name = "Departure"
	# Story ending_sent is already set. The fixture may have refreshed
	# and disappeared before this deferred call, which is also valid.
	if game.fixtures:
		var tanker: StaticBody3D = game.fixtures.release("fev_tanker")
		if is_instance_valid(tanker):
			tanker.queue_free()
	if game.score:
		game.score.bank.play("train.horn_far")
	gone.emit()
	queue_free()
