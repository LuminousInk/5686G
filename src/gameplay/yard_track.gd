class_name YardTrack
extends RefCounted

# The loop the long train stands on: ballast, sleepers and rails along `yard.track`. For looks only; it lies flush enough to walk and drive over.
const GAUGE := .74


static func lay(root: Node3D, points: Array) -> void:
	var way := Curve3D.new()
	for point in points:
		way.add_point(Vector3(point[0],0,point[1]))
	var bed := SurfaceTool.new()
	var steel := SurfaceTool.new()
	var wood := SurfaceTool.new()
	for tool in [bed,steel,wood]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := way.get_baked_length()
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var block := BoxMesh.new()
	var last := frame(way,0)
	for n in range(1,int(length)+1):
		var next := frame(way,n)
		strip(bed,last,next,[Vector2(-1.75,.004),Vector2(-1.25,.05),Vector2(1.25,.05),Vector2(1.75,.004)])
		for side in [-GAUGE,GAUGE]:
			strip(steel,last,next,[Vector2(side-.05,.04),Vector2(side-.035,.135),Vector2(side+.035,.135),Vector2(side+.05,.04)])
		last = next
	var at := .3
	while at<length:
		var spot := frame(way,at)
		spot = spot*Transform3D(Basis(Vector3.UP,dice.randf_range(-.05,.05)),Vector3(dice.randf_range(-.06,.06),.045,0))
		wood.append_from(block,0,spot*Transform3D(Basis.from_scale(Vector3(2.5,.1,.23)),Vector3.ZERO))
		at += .62
	for row in [[bed,PlotGround.gravel()],[steel,PlotBuild.paint("steel",{})],[wood,PlotBuild.paint("dark",{})]]:
		row[0].generate_normals()
		var part := MeshInstance3D.new()
		part.mesh = row[0].commit()
		part.material_override = row[1]
		part.layers |= Visuals.BOUNCED
		root.add_child(part)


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
