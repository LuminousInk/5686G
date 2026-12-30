extends RefCounted

# Exact current Relief ground samples with original V2 grade/impact additions,
# bounded 8m Jolt triangle lattice only. No full Terrain3D city stream here.
const Relief = preload("res://world/relief.gd")
const V2Grade = preload("res://world/south/antone/v2/grade.gd")
const Content = preload("res://content_path.gd")
const MIN_X := -1240
const MAX_X := -1048
const MIN_Z := 7576
const MAX_Z := 7680

static func profile():
	var plan = JSON.parse_string(FileAccess.get_file_as_string(Content.file("zones/i35_corridor.json")))
	var result:=Relief.new(plan)
	# Bounded independent source profile; the ordinary dispatch remains
	# fallback in this process and no original V1/V2 PCK is mounted.
	if result.austin or result.antone:
		return null
	result.antone=true
	result.Antone=V2Grade
	result.antone_generation="flores_v2_authored_v1_exact_pages_review"
	result.urban.antone.radiant=true
	result.urban.antone.roads.append_array(V2Grade.STREETS)
	result.urban.antone.impacts.append_array(V2Grade.IMPACTS)
	for hit: Array in V2Grade.IMPACTS:
		var bin := Vector2i(floori(hit[0]/256.),floori(hit[1]/256.))
		for i in range(-1,2):
			for k in range(-1,2):
				var key := bin+Vector2i(i,k)
				if not result.blasts.has(key):
					result.blasts[key]=[]
				result.blasts[key].append(Vector3(hit[0],hit[1],hit[2]))
	result.route_nodes.clear()
	return result

static func grade(profile,x: float,z: float) -> float:
	return profile.grade(x+profile.depot.x,z+profile.depot.z)

static func build(root: Node3D,profile) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name="FloresActualReliefLattice"
	body.set_meta("source","current Relief.ground / original V2Grade.ground; 8m triangles")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for x in range(MIN_X,MAX_X,8):
		for z in range(MIN_Z,MAX_Z,8):
			var a := Vector3(x,grade(profile,x,z),z)
			var b := Vector3(x+8,grade(profile,x+8,z),z)
			var c := Vector3(x,grade(profile,x,z+8),z+8)
			var d := Vector3(x+8,grade(profile,x+8,z+8),z+8)
			for p in [a,b,c,b,d,c]:
				faces.append(p)
				surface.set_uv(Vector2(p.x,p.z)*.16)
				surface.add_vertex(p)
	surface.generate_normals()
	var mesh := surface.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_texture=load("res://rendering/materials/soil_color.png")
	paint.albedo_color=Color("e2bd8a")
	paint.roughness=1.
	mesh.surface_set_material(0,paint)
	var view := MeshInstance3D.new()
	view.mesh=mesh
	body.add_child(view)
	var shape:=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	body.add_child(collider)
	root.add_child(body)
	return body
