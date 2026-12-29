extends "res://tests/mutant_lab/approach.gd"
## An equipped response can cancel a pending or active attack. Only stationary
## actors use planted actions. The caller owns hit detection and damage.

const Response = preload("res://tests/mutant_lab/armed_reaction.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Surface = preload("res://tests/mutant_lab/equipped_surface.gd")
const FORMAT := "mutant-lab-reactions-1"
const FIELDS := ["format", "course", "stance", "flinch", "stagger"]

signal reacted(index: int, strong: bool, tick: int)
signal contacted(index: int, at: Vector3, normal: Vector3, category: StringName, metal: bool)

var responses: Array[Response] = []
var surface := Surface.new()


static func valid(data: Dictionary) -> bool:
	if data.size() != FIELDS.size() + int(data.has("plates")) or not data.has_all(FIELDS):
		return false
	if not data.format is String or data.format != FORMAT:
		return false
	if data.has("plates") and not Source._reference(data.plates):
		return false
	if not Take._digest(data.stance) or not Source._reference(data.course):
		return false
	if not Source._reference(data.flinch) or not Source._reference(data.stagger):
		return false
	return data.flinch.sha256 != data.stagger.sha256 and data.stance not in [
		data.flinch.sha256, data.stagger.sha256]


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage):
		return false
	var data := Take.read(path, pin)
	if not valid(data):
		issue = "Check the private reaction inputs and digest."
		return false
	if not super.open(parent, data.course.path, data.course.sha256):
		return false
	for gear in arsenal.items:
		var response := Response.new()
		if not response.attach(gear, data):
			issue = "Check the two equipped reactions against the approved stance."
			close()
			return false
		responses.append(response)
	if data.has("plates") and not surface.open(arsenal.items, Take.read(data.plates.path, data.plates.sha256)):
		issue = "Check the pinned garment tags against the current cast."
		close()
		return false
	if not reset():
		issue = "Cannot reset the equipped responses."
		close()
		return false
	return true


func reset() -> bool:
	for response in responses:
		if not response.intact():
			return false
	if not super.reset():
		return false
	# Reset replaces the fire controllers while keeping the mounted clips.
	for i in responses.size():
		responses[i].clear()
		guns[i].reaction = responses[i]
	return true


func respond(index: int, strong: bool) -> bool:
	if not active or index < 0 or index >= responses.size() or mode not in [&"arrived", &"ready"]:
		return false
	if not guns[index].react(strong):
		return false
	pending[index] = -1
	reacted.emit(index, strong, clock)
	return true


func _can_trace() -> bool:
	return mode in [&"ready", &"arrived"]


func accepts_pointer() -> bool:
	return mode in [&"ready", &"arrived"]


# Preserve the project's capsule as the selection gate. In surface mode a
# gap is a miss. A nearer world hit still wins even inside the capsule.
func trace(origin: Vector3, end: Vector3) -> Dictionary:
	if not active or not origin.is_finite() or not end.is_finite() or origin == end:
		return {}
	if not _can_trace() or game.hp <= 0 or not game.modal.is_empty():
		return {}
	var hit := game.ray(origin, end, [player.get_rid()])
	var target := hit.get("collider") as CharacterBody3D
	if not target or not target.is_visible_in_tree():
		return {}
	var index := shooters.find(target)
	if index < 0:
		return {}
	var impact := {}
	if surface.ready:
		impact = surface.contact(index, origin, end)
		if impact.is_empty():
			return {}
		var world := game.ray(origin, end, [player.get_rid(), target.get_rid()])
		if world and origin.distance_squared_to(world.position) <= origin.distance_squared_to(impact.position):
			return {}
	return {"index": index, "impact": impact}


func _show_contact(index: int, impact: Dictionary) -> void:
	if impact:
		if impact.metal:
			pool.burst("metal", impact.position, impact.normal)
		contacted.emit(index, impact.position, impact.normal, impact.surface, impact.metal)


func point(origin: Vector3, end: Vector3, strong: bool) -> bool:
	var result := trace(origin, end)
	if result.is_empty() or not respond(result.index, strong or responses[result.index].current != null):
		return false
	_show_contact(result.index, result.impact)
	return true


func step(axis := 0.0) -> bool:
	if not active:
		return false
	for i in responses.size():
		if not responses[i].intact():
			return _lost(i)
	return super.step(axis)


func close() -> void:
	surface.close()
	for response in responses:
		response.detach()
	responses.clear()
	super.close()
