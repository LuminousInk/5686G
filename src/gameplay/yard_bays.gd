class_name YardBays
extends RefCounted

# Working floor of the train shed: concrete poured up level with the railheads, a slot left for the wheel flanges.
# The bay tracks sink until their heads are flush, so nothing that already stands on the floor has to move.
const Landscape = preload("res://private_preview/owner_landscape_resources.gd")
const DROP := .150
const FRONT := 17.3
const BACK := 31.5
const TOP := .012
# Across one track from the centre: slab, slot, rail, slab.
const INNER := .488
const OUTER := .626


static func inside(at: Vector3) -> bool:
	return at.z<-4 and Vector2(at.x,at.z).length()>15.6 and Vector2(at.x,at.z).length()<33.5


# The baked bay tracks run down into the pit over their last two metres before the doors.
static func sink(zone: Node) -> void:
	var body := zone.get_node("Sidings")
	var view: MeshInstance3D = body.get_node("Mesh")
	var set_down := ArrayMesh.new()
	for i in view.mesh.get_surface_count():
		var data: Array = view.mesh.surface_get_arrays(i)
		data[Mesh.ARRAY_VERTEX] = lowered(data[Mesh.ARRAY_VERTEX])
		set_down.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		set_down.surface_set_material(i,view.mesh.surface_get_material(i))
	set_down.lightmap_size_hint = view.mesh.lightmap_size_hint
	view.mesh = set_down
	var block := body.get_node_or_null("Collider") as CollisionShape3D
	if block and block.shape is ConcavePolygonShape3D:
		var solid := ConcavePolygonShape3D.new()
		solid.backface_collision = block.shape.backface_collision
		solid.set_faces(lowered(block.shape.get_faces()))
		block.shape = solid
	for id in ["Locomotive6","BoilerValves"]:
		zone.get_node(id+"/Mesh").position.y -= DROP


static func lowered(points: PackedVector3Array) -> PackedVector3Array:
	for i in points.size():
		if inside(points[i]):
			points[i].y -= DROP*smoothstep(15.6,FRONT,Vector2(points[i].x,points[i].z).length())
	return points


static func pour(root: Node3D, angles: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slot := SurfaceTool.new()
	slot.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(absf(angles[1]-angles[0]))*.5
	for degrees in angles:
		var a := deg_to_rad(degrees)
		# Pours of about two metres, each a hair off its neighbour.
		var steps := 7
		for n in steps:
			var near := lerpf(FRONT,BACK,float(n)/steps)+.012
			var far := lerpf(FRONT,BACK,float(n+1)/steps)-.012
			for part in [-1,0,1]:
				var tone := .86+.20*fposmod(sin(degrees*12.9+n*78.2+part*37.7)*43758.5,1.0)
				tool.set_color(Color(tone,tone,tone))
				var ends := []
				for r in [near,far]:
					if part==0:
						ends.append([-INNER,INNER])
					else:
						var edge: float = r*tan(half)-.012
						ends.append([OUTER,edge] if part>0 else [-edge,-OUTER])
				slab(tool,a,near,far,ends)
			for side in [-1,1]:
				var ends := [[side*.558-.09,side*.558+.09],[side*.558-.09,side*.558+.09]]
				flat(slot,a,lerpf(FRONT,BACK,float(n)/steps),lerpf(FRONT,BACK,float(n+1)/steps),ends,.003)
	tool.generate_normals()
	tool.generate_tangents()
	lay(root,"BayFloor",tool.commit(),concrete())
	slot.generate_normals()
	var grime := StandardMaterial3D.new()
	grime.albedo_color = Color(.12,.092,.066)
	grime.roughness = .8
	lay(root,"Flangeways",slot.commit(),grime)


static func lay(root: Node3D, title: String, mesh: Mesh, paint: Material) -> void:
	var view := MeshInstance3D.new()
	view.name = title
	view.mesh = mesh
	view.material_override = paint
	view.layers |= Visuals.BOUNCED
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(view)


static func spot(a: float, along: float, across: float, y: float) -> Vector3:
	var out := Vector3(sin(a),0,-cos(a))
	return out*along+Vector3(cos(a),0,sin(a))*across+Vector3.UP*y


static func flat(tool: SurfaceTool, a: float, near: float, far: float, ends: Array, y: float) -> void:
	var p := [spot(a,near,ends[0][0],y),spot(a,near,ends[0][1],y),spot(a,far,ends[1][1],y),spot(a,far,ends[1][0],y)]
	for i in [0,2,1,0,3,2]:
		tool.set_uv(Vector2(p[i].x,p[i].z)/3.0)
		tool.add_vertex(p[i])


# A top and four worn edges.
static func slab(tool: SurfaceTool, a: float, near: float, far: float, ends: Array) -> void:
	tool.set_smooth_group(-1)
	flat(tool,a,near,far,ends,TOP)
	var low := .001
	var trim := .014
	var top := [spot(a,near,ends[0][0],TOP),spot(a,near,ends[0][1],TOP),spot(a,far,ends[1][1],TOP),spot(a,far,ends[1][0],TOP)]
	var foot := [spot(a,near-trim,ends[0][0]-trim,low),spot(a,near-trim,ends[0][1]+trim,low),spot(a,far+trim,ends[1][1]+trim,low),spot(a,far+trim,ends[1][0]-trim,low)]
	for i in 4:
		var j := (i+1)%4
		for p in [foot[i],top[i],foot[j],top[i],top[j],foot[j]]:
			tool.set_uv(Vector2(p.x,p.z)/3.0)
			tool.add_vertex(p)


static func concrete() -> Material:
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.albedo_color = Color(.50,.46,.40)
	skin.roughness = .88
	var root := "res://archive/yardlook/concrete_"
	if Landscape.has_texture(root+"color.webp"):
		skin.albedo_texture = Landscape.load_texture(root+"color.webp")
		skin.albedo_color = Color(.70,.63,.54)
		skin.normal_enabled = true
		skin.normal_texture = Landscape.load_texture(root+"normal.webp")
	return skin
