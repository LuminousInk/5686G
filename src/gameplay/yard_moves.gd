class_name YardMoves
extends RefCounted

# Opens the ground around the turntable: parked cars go out along their tracks, containers off the plots.
# Runs before the yard is mapped for walking. Without the freight models the baked yard stays as it was.
const OwnerYard = preload("res://private_preview/owner_derived_yard.gd")
const PAINT := ["Oxide","Turquoise","Canary","Ivory","Steel"]


static func ready() -> bool:
	if OwnerYard.requested():
		return OwnerYard.ready()
	# Geometry relocation and visual replacement must activate together. A partial
	# local archive must never hide or move the baked yard without matching art.
	for id in ["railcar/railcar_orange","railcar/railcar_blue","tanker_bone","tanker_soot","flatcar","flatcar_load","tankcar_soot","container_oxide","container_teal","container_ochre","container_bone","boxcar_gate"]:
		if not ResourceLoader.exists(YardSet.FREIGHT % id,"PackedScene"):
			return false
	return ResourceLoader.exists("res://archive/temple/temple.gltf","PackedScene")


# Cars parked inside the ring and in the shed: [model, X, Z, heading]. The ring itself belongs to the wall plots.
static func cars(plan: Dictionary) -> Array:
	return plan.yard.stock


static func model(id: String) -> String:
	return "railcar/"+id if id.begins_with("railcar") else id


# How tall a car stands to somebody walking into it. A loaded flat is as good as a wall, an empty one is a stage.
static func stature(id: String) -> float:
	return 1.2 if id.ends_with("flatcar") else 2.35 if id.ends_with("flatcar_load") else 3.6


# Rows shaped like container stacks, so brush keeps off the plots too.
static func keep_clear(plan: Dictionary) -> Array:
	var rows := []
	for plot in plan.plots:
		if plot.size=="wall":
			for frame in PlotWall.frames(plot):
				for x in ([-5.4,-1.8,1.8,5.4] if plot.side=="cars" and plot.get("yard_layout")=="claude_long" else [-2.0,2.0]):
					for z in [-1.4,1.4]:
						var spot: Vector3 = frame*Vector3(x,0,z)
						rows.append([spot.x,spot.z,absf(frame.basis.z.x)>.7])
			continue
		for x in [-3.5,3.5]:
			for z in [-3.0,0,3.0]:
				var at := Vector2(x,z).rotated(-deg_to_rad(plot.yaw))
				rows.append([plot.position[0]+at.x,plot.position[1]+at.y,absf(plot.yaw)==90])
	return rows


# Whether a point lies on a building site, or within `spare` metres of one.
static func on_plot(plan: Dictionary, at: Vector2, spare := 0.0) -> bool:
	for plot in plan.plots:
		if plot.size=="wall":
			continue
		var half := PlotBuild.size_of(plot)*.5
		var here := (at-Vector2(plot.position[0],plot.position[1])).rotated(deg_to_rad(plot.yaw))
		if absf(here.x)<half.x+spare and absf(here.y)<half.z+spare:
			return true
	return false


static func apply(game, plan: Dictionary) -> void:
	if plan.get("yard_layout")!="claude_long" or not ready():
		return
	YardLift.apply(game.get_parent(),plan)
	YardBays.sink(game.get_parent())
	YardRails.lift(game.get_parent(),plan)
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
		box(zone.get_node("RollingStock"),Vector3(car[1],stature(car[0])*.5,car[2]),Vector3(14.06,stature(car[0]),2.4),car[3])
	# Keep the baked fittings, less the containers painted on the same mesh and the posts and rods they left.
	var fittings: Node3D = zone.get_node("Services")
	var view: MeshInstance3D = fittings.get_node("Mesh")
	var swept := ArrayMesh.new()
	var faces := PackedVector3Array()
	for i in view.mesh.get_surface_count():
		var paint: bool = view.mesh.surface_get_material(i).resource_name in PAINT
		var data := view.mesh.surface_get_arrays(i)
		var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		# Sheds and the gantry stand back from the plaza, whole.
		for n in spots.size():
			for shift in plan.yard.shifts:
				if spots[n].x>shift[0] and spots[n].z>shift[1] and spots[n].x<shift[2] and spots[n].z<shift[3] and not paint and not baked.any(func(row): return under(row,spots[n])):
					spots[n] += Vector3(shift[4],0,shift[5])
					break
		data[Mesh.ARRAY_VERTEX] = spots
		if not paint:
			var kept := PackedInt32Array()
			var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for n in range(0,order.size(),3):
				var middle := (spots[order[n]]+spots[order[n+1]]+spots[order[n+2]])/3
				if baked.any(func(row): return under(row,middle)) and not moved(plan,middle):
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
	# The baked shed gives way to the brick shop.
	var shed: Node3D = zone.get_node("Shed9")
	shed.get_node("Mesh").hide()
	shed.get_node("Collider").set_deferred("disabled",true)
	YardDress.lay(game,plan)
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


# Whether something shifted now stands where a stack was.
static func moved(plan: Dictionary, at: Vector3) -> bool:
	return plan.yard.shifts.any(func(shift): return at.x>shift[0]+shift[4] and at.z>shift[1]+shift[5] and at.x<shift[2]+shift[4] and at.z<shift[3]+shift[5])


# Whether a point of the baked yard belongs to the container stack that stood there.
static func under(row: Array, at: Vector3) -> bool:
	var half := Vector2(1.35,3.15) if row[2] else Vector2(3.15,1.35)
	return at.y<2.6*row[3]+.15 and absf(at.x-row[0])<half.x and absf(at.z-row[1])<half.y

