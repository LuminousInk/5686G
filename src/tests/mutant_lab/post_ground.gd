extends RefCounted
## Check the entire measured fall and prop reservation before introducing
## any live target. The host keeps ownership of paths, props and surfaces.

const Area = preload("res://tests/mutant_lab/landing_area.gd")
const Layout = preload("res://tests/mutant_lab/post_layout.gd")
const CAST_MARGIN := 2.0
const ACROSS := 7
const ALONG := 15
var areas: Array[Area] = []
var probes := 0
var issue := ""


static func clear_routes(area: Area, routes: Array) -> bool:
	# Test each complete route segment in box space. Point probes alone
	# would miss a diagonal crossing between adjacent samples.
	var inverse := area.query.transform.affine_inverse()
	var size: Vector3 = area.query.shape.size + Vector3(CAST_MARGIN * 2.0, 0.0, CAST_MARGIN * 2.0)
	var box := AABB(-size * 0.5, size)
	for path in routes:
		var previous := Vector3.ZERO
		for j in path.size():
			var p: Vector3 = inverse * Layout._xz(path[j])
			p.y = 0.0
			if box.has_point(p) or (j > 0 and box.intersects_segment(previous, p) != null):
				return false
			previous = p
	return true


func supported(layout: Layout, i: int, area: Area) -> bool:
	var shape := area.query.shape as BoxShape3D
	var y := layout.roots[i].y
	var world = layout.game.corridor
	for j in ACROSS:
		for k in ALONG:
			var x := shape.size.x * (float(j) / (ACROSS - 1) - 0.5)
			var z := shape.size.z * (float(k) / (ALONG - 1) - 0.5)
			var point := area.query.transform * Vector3(x, 0, z)
			point.y = y
			for road in world.roads:
				if road.nearby(point - world.position, CAST_MARGIN):
					return false
			var hit := layout.floor_hit(point, area.query.exclude)
			if hit.is_empty() or hit.collider != layout.floors[i] or absf(hit.position.y - y) > Layout.TOLERANCE:
				return false
			probes += 1
	return true


func reserve(layout: Layout, i: int, body: CharacterBody3D, bounds: Array) -> bool:
	var area := Area.new()
	if i != areas.size() or i >= layout.entries.size() or not body or not body.is_inside_tree():
		return false
	issue = "Check equipment position and collision clearance."
	if body.global_position.distance_to(layout.roots[i]) > Layout.TOLERANCE:
		return false
	if not area.prepare(body, layout.axes[i], 0.0, bounds) or not area.clear_path():
		return false
	for prior in areas:
		if not area.disjoint(prior):
			issue = "Overlapping landing areas."
			return false
	issue = "A protected route crosses the landing area."
	if not clear_routes(area, layout.routes):
		return false
	issue = "Check sky, road and ground over the full reservation."
	if not supported(layout, i, area):
		return false
	areas.append(area)
	issue = ""
	return true
