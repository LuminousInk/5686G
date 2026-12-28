extends RefCounted
## A private reaction roster and one complete terminal take for each loadout.

const Fall = preload("res://tests/mutant_lab/fall_player.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Brakes = preload("res://tests/mutant_lab/brake_set.gd")
const FORMAT := "mutant-lab-falls-1"
var tracks: Array[Fall] = []
var bounds: Array = []


static func valid(data: Dictionary) -> bool:
	if data.size() != 4 + int(data.has("stops")) or not data.get("format") is String or data.format != FORMAT:
		return false
	if data.has("stops") and not Brakes.valid(data.stops):
		return false
	if not Source._reference(data.get("reaction")) or not Take._vector(data.get("bounds"), 4):
		return false
	if not data.get("rows") is Array or data.rows.size() < 2 or data.rows.size() > Source.MAX_COUNT:
		return false
	for v in data.bounds:
		if v <= 0.02 or v > 10.0:
			return false
	var pins := {}
	for ref in data.rows:
		if not Source._reference(ref) or pins.has(ref.sha256):
			return false
		pins[ref.sha256] = true
	return true


func mount(items: Array[Held], plan: Dictionary) -> bool:
	if not tracks.is_empty() or not valid(plan) or items.size() != plan.rows.size():
		return false
	var cache := {}
	for i in items.size():
		var row: Dictionary = plan.rows[i]
		var motion := Fall.new()
		if not motion.attach(items[i], row.path, row.sha256, cache):
			close()
			return false
		tracks.append(motion)
	bounds = plan.bounds.duplicate()
	return true


func close() -> void:
	for motion in tracks:
		motion.detach()
	tracks.clear()
	bounds.clear()
