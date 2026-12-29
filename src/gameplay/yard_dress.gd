class_name YardDress
extends RefCounted

const FAR := 60.0

# The loose layer between the plots and the train: wrecks, barriers, poles and heaps of scrap.
static func lay(game, plan: Dictionary) -> void:
	var heap := StaticBody3D.new()
	heap.name = "Clutter"
	game.get_parent().add_child.call_deferred(heap)
	for row in plan.yard.halls:
		hall(heap,row)
	through(heap,plan.yard.through)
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
		# A fifth number tips it over, on its side.
		if row.size()>4:
			model.rotation_degrees.x = row[4]
			model.position.y = 1.2
			YardMoves.box(heap,model.position,Vector3(bounds.size.x,2.4,bounds.size.y),row[3])
			continue
		var tall: float = bounds.size.y if row[0]!="temple/power_pole" else 6.0
		var wide := bounds.size if row[0]!="temple/power_pole" else Vector3(.4,6,.4)
		YardMoves.box(heap,model.position+Vector3.UP*tall*.5,Vector3(wide.x,tall,wide.z),row[3])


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


# One of Temple's buildings, standing in the perimeter. Its front is at the given spot and faces +Z before turning.
static func hall(heap: Node3D, row: Array) -> void:
	var stock := load("res://archive/temple/temple.gltf") as PackedScene if ResourceLoader.exists("res://archive/temple/temple.gltf","PackedScene") else null
	var spot := Transform3D(Basis(Vector3.UP,deg_to_rad(row[3])),Vector3(row[1],0,row[2]))
	var size := Vector3(18.4,6.8,9.4)
	var mounted_near:=false
	if stock:
		var all := stock.instantiate()
		for part in [row[0],row[0]+"_far"]:
			var found := all.find_child(part,true,false) as MeshInstance3D
			if not found:
				continue
			var shell := MeshInstance3D.new()
			shell.mesh = found.mesh
			shell.transform = spot
			shell.layers |= Visuals.BOUNCED
			if part==row[0]:
				mounted_near=true
				size = found.mesh.get_aabb().size
				shell.visibility_range_end = FAR
			else:
				shell.visibility_range_begin = FAR
			heap.add_child(shell)
		all.free()
	if mounted_near:
		YardMoves.box(heap,spot*Vector3(0,size.y*.5,-size.z*.5),size,row[3])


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

