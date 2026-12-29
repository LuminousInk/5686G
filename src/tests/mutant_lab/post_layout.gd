extends RefCounted
## Bind private equipment to existing outdoor anchors in a disposable session.
## Offsets and directions are on the horizontal world axes, in metres. No
## object, prop or terrain is placed or modified by reading this file.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Lineup = preload("res://tests/mutant_lab/lineup_source.gd")
const Source = preload("res://content_path.gd")
const Session = preload("res://gameplay/session.gd")
const FORMAT := "mutant-lab-outposts-1"
const FIELDS := ["format", "sector", "zone_sha256", "encounter", "posts", "routes"]
const POST := ["anchor", "role", "loadout", "offset", "facing", "range"]
const SKY := 48.0
const TOLERANCE := 0.002
const CHEST := Vector3(0, 1.2, 0)
const VIEW := Vector3(0, 1.65, 0)

var sector: Node3D
var sector_id := ""
var game: Session
var anchors: Array[Node3D] = []
var owners: Array[Node3D] = []
var rest: Array[Transform3D] = []
var roots: Array[Vector3] = []
var axes: Array[Vector3] = []
var marks: Array[Vector3] = []
var floors: Array[Node3D] = []
var entries: Array = []
var routes: Array = []
var reason := ""


static func _id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 96:
		return false
	for c in value:
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			return false
	return true


static func _xz(v: Array) -> Vector3:
	return Vector3(v[0], 0.0, v[1])


static func valid_routes(paths: Variant) -> bool:
	if not paths is Array or paths.is_empty() or paths.size() > 32:
		return false
	for route in paths:
		if not route is Array or route.size() < 2 or route.size() > 128:
			return false
		for i in route.size():
			if not Take._vector(route[i], 2) or _xz(route[i]).length() > 100000.0:
				return false
			if i > 0 and _xz(route[i]) == _xz(route[i - 1]):
				return false
	return true


static func same_routes(pinned: Array, live: Array) -> bool:
	# JSON decodes coordinates as floats. GDScript host routes can use
	# integers at the same positions, which makes nested Array equality
	# fail. Compare each number exactly before converting to Vector3.
	if pinned.size() != live.size() or not valid_routes(pinned):
		return false
	for i in pinned.size():
		if not live[i] is Array or pinned[i].size() != live[i].size():
			return false
		for j in pinned[i].size():
			if not Take._vector(live[i][j], 2):
				return false
			for axis in 2:
				if pinned[i][j][axis] != live[i][j][axis]:
					return false
	return true


static func valid(plan: Dictionary) -> bool:
	if plan.size() != FIELDS.size() or not plan.has_all(FIELDS) or not plan.format is String or plan.format != FORMAT:
		return false
	if not _id(plan.sector) or not Take._digest(plan.zone_sha256) or not Lineup._reference(plan.encounter):
		return false
	if not plan.posts is Array or plan.posts.size() < 2 or plan.posts.size() > Lineup.MAX_COUNT:
		return false
	var labels := {}
	var admitted := {}
	for row in plan.posts:
		if not row is Dictionary or row.size() != POST.size() or not row.has_all(POST):
			return false
		if not _id(row.anchor) or not Lineup._name(row.role) or labels.has(row.role.to_lower()):
			return false
		if not Take._digest(row.loadout) or admitted.has(row.loadout.to_lower()):
			return false
		if not Take._vector(row.offset, 2) or not Take._vector(row.facing, 2) or not Take._scalar(row.range):
			return false
		if _xz(row.offset).length() > 24 or row.range < 4.0 or row.range > 15.0:
			return false
		var direction := _xz(row.facing)
		if not direction.is_finite() or not direction.normalized().is_normalized():
			return false
		labels[row.role.to_lower()] = true
		admitted[row.loadout.to_lower()] = true
	return valid_routes(plan.routes)


func _fail(message: String) -> bool:
	reason = message
	return false


func _collect(parents: Array) -> Dictionary:
	var index := {}
	for parent in parents:
		if not is_instance_valid(parent) or not parent is Node3D or not parent.is_inside_tree():
			return {}
		if parent.get_world_3d() != game.get_world_3d():
			return {}
		for child in parent.get_children():
			if not child is Node3D or not child.has_meta("instance_id"):
				continue
			var id: Variant = child.get_meta("instance_id")
			if not id is String or index.has(id):
				return {}
			index[id] = child
	return index


func floor_hit(point: Vector3, exclude: Array) -> Dictionary:
	# A short ray and a free capsule can both pass inside a one-sided
	# cliff. The first surface from above has to be the actual floor.
	var hit := game.ray(point + Vector3.UP * SKY, point - Vector3.UP, exclude)
	if hit.is_empty() or not hit.position.is_finite() or not hit.normal.is_finite() or hit.normal.y < 0.999:
		return {}
	if absf(hit.position.y - point.y) > 0.5:
		return {}
	var terrain = game.corridor.terrain
	if hit.collider == terrain:
		var y: float = terrain.data.get_height(point)
		if not is_finite(y) or absf(y - hit.position.y) > TOLERANCE:
			return {}
	elif not hit.collider is StaticBody3D or hit.collider != game.get_parent().get_node_or_null("DepotYard"):
		return {}
	return hit


func _locate(node: Node3D, row: Dictionary) -> bool:
	# A salvage pickup can disappear on approach, before any encounter.
	if node.has_meta("resource_id") or node.has_meta("pickup") or node.has_meta("piece"):
		return _fail("Posts require a permanent anchor.")
	var position := node.global_position + _xz(row.offset)
	var hit := floor_hit(position, [])
	if hit.is_empty():
		return _fail("Outdoor floor unavailable or covered.")
	var axis := _xz(row.facing).normalized()
	var eye := floor_hit(hit.position + axis * float(row.range), [])
	if eye.is_empty():
		return _fail("Observation point lacks exposed level ground.")
	var start: Vector3 = hit.position + CHEST
	var end: Vector3 = eye.position + VIEW
	if not game.ray(start, end, []).is_empty() or not game.ray(end, start, []).is_empty():
		return _fail("The sightline is obstructed.")
	anchors.append(node)
	owners.append(node.get_parent())
	rest.append(node.global_transform)
	roots.append(hit.position)
	marks.append(eye.position)
	axes.append(axis)
	floors.append(hit.collider)
	return true


func bind(session: Session, plan: Dictionary, extra_roots: Array) -> bool:
	if game or not valid(plan) or not is_instance_valid(session) or not session.is_inside_tree():
		return _fail("Check the post plan and session.")
	if FileAccess.get_sha256(Source.file("zones/" + plan.sector + ".json")) != plan.zone_sha256:
		return _fail("The approved sector changed.")
	game = session
	var world = session.corridor
	if not is_instance_valid(world) or not world.active or world.sectors.building.has(plan.sector):
		return _fail("World or sector not ready.")
	sector_id = plan.sector
	sector = world.sectors.loaded.get(sector_id)
	if not is_instance_valid(sector) or not is_instance_valid(world.terrain):
		return _fail("The approved sector is absent.")
	var index := _collect([sector] + extra_roots)
	for row in plan.posts:
		if not index.has(row.anchor):
			return _fail("Missing or ambiguous author anchor.")
		if not _locate(index[row.anchor], row):
			return false
	entries = plan.posts.duplicate(true)
	routes = plan.routes.duplicate(true)
	return current()


func current() -> bool:
	if not is_instance_valid(game) or not is_instance_valid(sector) or not sector.is_inside_tree():
		return false
	if not is_instance_valid(game.corridor) or not game.corridor.active or sector.is_queued_for_deletion():
		return false
	var sectors = game.corridor.sectors
	if sectors.loaded.get(sector_id) != sector or sectors.building.has(sector_id):
		return false
	if entries.is_empty() or entries.size() != anchors.size():
		return false
	for i in anchors.size():
		var node := anchors[i]
		if not is_instance_valid(node) or not node.is_inside_tree() or node.is_queued_for_deletion():
			return false
		if node.get_parent() != owners[i] or owners[i].is_queued_for_deletion():
			return false
		if node.global_transform != rest[i] or node.get_meta("instance_id", "") != entries[i].anchor:
			return false
		if not is_instance_valid(floors[i]) or not floors[i].is_inside_tree() or floors[i].is_queued_for_deletion():
			return false
	return true
