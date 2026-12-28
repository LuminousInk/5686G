extends "res://tests/mutant_lab/reactive_line.gd"
## Disposable NPC targets. The session owns HP, target membership, collision
## removal and XP. This line owns only the response to Brain.hurt(remaining).

signal health_changed(index: int, hp: int, terminal: bool, tick: int)

class Receiver:
	extends Node

	signal injured(remaining: int)

	var layer: int
	# Keep the neutral multiplier in sessions that support exposed weaknesses.
	var open := 1.0
	var heavy := false
	var waiting := false
	var queued_heavy := false
	var stopped := false

	func hurt(remaining: int) -> void:
		injured.emit(remaining)


var receivers: Array[Receiver] = []
var notices: Array[Dictionary] = []


func _spawn() -> void:
	super._spawn()
	for i in shooters.size():
		var sink := Receiver.new()
		sink.name = "Brain"
		sink.layer = shooters[i].collision_layer
		shooters[i].add_child(sink)
		sink.injured.connect(_injured.bind(i))
		receivers.append(sink)


func _attached(i: int) -> bool:
	return is_instance_valid(shooters[i]) and is_instance_valid(receivers[i]) and \
		shooters[i].get_node_or_null("Brain") == receivers[i]


func reset() -> bool:
	if not is_instance_valid(game) or receivers.size() != shooters.size():
		return false
	for i in receivers.size():
		if not _attached(i):
			return false
	# No player save is loaded into this isolated session. Discard its own
	# previous drill rewards before computing the starting player health.
	game.progress.xp = 0
	game.message = ""
	game.ttl = 0
	if not super.reset():
		return false
	game.targets.clear()
	notices.clear()
	for i in receivers.size():
		var sink := receivers[i]
		sink.open = 1.0
		sink.heavy = false
		sink.waiting = false
		sink.queued_heavy = false
		sink.stopped = false
		var actor := shooters[i]
		if game.car in actor.get_collision_exceptions():
			actor.remove_collision_exception_with(game.car)
		actor.set_meta("enemy", game.opponent.id)
		actor.set_meta("hp", int(game.opponent.max_hp))
		actor.set_meta("state", "idle")
		actor.collision_layer = sink.layer
		game.targets.append(actor)
	return true


func _listed(i: int, index: int) -> bool:
	return super._listed(i, index) and is_instance_valid(receivers[i]) and not receivers[i].stopped


func _stop(i: int) -> void:
	var sink := receivers[i]
	sink.stopped = true
	sink.waiting = false
	pending[i] = -1
	responses[i].clear()
	shooters[i].set_meta("state", "dead")
	guns[i].interrupt(true)


func _react(i: int) -> bool:
	var sink := receivers[i]
	if not sink.waiting or sink.stopped:
		return true
	if not respond(i, sink.queued_heavy):
		return false
	sink.waiting = false
	sink.queued_heavy = false
	shooters[i].set_meta("state", "stagger")
	return true


func _injured(remaining: int, i: int) -> void:
	if not active or not _attached(i) or receivers[i].stopped:
		return
	var actor := shooters[i]
	var hp := maxi(0, remaining)
	if not game.targets.has(actor) or hp != int(actor.get_meta("hp")):
		return
	# The game removes a defeated target after returning from this call.
	# Only publish the event after the session has made that transition.
	notices.append({"index": i, "hp": hp, "tick": clock})
	if hp == 0:
		_stop(i)
		return
	var sink := receivers[i]
	sink.queued_heavy = sink.heavy or sink.waiting or responses[i].current != null
	sink.waiting = true
	if mode in [&"ready", &"arrived"] and game.hp > 0 and game.modal.is_empty():
		if not _react(i):
			_lost(i)


func _publish() -> void:
	if notices.is_empty():
		return
	var batch := notices
	notices = []
	for notice in batch:
		health_changed.emit(notice.index, notice.hp, notice.hp == 0, notice.tick)


# Caller supplies the existing game damage. No multipliers or regional effects.
func receive(index: int, amount: int, strong := false) -> bool:
	if not active or amount <= 0 or index < 0 or index >= receivers.size() or not _attached(index):
		return false
	var target := shooters[index]
	if receivers[index].stopped or not game.targets.has(target) or not target.is_visible_in_tree():
		return false
	if not (target.collision_layer & 1) or int(target.get_meta("hp", 0)) <= 0:
		return false
	if game.hp <= 0 or not game.modal.is_empty() or not responses[index].intact():
		return false
	receivers[index].heavy = strong
	game.hurt(target, amount)
	receivers[index].heavy = false
	_publish()
	return active


func _can_trace() -> bool:
	return super._can_trace() or _moving() or mode == &"aim"


func receive_ray(origin: Vector3, end: Vector3, amount: int, strong := false) -> bool:
	if not surface.ready:
		return false
	var result := trace(origin, end)
	if result.is_empty() or not receive(result.index, amount, strong):
		return false
	_show_contact(result.index, result.impact)
	return true


func _on_arrival() -> bool:
	# A terminal hit can remove the last selected shooter during a stride.
	for i in shooters.size():
		if _chosen(i):
			return super._on_arrival()
	return true


func _advance(i: int) -> bool:
	if receivers[i].stopped:
		if guns[i].gear.rotor:
			guns[i].gear.rotor.step(false)
		return true
	if mode in [&"ready", &"arrived"] and not _react(i):
		return false
	if not super._advance(i):
		return false
	var state := guns[i].state
	if _moving() and _chosen(i):
		state = mode
	shooters[i].set_meta("state", String(state))
	return true


func step(axis := 0.0) -> bool:
	if not active:
		return false
	for i in receivers.size():
		if not _attached(i):
			return _lost(i)
	_publish()
	if not super.step(axis):
		return false
	# The last step of the walk may have queued a synchronized volley.
	if mode == &"arrived" and game.hp > 0 and game.modal.is_empty():
		for i in receivers.size():
			if not _react(i):
				return _lost(i)
	return true


func close() -> void:
	notices.clear()
	receivers.clear()
	super.close()
