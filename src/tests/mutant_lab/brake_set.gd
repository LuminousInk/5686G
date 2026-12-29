extends RefCounted
## Pair both optional stop sets with the same two tracks used by the line.

const Bank = preload("res://tests/mutant_lab/brake_bank.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Stride = preload("res://tests/mutant_lab/stride.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")

var patrol: Array[Bank] = []
var rush: Array[Bank] = []
var ready := false


static func valid(value: Variant) -> bool:
	return value is Dictionary and value.size() == 2 and Source._reference(value.get("patrol")) \
			and Source._reference(value.get("rush")) and value.patrol.sha256 != value.rush.sha256


func _load(target: Array[Bank], strides: Array[Stride], pin: String, ref: Dictionary) -> bool:
	var data := Take.read(ref.path, ref.sha256)
	for stride in strides:
		var bank := Bank.new()
		if not bank.attach(stride, pin, data):
			return false
		target.append(bank)
	return true


func mount(course: Dictionary, walks: Array[Stride], runs: Array[Stride], refs: Dictionary) -> bool:
	if ready or not valid(refs) or not walks.size() or walks.size() != runs.size():
		return false
	if not _load(patrol, walks, course.patrol.track.sha256, refs.patrol) or \
			not _load(rush, runs, course.rush.track.sha256, refs.rush):
		close()
		return false
	ready = true
	return true


func intact(i: int) -> bool:
	return not ready or (patrol[i].intact() and rush[i].intact())


func close() -> void:
	ready = false
	for group in [patrol, rush]:
		for bank in group:
			bank.detach()
		group.clear()
