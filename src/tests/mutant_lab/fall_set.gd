extends RefCounted
## A private reaction roster and one complete terminal take for each loadout.

const Fall = preload("res://tests/mutant_lab/fall_player.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Brakes = preload("res://tests/mutant_lab/brake_set.gd")
const FORMAT := "mutant-lab-falls-1"
const BRACED_FORMAT := "mutant-lab-braced-falls-1"
const POST_FORMAT := "mutant-lab-post-falls-1"
var tracks: Array[Fall] = []
var bounds: Array = []
var coated: Array[Held] = []


static func valid(data: Dictionary, outdoor := false) -> bool:
	var count := 4 + int(data.has("stops")) + int(data.has("finishes"))
	if data.size() != count or not data.get("format") is String:
		return false
	var braced: bool = data.format == BRACED_FORMAT
	if braced and (outdoor or not data.has("stops")):
		return false
	if not braced and data.format != (POST_FORMAT if outdoor else FORMAT):
		return false
	if outdoor and count != 4:
		return false
	if data.has("stops") and not Brakes.valid(data.stops):
		return false
	var key := "duel" if outdoor else "reaction"
	if not Source._reference(data.get(key)) or not Take._vector(data.get("bounds"), 4):
		return false
	if not data.get("rows") is Array or data.rows.size() < 2 or data.rows.size() > Source.MAX_COUNT:
		return false
	if data.has("finishes"):
		if not data.finishes is Array or data.finishes.is_empty() or data.finishes.size() > data.rows.size():
			return false
		for ref in data.finishes:
			if not Source._reference(ref):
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


func _finish(items: Array[Held], refs: Array) -> bool:
	var remaining := Held.Finish.PIXELS
	for ref in refs:
		var plan := Take.read(ref.path, ref.sha256)
		var pixels := Held.Finish.cost(plan)
		if not pixels or pixels > remaining:
			return false
		var found := false
		for item in items:
			if item.loadout_pin != plan.loadout:
				continue
			if item.finish or item.rotor:
				return false
			var finish := Held.Finish.new()
			if not finish.attach(item.item, item.emitter, item.loadout_pin, plan):
				return false
			item.finish = finish
			coated.append(item)
			found = true
			remaining -= pixels
			break
		if not found:
			return false
	return true


func mount(items: Array[Held], plan: Dictionary, outdoor := false) -> bool:
	if not tracks.is_empty() or not valid(plan, outdoor) or items.size() != plan.rows.size():
		return false
	var braced: bool = plan.format == BRACED_FORMAT
	var measured := outdoor or braced
	var cache := {}
	for i in items.size():
		var rotating := is_instance_valid(items[i].rotor)
		if braced and not rotating:
			close()
			return false
		var row: Dictionary = plan.rows[i]
		var motion := Fall.new()
		if not motion.attach(items[i], row.path, row.sha256, cache, plan.bounds if measured else []):
			close()
			return false
		tracks.append(motion)
		if motion.parts.whole != (measured and rotating):
			close()
			return false
	if plan.has("finishes") and not _finish(items, plan.finishes):
		close()
		return false
	bounds = plan.bounds.duplicate()
	return true


func close() -> void:
	for item in coated:
		if item.finish:
			item.finish.detach()
			item.finish = null
	coated.clear()
	for motion in tracks:
		motion.detach()
	tracks.clear()
	bounds.clear()
