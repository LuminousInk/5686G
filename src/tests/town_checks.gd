extends RefCounted

# Temple: joined to the yard and I-35 by open road, solid, and clear of the rails and of itself.


static func outline(town, row: Dictionary, margin := 0.0) -> Array:
	var design: Dictionary = town.plan.designs[row.design]
	var wide: float = design.bays*town.plan.bay*.5+margin
	var deep: float = design.deep*town.plan.bay
	var at := Transform3D(Basis(Vector3.UP,deg_to_rad(row.turn)),Vector3(row.at[0],0,row.at[1]))
	var points := []
	for x in [-1.0,-.5,0.0,.5,1.0]:
		for z in [0.0,.25,.5,.75,1.0]:
			points.append(at*Vector3(x*wide,0,margin-z*(deep+margin*2)))
	return points


static func run(game, check: Callable) -> void:
	var town = game.town
	var tree: SceneTree = game.get_tree()
	var plan: Dictionary = town.plan
	check.call(plan.lots.size()==18 and plan.lots.all(func(row): return town.has_node(NodePath(row.id))),"Temple stands beside the yard")
	var clear := true
	var apart := true
	for row in plan.lots:
		for point in outline(town,row,-.1):
			for road in game.corridor.roads:
				clear = clear and not road.nearby(point-game.corridor.position,-2.0 if road.name!="i35" else 0.0)
			for street in plan.streets:
				clear = clear and not town.streets.band(street,street.half+street.walk-.2).has_point(Vector2(point.x,point.z))
			for other in plan.lots:
				if other==row:
					continue
				var design: Dictionary = plan.designs[other.design]
				var local: Vector3 = (point-Vector3(other.at[0],0,other.at[1])).rotated(Vector3.UP,-deg_to_rad(other.turn))
				apart = apart and not (absf(local.x)<design.bays*plan.bay*.5 and local.z<0 and local.z>-design.deep*plan.bay)
	check.call(clear,"no building stands on a street or the rails")
	check.call(apart,"no two buildings share ground")

	# Someone standing in the road finds pavement underfoot, and a straight run from the gate to I-35.
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	await tree.physics_frame
	var footing := true
	for street in plan.streets:
		if street.get("walk_only",false):
			continue
		for t in [.1,.35,.6,.9]:
			var x: float = lerpf(street.from[0],street.to[0],t)
			var z: float = lerpf(street.from[1],street.to[1],t)
			var high: float = town.streets.height(x,z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,high+1,z),Vector3(x,high-1,z)))
			footing = footing and not hit.is_empty() and absf(hit.position.y-high)<.06
	check.call(footing,"streets carry weight")
	var way := true
	for z in [32.0,38.0]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(70,1.9,z),Vector3(212,1.9,z)))
		if hit:
			print("Road blocked at ",hit.position," by ",hit.collider.name)
		way = way and hit.is_empty()
	check.call(way,"the road from the yard gate to I-35 runs clear through town")
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(150,2,51),Vector3(135,2,51)))
	check.call(not wall.is_empty() and absf(wall.position.x-142.5)<.4,"shopfronts are solid")
