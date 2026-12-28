class_name YardTrack
extends RefCounted

# Old sidings off the main line, along `yard.tracks`: straight, half buried, with sleepers gone and rails out of true.
# For looks only; they lie flush enough to walk and drive over.
const GAUGE := .74


static func lay(root: Node3D, tracks: Array, worn: Mesh) -> void:
	var bed := SurfaceTool.new()
	var steel := SurfaceTool.new()
	var wood := SurfaceTool.new()
	for tool in [bed,steel,wood]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	for points in tracks:
		run(points,bed,steel,wood,dice)
	for row in [[bed,""],[steel,"Rail"],[wood,"Timber"]]:
		row[0].generate_normals()
		var part := MeshInstance3D.new()
		part.mesh = row[0].commit()
		part.material_override = finish(worn,row[1]) if row[1] else PlotGround.gravel()
		part.layers |= Visuals.BOUNCED
		root.add_child(part)


# The same rust and timber as the yard's own rails, laid on from the world because these have no unwrapping.
static func finish(worn: Mesh, id: String) -> Material:
	for i in worn.get_surface_count():
		var paint := worn.surface_get_material(i)
		if paint is BaseMaterial3D and paint.resource_name==id:
			paint = paint.duplicate()
			paint.uv1_triplanar = true
			paint.uv1_world_triplanar = true
			paint.uv1_scale = Vector3.ONE*.5
			paint.vertex_color_use_as_albedo = false
			return paint
	return PlotGround.gravel()


static func run(points: Array, bed: SurfaceTool, steel: SurfaceTool, wood: SurfaceTool, dice: RandomNumberGenerator) -> void:
	var way := Curve3D.new()
	for point in points:
		way.add_point(Vector3(point[0],0,point[1]))
	var length := way.get_baked_length()
	var block := BoxMesh.new()
	var last := frame(way,0)
	var kink := Vector2.ZERO
	for n in range(1,int(length)+1):
		var next := frame(way,n)
		strip(bed,last,next,[Vector2(-1.6,.004),Vector2(-1.2,.04),Vector2(1.2,.04),Vector2(1.6,.004)])
		var bend := Vector2(dice.randf_range(-.035,.035),dice.randf_range(-.03,.012))
		for side in [-GAUGE,GAUGE]:
			var from := last*Transform3D(Basis(),Vector3(kink.x,kink.y,0))
			var to := next*Transform3D(Basis(),Vector3(bend.x,bend.y,0))
			strip(steel,from,to,[Vector2(side-.05,.03),Vector2(side-.035,.13),Vector2(side+.035,.13),Vector2(side+.05,.03)])
		kink = bend
		last = next
	var at := .3
	while at<length:
		var spot := frame(way,at)
		at += dice.randf_range(.56,.72)
		if dice.randf()<.13:
			continue
		spot = spot*Transform3D(Basis(Vector3.UP,dice.randf_range(-.12,.12)),Vector3(dice.randf_range(-.14,.14),dice.randf_range(.0,.045),0))
		wood.append_from(block,0,spot*Transform3D(Basis.from_scale(Vector3(dice.randf_range(2.1,2.5),.1,.23)),Vector3.ZERO))


static func frame(way: Curve3D, at: float) -> Transform3D:
	var here := way.sample_baked(at)
	var ahead := way.sample_baked(minf(at+.4,way.get_baked_length()))-way.sample_baked(maxf(at-.4,0))
	return Transform3D(Basis.looking_at(ahead.normalized()),here)


static func strip(tool: SurfaceTool, from: Transform3D, to: Transform3D, shape: Array) -> void:
	tool.set_smooth_group(-1)
	for n in shape.size()-1:
		var a := Vector3(shape[n].x,shape[n].y,0)
		var b := Vector3(shape[n+1].x,shape[n+1].y,0)
		for corner in [from*a,to*a,from*b,from*b,to*a,to*b]:
			tool.add_vertex(corner)
