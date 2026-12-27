class_name YardMoves
extends RefCounted

# Opens the ground around the turntable: parked cars go out along their tracks, containers off the plots.
# Runs before the yard is mapped for walking. Without the freight models the baked yard stays as it was.
const PAINT := ["Oxide","Turquoise","Canary","Ivory","Steel"]


static func ready() -> bool:
	return ResourceLoader.exists("res://archive/freight/container_oxide.gltf","PackedScene") and ResourceLoader.exists("res://archive/freight/boxcar_oxide.gltf","PackedScene")


static func cars(plan: Dictionary) -> Array:
	return YardSet.CARS.filter(func(car):
		return not plan.yard.cars_gone.any(func(gone): return absf(car[1]-gone[0])<.01 and absf(car[2]-gone[1])<.01)).map(func(car):
		for move in plan.yard.cars_moved:
			if absf(car[1]-move[0])<.01 and absf(car[2]-move[1])<.01:
				return [car[0],move[2],move[3],move[4]]
		return car)


# Rows shaped like container stacks, so brush keeps off the plots too.
static func keep_clear(plan: Dictionary) -> Array:
	var rows := []
	for plot in plan.plots:
		if plot.size=="wall":
			for frame in PlotWall.frames(plot):
				for x in [-2.0,2.0]:
					for z in [-1.4,1.4]:
						var spot: Vector3 = frame*Vector3(x,0,z)
						rows.append([spot.x,spot.z,absf(frame.basis.z.x)>.7])
			continue
		for x in ([-3.5,3.5] if plot.size!="small" else [0]):
			for z in ([-3.0,0,3.0] if plot.size!="small" else [0]):
				var at := Vector2(x,z).rotated(-deg_to_rad(plot.yaw))
				rows.append([plot.position[0]+at.x,plot.position[1]+at.y,absf(plot.yaw)==90])
	for point in plan.yard.track:
		rows.append([point[0],point[1],false])
	return rows


static func apply(game, plan: Dictionary) -> void:
	if not ready():
		return
	var baked: Array = game.cover_stacks.duplicate(true)
	for move in plan.yard.stacks_moved:
		for row in game.cover_stacks:
			if absf(row[0]-move[0])<.01 and absf(row[1]-move[1])<.01:
				row[0] = move[2]
				row[1] = move[3]
	for gone in plan.yard.stacks_gone:
		for row in game.cover_stacks.duplicate():
			if absf(row[0]-gone[0])<.01 and absf(row[1]-gone[1])<.01:
				game.cover_stacks.erase(row)
	var zone: Node3D = game.get_parent()
	var stock: CollisionShape3D = zone.get_node("RollingStock/Collider")
	stock.shape = null
	stock.disabled = true
	for car in cars(plan):
		box(zone.get_node("RollingStock"),Vector3(car[1],1.88,car[2]),Vector3(6.8,3.5,2.4),-car[3])
	# Keep the baked fittings, less the containers painted on the same mesh and the posts and rods they left.
	var fittings: Node3D = zone.get_node("Services")
	var view: MeshInstance3D = fittings.get_node("Mesh")
	var swept := ArrayMesh.new()
	var faces := PackedVector3Array()
	for i in view.mesh.get_surface_count():
		var paint: bool = view.mesh.surface_get_material(i).resource_name in PAINT
		var data := view.mesh.surface_get_arrays(i)
		var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		if not paint:
			var kept := PackedInt32Array()
			var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for n in range(0,order.size(),3):
				var middle := (spots[order[n]]+spots[order[n+1]]+spots[order[n+2]])/3
				if baked.any(func(row): return under(row,middle)):
					continue
				for k in 3:
					kept.append(order[n+k])
					faces.append(spots[order[n+k]])
			# A surface keeps its place in the list even when nothing is left of it.
			data[Mesh.ARRAY_INDEX] = kept if kept else PackedInt32Array([0,0,0])
		swept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		swept.surface_set_material(i,view.mesh.surface_get_material(i))
	swept.lightmap_size_hint = view.mesh.lightmap_size_hint
	view.mesh = swept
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


# Whether a point of the baked yard belongs to the container stack that stood there.
static func under(row: Array, at: Vector3) -> bool:
	var half := Vector2(1.35,3.15) if row[2] else Vector2(3.15,1.35)
	return at.y<2.6*row[3]+.15 and absf(at.x-row[0])<half.x and absf(at.z-row[1])<half.y
