class_name YardMoves
extends RefCounted

# Opens the ground around the turntable: parked cars go out along their tracks, containers off the plots.
# Runs before the yard is mapped for walking. Without the freight models the baked yard stays as it was.
const PAINT := ["Oxide","Turquoise","Canary","Ivory","Steel"]


static func ready() -> bool:
	return ResourceLoader.exists("res://archive/freight/container_oxide.gltf","PackedScene") and ResourceLoader.exists("res://archive/freight/boxcar_oxide.gltf","PackedScene")


static func cars(plan: Dictionary) -> Array:
	return YardSet.CARS.map(func(car):
		for move in plan.yard.cars_moved:
			if absf(car[1]-move[0])<.01 and absf(car[2]-move[1])<.01:
				return [car[0],move[2],move[3],move[4]]
		return car)


# Rows shaped like container stacks, so brush keeps off the plots too.
static func keep_clear(plan: Dictionary) -> Array:
	var rows := []
	for plot in plan.plots:
		for x in ([-3.5,3.5] if plot.size=="large" else [0]):
			for z in ([-3.0,0,3.0] if plot.size=="large" else [0]):
				var at := Vector2(x,z).rotated(-deg_to_rad(plot.yaw))
				rows.append([plot.position[0]+at.x,plot.position[1]+at.y,absf(plot.yaw)==90])
	return rows


static func apply(game, plan: Dictionary) -> void:
	if not ready():
		return
	for move in plan.yard.stacks_moved:
		for row in game.cover_stacks:
			if absf(row[0]-move[0])<.01 and absf(row[1]-move[1])<.01:
				row[0] = move[2]
				row[1] = move[3]
	var zone: Node3D = game.get_parent()
	var stock: CollisionShape3D = zone.get_node("RollingStock/Collider")
	stock.shape = null
	stock.disabled = true
	for car in cars(plan):
		box(zone.get_node("RollingStock"),Vector3(car[1],1.88,car[2]),Vector3(6.8,3.5,2.4),-car[3])
	# Keep the baked fittings, less the containers painted on the same mesh.
	var fittings: Node3D = zone.get_node("Services")
	var mesh: Mesh = fittings.get_node("Mesh").mesh
	var faces := PackedVector3Array()
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name in PAINT:
			continue
		var data := mesh.surface_get_arrays(i)
		for index in data[Mesh.ARRAY_INDEX]:
			faces.append(data[Mesh.ARRAY_VERTEX][index])
	var solid := ConcavePolygonShape3D.new()
	solid.set_faces(faces)
	fittings.get_node("Collider").shape = solid
	for row in game.cover_stacks:
		var high: float = 2.58*row[3]
		box(fittings,Vector3(row[0],high*.5,row[1]),Vector3(6.06,high,2.4),90.0 if row[2] else 0.0)


static func box(body: Node3D, at: Vector3, size: Vector3, turn: float) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	shape.rotation_degrees.y = turn
	body.add_child(shape)
