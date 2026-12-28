extends RefCounted
## All-or-nothing application of a private equipment list to a pinned lineup.
## No row may select an actor or resolve an unarmed fallback.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Roster = preload("res://tests/mutant_lab/lineup_roster.gd")
const Props = preload("res://tests/mutant_lab/prop_source.gd")
const Held = preload("res://tests/mutant_lab/held.gd")
const Fire = preload("res://tests/mutant_lab/held_fire.gd")
const FORMAT := "mutant-lab-arsenal-1"
var roster := Roster.new()
var stage: Node3D
var items: Array[Held] = []
var patterns := PackedStringArray()
var issue := ""
var reused := 0


static func valid(data: Dictionary) -> bool:
	if data.size() != 3 or not data.get("format") is String or data.format != FORMAT:
		return false
	if not Source._reference(data.get("lineup")) or not data.get("loadouts") is Array or \
			data.loadouts.size() < 2 or data.loadouts.size() > Source.MAX_COUNT:
		return false
	var pins := {}
	for row in data.loadouts:
		if not row is Dictionary or row.size() != 2 or not Source._reference(row.get("ref")) or \
				not row.get("pattern") is String or not Fire.PATTERNS.has(row.pattern):
			return false
		if pins.has(row.ref.sha256):
			return false
		pins[row.ref.sha256] = true
	return true


func _assemble(data: Dictionary) -> bool:
	if not roster.attach(stage, data.lineup.path, data.lineup.sha256):
		issue = roster.issue
		return false
	if roster.members.size() != data.loadouts.size():
		issue = "Equipment count differs from the lineup."
		return false
	var stock := Props.new()
	for i in roster.members.size():
		var member := roster.members[i]
		var row: Dictionary = data.loadouts[i]
		var item := Held.new()
		items.append(item)
		if not item.attach(member, row.ref.path, row.ref.sha256, stock) or not item.sample(0.0, 0.0, 8.0):
			issue = "Check the stance, kit and equipment pins for row %d." % (i + 1)
			return false
		patterns.append(row.pattern)
	reused = stock.reused
	return true


func open(parent: Node3D, path: String, pin: String) -> bool:
	if is_instance_valid(stage) or not parent or not parent.is_inside_tree():
		return false
	var data := Take.read(path, pin)
	if not valid(data):
		issue = "Use the private arsenal file and its SHA-256."
		return false
	stage = Node3D.new()
	stage.hide()
	parent.add_child(stage)
	if not _assemble(data):
		close()
		return false
	stage.show()
	issue = ""
	return true


func close() -> void:
	for item in items:
		item.detach()
	items.clear()
	patterns.clear()
	roster.close()
	if is_instance_valid(stage):
		stage.free()
	stage = null
	reused = 0
