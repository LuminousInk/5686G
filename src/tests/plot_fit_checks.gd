extends RefCounted

# Plots against the real yard: nothing baked, parked, stacked or walked may share the ground, and every building stays on its own.
const LOW := .15
const HIGH := 4.4


static func run(game, check: Callable) -> void:
	var plots = game.plots
	var zone: Node = game.get_parent()
	var mode: String = str(plots.plan.get("yard_layout",""))
	var complete := YardMoves.ready()
	var valid_mode := (mode=="claude_long" and complete) or (mode=="canonical_legacy" and not complete)
	check.call(valid_mode,"selected yard layout agrees with full freight source closure")
	if not valid_mode:
		return
	if mode=="canonical_legacy":
		# The stricter moved-stock fit belongs to the complete authored freight layout.
		# Source-only mode must choose the original plan and keep its original stock solid.
		var legacy = preload("res://gameplay/yard_layout_legacy.gd")
		var stock := zone.get_node_or_null("RollingStock/Collider") as CollisionShape3D
		var services := zone.get_node_or_null("Services/Collider") as CollisionShape3D
		check.call(legacy.legacy_matches(plots.plan) and not zone.has_node("Clutter"),"legacy plot fit retains the exact canonical source plan")
		check.call(stock!=null and stock.shape!=null and not stock.disabled and services!=null and services.shape!=null and not services.disabled,"legacy retained stock and services keep original solid collision")
		building_checks(plots,check)
		return
	var rows: Array = plots.plan.plots
	var open := range(rows.size()).filter(func(i): return rows[i].size!="wall")
	var beds := []
	for i in open:
		var size := PlotBuild.size_of(rows[i])
		beds.append({"index":i,"half":Vector2(size.x,size.z)*.5-Vector2.ONE*.02,"back":plots.place(i).affine_inverse(),"at":plots.place(i),"size":size})
	var found := {}
	for view: MeshInstance3D in zone.find_children("*","MeshInstance3D",true,false):
		if view.mesh and view.is_visible_in_tree() and not ours(view,game):
			standing(view,beds,zone,found)
	check.call(found.is_empty(),"no rail, car, stack or wall stands on a plot %s" % [found])

	found.clear()
	for view: MultiMeshInstance3D in zone.find_children("*","MultiMeshInstance3D",true,false):
		if view.multimesh and view.is_visible_in_tree() and not ours(view,game):
			# Plants note where they stand; without a renderer a batch forgets its own transforms.
			for foot in view.get_meta("feet",[]):
				var spot := Vector3(foot.x,.1,foot.y)
				for bed in beds:
					var p: Vector3 = bed.back*spot
					if absf(p.x)<bed.half.x and absf(p.z)<bed.half.y and p.y<HIGH:
						found[str(zone.get_path_to(view))] = bed.index
	check.call(found.is_empty(),"no brush or scatter grows through a plot %s" % [found])

	found.clear()
	var space: PhysicsDirectSpaceState3D = zone.get_world_3d().direct_space_state
	for bed in beds:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = BoxShape3D.new()
		query.shape.size = Vector3(bed.half.x*2,HIGH-LOW,bed.half.y*2)
		query.transform = bed.at*Transform3D(Basis(),Vector3(0,(HIGH+LOW)*.5,0))
		query.exclude = plots.bodies.filter(func(body): return body!=null).map(func(body): return body.get_rid())
		for hit in space.intersect_shape(query,16):
			if not hit.collider is CharacterBody3D and not hit.collider is RigidBody3D and not ours(hit.collider,game):
				found[str(zone.get_path_to(hit.collider))] = bed.index
	check.call(found.is_empty(),"nothing solid reaches into a plot %s" % [found])

	found.clear()
	for bed in beds:
		for other in beds:
			if other.index>bed.index and touch(bed,other):
				found["%d-%d" % [bed.index,other.index]] = 1
		for post in plots.plan.posts:
			var p: Vector3 = bed.back*Vector3(post[0],0,post[1])
			if absf(p.x)<bed.half.x+.5 and absf(p.z)<bed.half.y+.5:
				found["post %s" % [post]] = bed.index
	check.call(found.is_empty(),"plots keep off each other and off the guard posts %s" % [found])

	building_checks(plots,check)


static func building_checks(plots, check: Callable) -> void:
	# Every tier of every building: on its plot, closed in by blocks, under its flag's emblem, and the same each time.
	var over := []
	for spec in plots.plan.buildings:
		if spec.size=="wall":
			continue
		var size := PlotBuild.size_of(spec)
		var before := 0
		for tier in [1,2,3]:
			var made := BuildSite.plan(spec,plots.plan.factions[spec.faction],tier)
			var points := 0
			var surfaces := 0
			var marked := false
			for mesh: ArrayMesh in made.meshes.values():
				var box := mesh.get_aabb()
				if maxf(-box.position.x,box.end.x)>size.x*.5+.35 or maxf(-box.position.z,box.end.z)>size.z*.5+.35:
					over.append("%s %d reaches %s" % [spec.id,tier,box])
				surfaces += mesh.get_surface_count()
				for i in mesh.get_surface_count():
					points += mesh.surface_get_array_len(i)
					marked = marked or mesh.surface_get_material(i)==BuildSite.coat("mark",spec.faction,{})
			if points<=before or surfaces>18 or made.solids.size()<4 or not marked:
				over.append("%s %d: %d points after %d, %d surfaces, %d blocks, emblem %s" % [spec.id,tier,points,before,surfaces,made.solids.size(),marked])
			before = points
	check.call(over.is_empty(),"every building keeps to its plot, grows with its tier and carries its emblem %s" % [over])
	var spec: Dictionary = plots.catalog.repair_shop
	var first: Dictionary = BuildSite.plan(spec,plots.plan.factions.yard,3)
	BuildSite.plans.clear()
	var again: Dictionary = BuildSite.plan(spec,plots.plan.factions.yard,3)
	check.call(first.solids==again.solids and first.meshes.keys().all(func(key): return first.meshes[key].get_faces()==again.meshes[key].get_faces()),"a building comes out the same every time")


static func ours(node: Node, game) -> bool:
	while node:
		# People walk on and off; crews are meant to be there.
		if node==game.people:
			return true
		# Anybody walking about only happens to be there.
		if node==game.plots or node is CharacterBody3D:
			return true
		if node is StaticBody3D and node.has_meta("plot"):
			return true
		node = node.get_parent()
	return false


static func standing(view: MeshInstance3D, beds: Array, zone: Node, found: Dictionary) -> void:
	var box: AABB = view.global_transform*view.get_aabb()
	var near := beds.filter(func(bed): return box.intersects(bed.at*AABB(Vector3(-bed.half.x,LOW,-bed.half.y),Vector3(bed.half.x*2,HIGH-LOW,bed.half.y*2))))
	if near.is_empty():
		return
	var faces := PackedVector3Array()
	for i in view.mesh.get_surface_count():
		# Painted containers baked into the fittings are never drawn; real ones stand where cover_stacks says.
		var paint := view.mesh.surface_get_material(i)
		if view.name=="Mesh" and view.get_parent().name=="Services" and paint.resource_name in YardMoves.PAINT:
			continue
		var data := view.mesh.surface_get_arrays(i)
		var spots: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		if data[Mesh.ARRAY_INDEX]:
			for n: int in data[Mesh.ARRAY_INDEX]:
				faces.append(spots[n])
		else:
			faces.append_array(spots)
	for bed in near:
		var to_bed: Transform3D = bed.back*view.global_transform
		for n in range(0,faces.size(),3):
			var a := to_bed*faces[n]
			var b := to_bed*faces[n+1]
			var c := to_bed*faces[n+2]
			if maxf(a.y,maxf(b.y,c.y))<LOW or minf(a.y,minf(b.y,c.y))>HIGH:
				continue
			var shape := PackedVector2Array([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(c.x,c.z)])
			if crosses(shape,bed.half):
				found[str(zone.get_path_to(view))] = [bed.index,a.snappedf(.1)]
				break


# Separating axes of a triangle and a box about the origin.
static func crosses(shape: PackedVector2Array, half: Vector2) -> bool:
	var axes := [Vector2.RIGHT,Vector2.DOWN]
	for i in 3:
		axes.append((shape[(i+1)%3]-shape[i]).orthogonal())
	for axis: Vector2 in axes:
		var reach := absf(axis.x)*half.x+absf(axis.y)*half.y
		var d := [axis.dot(shape[0]),axis.dot(shape[1]),axis.dot(shape[2])]
		if d.min()>reach or d.max()<-reach:
			return false
	return true


static func touch(one: Dictionary, two: Dictionary) -> bool:
	var corners := func(bed): return [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)].map(func(k): return bed.at*Vector3(k.x*bed.half.x,0,k.z*bed.half.y))
	var a: Array = corners.call(one).map(func(p): return two.back*p).map(func(p): return Vector2(p.x,p.z))
	return crosses(PackedVector2Array([a[0],a[1],a[2]]),two.half) or crosses(PackedVector2Array([a[0],a[2],a[3]]),two.half)
