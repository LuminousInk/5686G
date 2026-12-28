extends RefCounted

# Optional owner collection. Without it retain the complete original town.
const Stock = preload("res://world/south/stock.gd")
const OPEN := ["board","sign","shed","wire","panel","rig","coupe","lab"]
static var shapes := {}
var town: Node3D
var replacements := {}
var sites := {}


func prepare(target, plan: Dictionary) -> void:
	if not Stock.mount():
		return
	town = target
	for id: String in plan.worksites:
		var rows: Array = plan.worksites[id]
		if not rows.all(func(r): return not Stock.read(r[0]).is_empty()):
			push_warning("Incomplete Drive collection for "+id)
			continue
		sites[id] = rows
		for row: Array in rows:
			if row.size()==8:
				replacements[Vector2(row[7][0],row[7][1])] = true
	if not sites.is_empty():
		target.get_tree().physics_frame.connect(publish)


func retain(row: Array) -> bool:
	return not replacements.has(Vector2(row[0],row[1]))


func publish() -> void:
	# At the depot, streaming is asleep. Survey once Jolt has published
	# the Temple tile, including on a save loaded in another district.
	if not is_instance_valid(town) or not town.game.corridor.active:
		return
	var probe := Vector3(99,0,68)
	if not town.game.ray(probe+Vector3.UP,probe-Vector3.UP,[]):
		return
	town.get_tree().physics_frame.disconnect(publish)
	for id: String in sites:
		var group := StaticBody3D.new()
		group.name = id
		var stock := Stock.new()
		var heights := {}
		for row: Array in sites[id]:
			place(group,stock,heights,row)
		stock.publish(group)
		town.add_child(group)


func place(group: StaticBody3D, stock, heights: Dictionary, row: Array) -> void:
	var key: String = row[0]
	var role: String = row[1]
	var here := Vector3(row[2],0,row[3])
	var footing = row[6] if row.size()>6 else 0.
	var normal := Vector3.UP
	if footing is String:
		var surface: Plane = heights[footing]
		normal = surface.normal
		here.y = (surface.d-normal.dot(here))/normal.y
	else:
		# Cast onto the actual grade, including the 14 cm kerb. Props in
		# this site are still outside the scene tree during the survey.
		var p := town.to_global(here)
		var session = town.game
		var skip := [session.player.get_rid(),session.car.get_rid()]
		var hit: Dictionary = session.ray(p+Vector3.UP*1.24,p-Vector3.UP*3.,skip)
		# Never stand a pump on a passing actor or a loose physics body.
		while hit and (hit.collider is CharacterBody3D or hit.collider is RigidBody3D):
			skip.append(hit.rid)
			hit = session.ray(p+Vector3.UP*1.24,p-Vector3.UP*3.,skip)
		if hit.is_empty():
			push_error("No Temple support at "+role)
			return
		here.y = town.to_local(hit.position).y+footing
		if hit.normal.y>.96:
			normal = hit.normal
	var span: float = row[5]
	var reach := clampf(span*54.,46.,280.)
	# The pharmacy bench has many small glass and metal surfaces.
	if key=="lab":
		reach = 53.
	var dims: Vector3 = stock.place(key,role,here,span,row[4],reach,normal)
	heights[role] = Plane(normal,here+normal*dims.y)
	if dims.y<=0 or span<.51:
		return
	# Use the actual open steelwork and curved walls. Closed items
	# share one convex hull per component and uniform scale.
	var pose: Transform3D = stock.batches[key].poses.back()
	var shape_key := [key,span]
	if not shapes.has(shape_key):
		shapes[shape_key] = collision(key,pose.basis.get_scale().x)
	var collider := CollisionShape3D.new()
	collider.shape = shapes[shape_key]
	collider.transform = pose.orthonormalized()
	collider.name = role
	group.add_child(collider)


static func collision(key: String, ratio: float) -> Shape3D:
	var points := PackedVector3Array()
	for piece: Array in Stock.read(key).parts:
		var xf: Transform3D = piece[1]
		var mesh: Mesh = piece[0]
		if key in OPEN:
			points.append_array(xf*mesh.get_faces())
		else:
			for i in mesh.get_surface_count():
				var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				points.append_array(xf*vertices)
	points = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*ratio),Vector3.ZERO)*points
	if key in OPEN:
		var shell := ConcavePolygonShape3D.new()
		shell.backface_collision = true
		shell.set_faces(points)
		return shell
	var body := ConvexPolygonShape3D.new()
	body.points = points
	return body
