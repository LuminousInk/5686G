extends RefCounted
## Resolve socket locations using the fitted skin's verified inverse binds.
## The source rig's bone order can be different from either skin's bind order.

const Fitting = preload("res://tests/mutant_lab/fitting.gd")
const Take = preload("res://tests/mutant_lab/take_player.gd")
const FORMAT := "mutant-lab-heat-1"
const MODES := ["flame", "pilot", "cinders"]
const LIMIT := 3
const FIELDS := ["role", "point", "radius", "height", "phase", "kind"]


static func _range(value: Variant, low: float, high: float) -> bool:
	return Take._scalar(value) and value >= low and value <= high


static func _socket(fit: Fitting, row: Variant) -> Dictionary:
	if not row is Dictionary or row.size() != FIELDS.size() or not row.has_all(FIELDS):
		return {}
	if not row.role is String or not fit.bindings.has(row.role):
		return {}
	if not row.kind is String or not row.kind in MODES or not Take._vector(row.point, 3):
		return {}
	if not _range(row.phase, 0.0, 60.0) or not _range(row.radius, 0.01, 0.32):
		return {}
	if not _range(row.height, 0.025, 1.6) or row.height < row.radius:
		return {}
	var center := Vector3(row.point[0], row.point[1], row.point[2])
	if center.length() > 6.0:
		return {}
	var skin := fit.garment.item.skin
	var bone := fit.pair.idle.skin.get_bind_bone(int(fit.bindings[row.role]))
	for slot in skin.get_bind_count():
		if skin.get_bind_bone(slot) != bone:
			continue
		var local := skin.get_bind_pose(slot) * center
		if not local.is_finite():
			return {}
		return {"joint": bone, "socket": local, "radius": float(row.radius),
			"height": float(row.height), "phase": float(row.phase), "kind": row.kind}
	return {}


static func parse(fit: Fitting, data: Dictionary) -> Array[Dictionary]:
	if not fit or not fit.ready or not is_instance_valid(fit.garment.item):
		return []
	if data.size() != 3 or not data.get("format") is String or data.format != FORMAT:
		return []
	if not Take._digest(data.get("kit")) or data.kit != fit.settings_pin:
		return []
	if not data.get("sockets") is Array or data.sockets.is_empty() or data.sockets.size() > LIMIT:
		return []
	var sockets: Array[Dictionary] = []
	for row in data.sockets:
		var socket := _socket(fit, row)
		if socket.is_empty() or socket in sockets:
			return []
		sockets.append(socket)
	return sockets
