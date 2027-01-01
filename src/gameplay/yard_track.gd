class_name YardTrack
extends RefCounted

# Old sidings off the main line, along `yard.tracks`: straight, half buried, with sleepers gone and rails out of true.
# For looks only; they lie flush enough to walk and drive over.
const GAUGE := .74
const RailVisuals=preload("res://private_preview/optional_rail_visuals.gd")


static func lay(root: Node3D, tracks: Array, worn: Mesh, skins = null, provider: RefCounted = null) -> void:
	var bed := SurfaceTool.new()
	var steel := SurfaceTool.new()
	var wood := SurfaceTool.new()
	for tool in [bed,steel,wood]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var authored:Array=[]
	var names:Dictionary={}
	for i in tracks.size():
		var points:Array=tracks[i]
		if RailVisuals.accepts(provider,i,points):
			# Collect the existing exact frame sequence with a disposable RNG.
			# Main RNG, original ties, plates, banks and other routes remain unchanged.
			var probe:=RandomNumberGenerator.new()
			probe.seed=dice.seed
			probe.state=dice.state
			var scratch:Array=[]
			for k in 3:
				var t:=SurfaceTool.new()
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
				scratch.append(t)
			var chain:Array=[]
			run(points,scratch[0],scratch[1],scratch[2],probe,points==tracks[0],chain)
			var candidate:=RailVisuals.siding(provider,i,chain)
			if not candidate.is_empty() and not names.has(candidate.name) and not root.has_node(NodePath(candidate.name)):
				run(points,bed,steel,wood,dice,points==tracks[0],null,true)
				names[candidate.name]=true
				authored.append(candidate)
				continue
		run(points,bed,steel,wood,dice,points==tracks[0])
	for row in [[bed,""],[steel,"Rail"],[wood,"Timber"]]:
		row[0].generate_normals()
		var part := MeshInstance3D.new()
		part.mesh = row[0].commit()
		if skins and skins.scanned:
			part.material_override = scan(skins,row[1])
		else:
			part.material_override = finish(worn,row[1]) if row[1] else PlotGround.gravel()
		part.layers |= Visuals.BOUNCED
		root.add_child(part)
	for row in authored:
		var rail:=MeshInstance3D.new()
		rail.name=row.name
		rail.mesh=row.mesh
		rail.layers |= Visuals.BOUNCED
		root.add_child(rail)


# Photographed ties and rusted steel, mapped along their length.
static func scan(skins, id: String) -> Material:
	if id.is_empty():
		return skins.soil()
	var set_id := "timber" if id=="Timber" else "cast"
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = skins.texture(set_id+"_color")
	paint.normal_enabled = true
	paint.normal_texture = skins.texture(set_id+"_normal")
	if id=="Timber":
		# Dry grey wood has no shine left in it, however low the sun gets.
		paint.roughness = .97
		paint.metallic_specular = .12
		paint.albedo_color = Color(.72,.68,.62)
	else:
		paint.roughness_texture = skins.texture(set_id+"_orm")
		paint.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	paint.vertex_color_use_as_albedo = true
	return paint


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


static func run(points: Array, bed: SurfaceTool, steel: SurfaceTool, wood: SurfaceTool, dice: RandomNumberGenerator, dead_end := false, observed: Variant = null, skip_rail := false) -> void:
	var way := Curve3D.new()
	for point in points:
		way.add_point(Vector3(point[0],0,point[1]))
	var length := way.get_baked_length()
	var last := frame(way,0)
	var kink := Vector2.ZERO
	for n in range(1,int(length)+1):
		var next := frame(way,n)
		strip(bed,last,next,[Vector2(-1.6,.004),Vector2(-1.2,.04),Vector2(1.2,.04),Vector2(1.6,.004)])
		var bend := Vector2(dice.randf_range(-.035,.035),dice.randf_range(-.03,.012))
		# A forgotten siding does not stop, it goes under the sand.
		if dead_end:
			bend.y -= .17*smoothstep(4.5,0.0,length-n)
		for side in [-GAUGE,GAUGE]:
			var from := last*Transform3D(Basis(),Vector3(kink.x,kink.y,0))
			var to := next*Transform3D(Basis(),Vector3(bend.x,bend.y,0))
			if side<0 and observed!=null:
				if observed.is_empty():observed.append(from)
				observed.append(to)
			if not skip_rail:strip(steel,from,to,[Vector2(side-.066,.045),Vector2(side-.016,.07),Vector2(side-.012,.125),Vector2(side-.036,.14),Vector2(side-.036,.172),Vector2(side+.036,.172),Vector2(side+.036,.14),Vector2(side+.012,.125),Vector2(side+.016,.07),Vector2(side+.066,.045)])
		kink = bend
		last = next
	var at := .3
	while at<length:
		var spot := frame(way,at)
		at += dice.randf_range(.56,.72)
		if dice.randf()<.13:
			continue
		spot = spot*Transform3D(Basis(Vector3.UP,dice.randf_range(-.12,.12)),Vector3(dice.randf_range(-.14,.14),dice.randf_range(.0,.045),0))
		if dead_end:
			spot.origin.y -= .12*smoothstep(5.0,0.0,length-at)
		tie(wood,spot,Vector3(dice.randf_range(2.1,2.5),.1,dice.randf_range(.20,.25)),dice)
		for side in [-GAUGE,GAUGE]:
			chair(steel,spot,side)


# The plate under the rail and the spikes that hold it down.
static func chair(tool: SurfaceTool, spot: Transform3D, side: float) -> void:
	tool.set_smooth_group(-1)
	tool.set_color(Color(.7,.62,.56))
	slab(tool,spot*Transform3D(Basis(),Vector3(side,.056,0)),Vector3(.15,.007,.085))
	for x in [-.085,.085]:
		slab(tool,spot*Transform3D(Basis(),Vector3(side+x,.072,.045*signf(x))),Vector3(.016,.014,.014))


# Four walls and a lid, half sizes; nobody sees the underside.
static func slab(tool: SurfaceTool, spot: Transform3D, half: Vector3) -> void:
	var rim := [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]
	for i in 4:
		var a: Vector3 = rim[i]*half
		var b: Vector3 = rim[(i+1)%4]*half
		var up := Vector3.UP*half.y
		for p in [a-up,b-up,b+up,a-up,b+up,a+up]:
			tool.set_uv(Vector2(p.x+p.y,p.z))
			tool.add_vertex(spot*p)
	for i in [0,1,2,0,2,3]:
		var p: Vector3 = rim[i]*half+Vector3.UP*half.y
		tool.set_uv(Vector2(p.x,p.z))
		tool.add_vertex(spot*p)


# A sawn tie with its edges knocked off, grain running the long way.
static func tie(tool: SurfaceTool, spot: Transform3D, size: Vector3, dice: RandomNumberGenerator) -> void:
	var shade := dice.randf_range(.55,1.15)
	tool.set_color(Color(shade,shade,shade))
	tool.set_smooth_group(-1)
	var x := size.x*.5
	var z := size.z*.5
	var y := size.y*.5
	var slip := dice.randf()*5.0
	var ring := [Vector2(-z,-y),Vector2(-z,y-.022),Vector2(-z+.024,y),Vector2(z-.024,y),Vector2(z,y-.022),Vector2(z,-y)]
	var along := 0.0
	for i in ring.size()-1:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[i+1]
		var wide := a.distance_to(b)
		for p in [[-x,a,0],[x,a,0],[x,b,wide],[-x,a,0],[x,b,wide],[-x,b,wide]]:
			tool.set_uv(Vector2(along+p[2],p[0]+slip)/.9)
			tool.add_vertex(spot*Vector3(p[0],p[1].y,p[1].x))
		along += wide
	for end in [-1,1]:
		for i in range(1,ring.size()-1):
			for p in ([ring[0],ring[i+1],ring[i]] if end>0 else [ring[0],ring[i],ring[i+1]]):
				tool.set_uv(Vector2(p.x,p.y+slip)/.9)
				tool.add_vertex(spot*Vector3(end*x,p.y,p.x))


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
			tool.set_color(Color.WHITE)
			tool.set_uv(Vector2(corner.x+corner.y,corner.z)*.5)
			tool.add_vertex(corner)
