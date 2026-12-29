extends RefCounted
## The entire roster requests one source and one display. There is no alternate
## actor path in a row. The caller still has to check the actual garment meshes.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const FORMAT := "mutant-lab-lineup-1"
const MAX_COUNT := 8


static func _reference(file: Variant) -> bool:
	return file is Dictionary and file.size() == 2 and file.get("path") is String and \
			not file.path.is_empty() and Take._digest(file.get("sha256"))


static func _name(value: Variant) -> bool:
	if not value is String or value.length() < 1 or value.length() > 24 or value != value.strip_edges():
		return false
	for c in value:
		if c not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -":
			return false
	return true


static func valid(data: Dictionary, digest: String) -> bool:
	if data.size() != 4 or not data.get("format") is String or data.format != FORMAT or \
			not Take._digest(data.get("source")) or data.source != digest:
		return false
	if not _reference(data.get("display")) or not data.get("wearers") is Array or \
			data.wearers.size() < 2 or data.wearers.size() > MAX_COUNT:
		return false
	var names := {}
	var garments := {}
	var heat := {}
	for row in data.wearers:
		if not row is Dictionary or row.size() != 4 or not _name(row.get("name")) or \
				not _reference(row.get("kit")) or not _reference(row.get("heat")):
			return false
		if not Take._scalar(row.get("phase")) or row.phase < 0 or row.phase >= 1:
			return false
		var label: String = row.name.to_lower()
		if names.has(label) or garments.has(row.kit.sha256) or heat.has(row.heat.sha256):
			return false
		names[label] = true
		garments[row.kit.sha256] = true
		heat[row.heat.sha256] = true
	return true
