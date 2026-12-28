extends RefCounted
## Invalid cases mutate in-memory copies only. Load failures must restore the
## parent even when a complete first wearer preceded the failing row.

const Roster = preload("res://tests/mutant_lab/lineup_roster.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const Source = preload("res://tests/mutant_lab/lineup_source.gd")
var rejected := 0


func _malformed(book: Dictionary) -> bool:
	var invalid := {"source": [null, [], "0".repeat(64)], "display": ["", null, []],
			"wearers": [[], [null, null], [book.wearers[0]], [book.wearers[0], book.wearers[0]]],
			"format": [[], 1, "other"], "extra": ["ignored"]}
	for key in invalid:
		for value in invalid[key]:
			var bad := book.duplicate(true)
			bad[key] = value
			if Source.valid(bad, book.source):
				return false
			rejected += 1
	var entries := {"name": [null, " ", "x".repeat(25), "A/B", book.wearers[0].name.to_lower()],
			"kit": [book.wearers[0].kit, 1, {}], "heat": [book.wearers[0].heat, [], null],
			"phase": [-0.1, 1.0, INF, NAN, false, "1"], "source": [book.source]}
	for key in entries:
		for value in entries[key]:
			var bad := book.duplicate(true)
			bad.wearers[1][key] = value
			if Source.valid(bad, book.source):
				return false
			rejected += 1
	for key in ["kit", "heat"]:
		for field in ["path", "sha256"]:
			var bad := book.duplicate(true)
			bad.wearers[0][key][field] = ""
			if Source.valid(bad, book.source):
				return false
			rejected += 1
	return true


func check(parent: Node3D, path: String, pin: String) -> bool:
	var roster := Roster.new()
	var book := Take.read(path, pin)
	if not Source.valid(book, OS.get_environment("MUTANT_LAB_SHA256").strip_edges().to_lower()):
		return false
	if not _malformed(book):
		return false
	var wrong := "0".repeat(64)
	var baseline := parent.get_children()
	if roster.attach(parent, path, wrong) or parent.get_children() != baseline:
		return false
	rejected += 1
	for key in ["display", "kit", "heat", "geometry"]:
		var bad := book.duplicate(true)
		bad.wearers.resize(2)
		match key:
			"display":
				bad.display.sha256 = wrong
			"geometry":
				# Exercise the mesh-level check independently of path filtering.
				bad.wearers[1].kit = bad.wearers[0].kit
				bad.wearers[1].heat = bad.wearers[0].heat
			_:
				bad.wearers[1][key].sha256 = wrong
		if roster._install(parent, bad, pin) or not roster.members.is_empty() or \
				parent.get_children() != baseline or roster.body_triangles or roster.settings_pin:
			roster.close()
			return false
		if key == "geometry" and not roster.issue.begins_with("Repeated garment"):
			return false
		rejected += 1
	return true
