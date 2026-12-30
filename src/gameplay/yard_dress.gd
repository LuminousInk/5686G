class_name YardDress
extends RefCounted

# The loose layer between the plots and the train: wrecks, barriers, poles and heaps of scrap.
static func lay(game, plan: Dictionary) -> void:
	var heap := StaticBody3D.new()
	heap.name = "Clutter"
	game.get_parent().add_child.call_deferred(heap)
	YardShop.raise(heap,game,plan.yard.shed)
	# The far end of the works road needs the open country, which is not there yet.
	(func(): YardLot.raise(heap,game,plan.yard.lot)).call_deferred()
	through(heap,plan.yard.through)
	dock(heap,game,plan.factions.yard)
	# The hoist under the gantry hangs over the road, so nobody can bump into it.
	for row in plan.yard.hung:
		var gear := Visuals.mount(heap,{"mesh_path":"res://archive/%s.gltf" % row[0]})
		if gear:
			gear.position = Vector3(row[1],row[2],row[3])
			gear.rotation_degrees.y = row[4]
			for mesh in gear.find_children("*","MeshInstance3D",true,false):
				for i in mesh.mesh.get_surface_count():
					var paint: Material = mesh.mesh.surface_get_material(i).duplicate()
					if paint is BaseMaterial3D:
						paint.albedo_color = Color(.6,.47,.38)
						paint.metallic = .25
					mesh.set_surface_override_material(i,paint)
	for row in plan.yard.filler:
		var model := Visuals.mount(heap,{"mesh_path":"res://archive/%s.gltf" % row[0]})
		if not model:
			continue
		if str(row[0]).get_file().begins_with("railcar") or str(row[0]).get_file().begins_with("tanker") or str(row[0]).get_file().begins_with("flatcar"):
			car(heap,model,row)
			continue
		var bounds := AABB()
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			bounds = bounds.merge(mesh.get_aabb())
		model.position = Vector3(row[1],0,row[2])
		model.rotation_degrees.y = row[3]
		# Tyres lie where they were dropped.
		if row[0]=="yard/tyre":
			model.rotation_degrees.x = 90
			model.position.y = .085
			YardMoves.box(heap,model.position,Vector3(.5,.17,.5),row[3])
			continue
		# A fifth number tips it over, on its side.
		if row.size()>4:
			model.rotation_degrees.x = row[4]
			model.position.y = 1.2
			YardMoves.box(heap,model.position,Vector3(bounds.size.x,2.4,bounds.size.y),row[3])
			continue
		var tall: float = bounds.size.y if row[0]!="temple/power_pole" else 6.0
		var wide := bounds.size if row[0]!="temple/power_pole" else Vector3(.4,6,.4)
		YardMoves.box(heap,model.position+Vector3.UP*tall*.5,Vector3(wide.x,tall,wide.z),row[3])


# Planks and a sleeper edge over the concrete loading step.
static func dock(heap: Node3D, game, paint: Dictionary) -> void:
	var step: Node3D = game.get_parent().get_node("Step")
	var kit := BuildWorks.new(paint,"dock",1)
	for n in 12:
		kit.box("wood",(n+.5)*.25-1.5,.345,0,.235,.02,2.04)
	for z: float in [-1.03,1.03]:
		kit.box("tie",0,.02,z,3.04,.33,.08)
	for x: float in [-1.52,1.52]:
		kit.box("tie",x,.02,0,.08,.33,2.1)
	var body := Node3D.new()
	body.position = Vector3(step.position.x,0,step.position.z)
	heap.add_child(body)
	YardShop.mount(body,kit,paint)


# A long car off the rails, on its wheels or, with a fifth number, over on its side.
static func car(heap: Node3D, model: Node3D, row: Array) -> void:
	var id: String = str(row[0]).get_file()
	var high := YardMoves.stature(id)
	model.position = Vector3(row[1],-.10,row[2])
	model.rotation_degrees.y = row[3]
	YardShade.simplify(model,id)
	if row.size()>4:
		model.rotation_degrees.x = row[4]
		model.position.y = 1.12
		var out := Basis(Vector3.UP,deg_to_rad(row[3])).z
		YardMoves.box(heap,Vector3(row[1],1.2,row[2])+out*high*.5,Vector3(14.0,2.4,high),row[3])
		return
	YardMoves.box(heap,Vector3(row[1],high*.5,row[2]),Vector3(14.0,high,2.4),row[3])


# The boxcar gate: a car standing across the main line with both doors slid back, and a board ramp up to each.
# Its floor, walls and roof are solid, so people climb through it instead of around it.
static func through(heap: Node3D, row: Array) -> void:
	var spot := Transform3D(Basis(Vector3.UP,deg_to_rad(row[2])),Vector3(row[0],0,row[1]))
	var model := Visuals.mount(heap,{"mesh_path":YardSet.FREIGHT % "boxcar_gate"})
	if not model:
		return
	model.transform = spot
	var blocks := [[Vector3(0,.665,0),Vector3(5.9,1.13,2.1)],[Vector3(0,3.5,0),Vector3(6,.24,2.2)]]
	for side in [-1,1]:
		blocks.append([Vector3(side*2.9,2.3,0),Vector3(.16,2.4,2.1)])
		for end in [-1,1]:
			blocks.append([Vector3(end*1.94,2.3,side*1.05),Vector3(2.0,2.4,.2)])
	for block in blocks:
		YardMoves.box(heap,spot*block[0],block[1],row[2])
	for side in [-1,1]:
		var ramp := CollisionShape3D.new()
		var points := PackedVector3Array()
		for x in [-.85,.85]:
			points.append_array([Vector3(x,0,side*3.42),Vector3(x,1.23,side*1.05),Vector3(x,0,side*1.05)])
		ramp.shape = ConvexPolygonShape3D.new()
		ramp.shape.points = points
		ramp.transform = spot
		heap.add_child(ramp)

