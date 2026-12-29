extends "res://tests/mutant_lab/post_duel.gd"
## Finish a disposable outdoor exchange on measured ground. A falling actor
## cannot fire or score. The host session already removed its target.

const Entry = preload("res://tests/mutant_lab/fall_entry.gd")
var entries: Array[Entry] = []

signal landed(index: int, event: StringName, at: Vector3)


func _load(encounter: Dictionary) -> bool:
	var plan := Take.read(encounter.path, encounter.sha256)
	if not Falls.valid(plan, true) or not super._load(plan.duel):
		return false
	if not falls.mount(cast.items, plan, true):
		return false
	for axis in 4:
		reservation[axis] = maxf(reservation[axis], falls.bounds[axis])
	entries.resize(falls.tracks.size())
	return true


func _stop(i: int) -> void:
	var entry := Entry.new()
	if layers[i].engaged:
		# Capture recoil, reload or reaction before interruption clears it.
		entry.start(falls.tracks[i], guns[i])
	else:
		# A terminal hit can arrive during the idle or a queued order.
		entry.track = falls.tracks[i]
		layers[i].recall(0)
	entries[i] = entry
	super._stop(i)


func _cue_fall(i: int, event: StringName, at: Vector3) -> void:
	if sound:
		match event:
			&"release":
				sound.offer(i, "kit.release", "strap", at)
			&"equipment_floor":
				sound.offer(i, "kit.ground", "drop", at)
			&"body_floor":
				sound.offer(i, "body.ground", "fall", at)
	landed.emit(i, event, at)


func _finish(i: int, eye: Camera3D) -> bool:
	var entry := entries[i]
	if not entry or not super._finish(i, eye):
		return false
	if entry.settled:
		return true
	var distance := _distance(i, eye)
	if layers[i].returning:
		return layers[i].retract(ticks * STEP, distance)
	var area := ground.areas[i]
	var verify_floor := entry.since == 0 or entry.waiting
	entry.waiting = not area.clear_path() or (verify_floor and not ground.supported(layout, i, area))
	var prior := entry.tick
	if not entry.advance(ticks * STEP, distance):
		return false
	if prior != entry.tick:
		entry.report(i, prior, pool, _cue_fall)
	return ready


func _perform(i: int, eye: Camera3D) -> bool:
	return falls.tracks[i].intact() and super._perform(i, eye)


func close() -> void:
	entries.clear()
	super.close()
