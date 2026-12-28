extends "res://tests/mutant_lab/approach.gd"
## An equipped response can cancel a pending or active attack. Only stationary
## actors use planted actions. The caller owns hit detection and damage.

const Response = preload("res://tests/mutant_lab/armed_reaction.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const FORMAT := "mutant-lab-reactions-1"
const FIELDS := ["format", "course", "stance", "flinch", "stagger"]

signal reacted(index: int, strong: bool, tick: int)

var responses: Array[Response] = []


static func valid(data: Dictionary) -> bool:
	if data.size() != FIELDS.size() or not data.has_all(FIELDS) or not data.format is String or data.format != FORMAT:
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


func step(axis := 0.0) -> bool:
	if not active:
		return false
	for i in responses.size():
		if not responses[i].intact():
			return _lost(i)
	return super.step(axis)


func close() -> void:
	for response in responses:
		response.detach()
	responses.clear()
	super.close()
