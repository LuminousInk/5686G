extends RefCounted
## Reserve a radial lane for the full body and the carried prop. Only a
## level, stationary floor is supported. No shared collider edits.

const Take = preload("res://tests/mutant_lab/take_player.gd")
const Line = preload("res://tests/mutant_lab/lineup_source.gd")
const FORMAT := "mutant-lab-approach-1"
const FIELDS := ["format", "arsenal", "patrol", "rush", "envelope", "radius", "spacing"]
const FLOOR_GAP := 0.02
var query := PhysicsShapeQueryParameters3D.new()
var start := Vector3.ZERO
var axis := Vector3.ZERO
var half_width := 0.0
var length := 0.0
var shooter: CharacterBody3D


static func _route(route: Variant) -> bool:
	if not route is Dictionary or route.size() != 2 or not Line._reference(route.get("track")):
		return false
	if not route.get("footfalls") is Array or route.footfalls.size() < 2:
		return false
	var previous := 0
	for i in route.footfalls.size():
		var cue: Variant = route.footfalls[i]
		if not cue is Dictionary or cue.size() != 2 or not Take._integer(cue.get("tick"), 4801):
			return false
		if cue.tick <= previous or not cue.get("foot") is String or cue.foot != ("l" if i % 2 == 0 else "r"):
			return false
		previous = int(cue.tick)
	return true


static func valid(data: Dictionary) -> bool:
	if data.size() != FIELDS.size() or not data.has_all(FIELDS) or not data.format is String or data.format != FORMAT:
		return false
	if not Line._reference(data.arsenal) or not _route(data.patrol) or not _route(data.rush):
		return false
	if not Take._vector(data.envelope, 4) or not Take._scalar(data.radius) or not Take._scalar(data.spacing):
		return false
	for value in data.envelope:
		if value <= FLOOR_GAP or value > 10.0:
			return false
	return data.radius > 0 and data.radius <= 15.0 and data.spacing > 0 and data.spacing < PI


static func separate(data: Dictionary, count: int, travel: float) -> bool:
	# Every swept box, including the outermost front corner, must stay on
	# its own side of the bisector between adjacent radial paths.
	if count < 2 or (count - 1) * data.spacing >= PI:
		return false
	var nearest := float(data.radius) - travel - float(data.envelope[3])
	return nearest > 0 and nearest * tan(0.5 * data.spacing) > float(data.envelope[0])


static func station(data: Dictionary, centre: Vector3, i: int, count: int) -> Vector3:
	var turn := (i - (count - 1) * 0.5) * float(data.spacing)
	return centre - Vector3(-sin(turn), 0, cos(turn)) * float(data.radius)


func prepare(actor: CharacterBody3D, aim: Vector3, travel: float, bounds: Array) -> bool:
	shooter = actor
	start = actor.global_position
	axis = aim.normalized()
	if not axis.is_finite() or absf(axis.y) > 0.0001 or not axis.is_normalized():
		return false
	length = travel
	half_width = bounds[0]
	var high := float(bounds[1])
	var back := float(bounds[2])
	var front := length + float(bounds[3])
	var box := BoxShape3D.new()
	box.size = Vector3(half_width * 2.0, high - FLOOR_GAP, back + front)
	query.shape = box
	query.exclude = [shooter.get_rid()]
	var origin := start + axis * ((front - back) * 0.5) + Vector3.UP * ((high + FLOOR_GAP) * 0.5)
	query.transform = Transform3D(Basis.looking_at(-axis), origin)
	return true


func clear_path() -> bool:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree():
		return false
	return shooter.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func level() -> bool:
	if not is_instance_valid(shooter) or not shooter.is_inside_tree():
		return false
	var space := shooter.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.exclude = query.exclude
	for lateral in [-0.5, 0.0, 0.5]:
		var offset := query.transform.basis.x * half_width * float(lateral)
		for forward in [0.0, length * 0.5, length]:
			var at := start + offset + axis * float(forward)
			ray.from = at + Vector3.UP * 0.15
			ray.to = at - Vector3.UP * 0.15
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y < 0.999:
				return false
			if absf(hit.position.y - start.y) > 0.002:
				return false
	return true
