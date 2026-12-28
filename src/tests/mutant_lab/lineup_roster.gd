extends RefCounted
## Transactional roster assembly. A missing outfit or mismatched actor cancels
## the entire lineup before any wearer is shown.

const Wearer = preload("res://tests/mutant_lab/wearer.gd")
const Template = preload("res://tests/mutant_lab/actor_template.gd")
const Assets = preload("res://tests/mutant_lab/heat_assets.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const GAP := 2.34

var members: Array[Wearer] = []
var issue := ""
var selected := 0
var solo := false
var body_triangles := 0
var settings_pin := ""


func _assemble(parent: Node3D, template: Template, data: Dictionary) -> bool:
	var assets := Assets.new()
	var shapes := {}
	if not template.prepare(data.display):
		issue = "Could not verify the source and its detailed surfaces."
		return false
	body_triangles = template.packet.triangles
	for row in data.wearers:
		var wearer := Wearer.new()
		members.append(wearer)
		if not wearer.open(parent, template, assets, row):
			issue = "Check the rig, garment and heat pins for row %d." % members.size()
			return false
		if shapes.has(wearer.shape):
			issue = "Repeated garment geometry at row %d." % members.size()
			return false
		shapes[wearer.shape] = true
	return true


func attach(parent: Node3D, path: String, expected: String) -> bool:
	if not members.is_empty() or not parent or not parent.is_inside_tree():
		return false
	var data := Take.read(path, expected)
	var source := OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower()
	if not Source.valid(data, source):
		issue = "Pass the private lineup file and its verified SHA-256."
		return false
	return _install(parent, data, expected)


func _install(parent: Node3D, data: Dictionary, expected: String) -> bool:
	var template := Template.new()
	var ok := _assemble(parent, template, data)
	template.close()
	if not ok:
		close()
		return false
	issue = ""
	settings_pin = expected
	return arrange(0, false)


func arrange(index: int, isolate: bool) -> bool:
	if index < 0 or index >= members.size():
		return false
	selected = index
	solo = isolate
	for i in members.size():
		var body := members[i].body
		var lane := float(i) - (members.size() - 1) * 0.5
		# Pull the extreme lanes onto wider concrete when comparing eight.
		var stagger := 0.08 - absf(lane) * 0.16 + maxf(0.0, absf(lane) - 3.0) * 2.4
		body.position = Vector3.ZERO if solo else Vector3(lane * GAP, 0.0, stagger)
		body.rotation.y = PI if solo else PI - clampf(lane * 0.16, -0.47, 0.47)
		body.visible = not solo or selected == i
	return true


func sample(clock: float, eye: Vector3) -> bool:
	if members.is_empty() or not eye.is_finite():
		return false
	for wearer in members:
		if wearer.body.visible:
			var distance := eye.distance_to(wearer.body.global_position + Vector3.UP * 1.8)
			if not wearer.sample(clock, distance):
				return false
	return true


func close() -> void:
	for wearer in members:
		wearer.close()
	members.clear()
	body_triangles = 0
	settings_pin = ""
	selected = 0
	solo = false
