extends RefCounted

# Local rectangular routes only. Build a single disjoint deck per district,
# so overlapping drives, corners and footways never double up collision.
const Plan = preload("res://world/north/suburbs/plan.gd")
const Road = preload("res://world/highway.gd")
const ASPHALT := 0
const CONCRETE := 1
const GRAVEL := 2
const LIFT := .025
const LIP := .20
var profile
var cache := {}
var samples := {}
var perimeter := {}
var centre: Vector2
var surfaces: Array[SurfaceTool] = []
var faces := PackedVector3Array()


static func rect(path: Dictionary) -> Rect2:
	var start: Vector2 = path.start
	var end: Vector2 = path.end
	var side: Vector2 = start.direction_to(end).orthogonal().abs()*path.width*.5
	var strip := Rect2(start.min(end)-side,(end-start).abs()+2.*side)
	# Close the outer corners of the return turns with a single square.
	if path.kind=="turn":
		strip.position.y -= path.width*.5
		strip.size.y += path.width
	return strip


func build(relief, district: Dictionary) -> StaticBody3D:
	profile = relief
	centre = Plan.BLOCKS[district.id].centre
	for i in 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces.append(st)
	var strips := []
	var xs := {}
	var zs := {}
	for path in district.paths:
		var area := rect(path)
		strips.append(area)
		xs[area.position.x] = true
		xs[area.end.x] = true
		zs[area.position.y] = true
		zs[area.end.y] = true
	var x := cuts(xs,profile.depot.x)
	var z := cuts(zs,profile.depot.z)
	# Roads take precedence over footways. Drive aprons stop at the walk.
	for i in range(1,x.size()):
		for j in range(1,z.size()):
			var start := Vector2(x[i-1],z[j-1])
			var finish := Vector2(x[i],z[j])
			var mid := start.lerp(finish,.5)
			for k in strips.size():
				if strips[k].has_point(mid):
					tile(start,finish,district.paths[k])
					break
	return finish_body()


# Cut at every route boundary and lattice line before triangulating.
func cuts(keys: Dictionary, offset: float) -> Array:
	var values := keys.keys()
	var step: int = profile.STEP
	var index := floori((values.min()+offset)/step)+1
	var limit: float = values.max()
	while index*step-offset<limit:
		keys[index*step-offset] = true
		index += 1
	values = keys.keys()
	values.sort()
	return values


func vertex(p: Vector2) -> Vector3:
	if not samples.has(p):
		var h := Plan.heights(profile,p,cache)
		samples[p] = Vector3(p.x-centre.x,maxf(h.x,h.y)+LIFT,p.y-centre.y)
	return samples[p]


# On a terrain saddle the higher diagonal is the same across the whole
# lattice cell. Split here, keeping the surface just above both triangles.
func tile(start: Vector2, finish: Vector2, path: Dictionary) -> void:
	var step: int = profile.STEP
	var offset := Vector2(profile.depot.x,profile.depot.z)
	var mid := start.lerp(finish,.5)
	var pivot := ((mid+offset)/step).floor()*step-offset+Vector2.ONE*(step*.5)
	var floor_y := Plan.heights(profile,pivot,cache)
	var axis := Vector2(1,-1) if floor_y.y>floor_y.x else Vector2.ONE
	var corners := [start,Vector2(finish.x,start.y),finish,Vector2(start.x,finish.y)]
	var halves := [[],[]]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i+1)%4]
		var da := axis.dot(a-pivot)
		var db := axis.dot(b-pivot)
		if da<=0:
			halves[0].append(a)
		if da>=0:
			halves[1].append(a)
		var cut := Vector2.INF
		if da*db<0:
			cut = a.lerp(b,da/(da-db))
			halves[0].append(cut)
			halves[1].append(cut)
		# Every interior edge is seen twice in opposite directions, even
		# across material changes. Only the open perimeter needs a lip.
		if not perimeter.erase(Vector4(b.x,b.y,a.x,a.y)):
			perimeter[Vector4(a.x,a.y,b.x,b.y)] = cut
	var material := ASPHALT
	if path.kind in ["walk","drive","foot"]:
		material = CONCRETE
	elif path.kind in ["alley","cut"]:
		material = GRAVEL
	var along: Vector2 = path.start.direction_to(path.end)
	var st := surfaces[material]
	for polygon in halves:
		for j in range(2,polygon.size()):
			var points := [polygon[0],polygon[j-1],polygon[j]]
			var a := vertex(points[0])
			var b := vertex(points[1])
			var c := vertex(points[2])
			var normal := (c-a).cross(b-a)
			if normal.y<=.000001:
				continue
			st.set_normal(normal.normalized())
			st.set_color(Color("514d49") if material==ASPHALT else Color.WHITE)
			for point: Vector2 in points:
				var d: Vector2 = point-path.start
				var uv := Vector2(d.dot(along.orthogonal()),d.dot(along))
				st.set_uv(uv if material==ASPHALT else (point-centre)*.23)
				var v := vertex(point)
				st.add_vertex(v)
				faces.append(v)


static func finish_material(kind: int) -> Material:
	if kind==ASPHALT:
		var lane := Road.new()
		lane.half = 3.
		var pavement := lane.road_finish()
		lane.free()
		return pavement
	var mat := StandardMaterial3D.new()
	mat.roughness = .95
	if kind==CONCRETE:
		mat.albedo_texture = preload("res://rendering/materials/concrete_color.png")
		mat.albedo_color = Color("baa78e")
	else:
		mat.albedo_texture = preload("res://rendering/materials/soil_color.png")
		mat.albedo_color = Color("c1a68e")
	return mat


# Non-colliding exposed aggregate. Follow the same split as the top, then
# continue below both terrain triangles so no daylight shows at the edge.
func finish_edges(mesh: ArrayMesh) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mesh.surface_get_material(GRAVEL))
	for edge: Vector4 in perimeter:
		var a := vertex(Vector2(edge.x,edge.y))
		var b := vertex(Vector2(edge.z,edge.w))
		var cut: Vector2 = perimeter[edge]
		if cut.is_finite():
			var mid := vertex(cut)
			lip(st,a,mid)
			lip(st,mid,b)
		else:
			lip(st,a,b)
	st.index()
	st.commit(mesh)


static func lip(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var down := Vector3.DOWN*LIP
	var normal := Vector3.UP.cross(b-a).normalized()
	st.set_normal(normal)
	for point: Vector3 in [a,a+down,b,b,a+down,b+down]:
		st.set_uv(Vector2(point.x+point.z,point.y)*.35)
		st.add_vertex(point)


func finish_body() -> StaticBody3D:
	var mesh := ArrayMesh.new()
	for i in surfaces.size():
		surfaces[i].set_material(finish_material(i))
		surfaces[i].index()
		surfaces[i].commit(mesh)
	finish_edges(mesh)
	var shell := ConcavePolygonShape3D.new()
	shell.backface_collision = true
	shell.set_faces(faces)
	var body := body_for(mesh,shell)
	body.position = Vector3(centre.x,0,centre.y)
	return body


static func body_for(mesh: ArrayMesh, shell: ConcavePolygonShape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "LocalStreets"
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.visibility_range_end = 390.
	view.visibility_range_end_margin = 35.
	body.add_child(view)
	var contact := CollisionShape3D.new()
	contact.shape = shell
	body.add_child(contact)
	return body
