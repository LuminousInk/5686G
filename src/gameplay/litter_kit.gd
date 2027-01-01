class_name LitterKit
extends RefCounted

# Small things people dropped, built from a handful of triangles each. A whole
# cell of them becomes one mesh with painted corners, so a cell is one draw.
var shapes := {}
var skin: StandardMaterial3D


func _init() -> void:
	shapes = {"can":lathe([[.0,.0],[.033,.0],[.033,.115],[.0,.115]],6),"bottle":lathe([[.0,.0],[.034,.0],[.034,.14],[.013,.19],[.013,.24],[.0,.24]],6),
		"brick":slab(Vector3(.2,.065,.095)),"half_brick":slab(Vector3(.105,.065,.095)),"plank":slab(Vector3(.95,.022,.1)),"splinter":slab(Vector3(.42,.016,.045)),
		"rubble":stone(),"wad":stone(),"paper":sheet(.21,.29,.03),"card":sheet(.46,.38,.06),"leaves":flakes(7,.3,.055),"glass":flakes(6,.22,.05)}
	skin = StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = .88
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED


# One mesh from rows of [shape, pose, colour].
func merge(rows: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	for row in rows:
		var form: Array = shapes[row[0]]
		points.append_array((row[1] as Transform3D)*(form[0] as PackedVector3Array))
		# Scales are nearly even, so the turned normal only needs its length back.
		var turn := Transform3D((row[1] as Transform3D).basis.orthonormalized(),Vector3.ZERO)
		normals.append_array(turn*(form[1] as PackedVector3Array))
		var paint := PackedColorArray()
		paint.resize(form[0].size())
		paint.fill(row[2])
		tints.append_array(paint)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,skin)
	return mesh


# Flat shaded triangles: [corners, normals].
static func facets(corners: PackedVector3Array) -> Array:
	var normals := PackedVector3Array()
	for i in range(0,corners.size(),3):
		var up := (corners[i+2]-corners[i]).cross(corners[i+1]-corners[i]).normalized()
		for k in 3:
			normals.append(up)
	return [corners,normals]


static func slab(size: Vector3) -> Array:
	var h := size*.5
	var corners := PackedVector3Array()
	for face in [[Vector3.RIGHT,Vector3.UP,Vector3.BACK],[Vector3.LEFT,Vector3.BACK,Vector3.UP],[Vector3.UP,Vector3.BACK,Vector3.RIGHT],
			[Vector3.BACK,Vector3.RIGHT,Vector3.UP],[Vector3.FORWARD,Vector3.UP,Vector3.RIGHT]]:
		# The underside lies on the ground and is never seen.
		var at: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		for pair in [[-1,-1],[1,1],[1,-1],[-1,-1],[-1,1],[1,1]]:
			corners.append((at+u*pair[0]+v*pair[1])*h+Vector3.UP*h.y)
	return facets(corners)


# Lies along X with its widest ring on the ground.
static func lathe(rings: Array, sides: int) -> Array:
	var corners := PackedVector3Array()
	var wide := 0.0
	for ring in rings:
		wide = maxf(wide,ring[0])
	var spot := func(ring: Array, i: int) -> Vector3:
		var turn := TAU*(i+.5)/sides
		return Vector3(ring[1]-rings[-1][1]*.5,cos(turn)*ring[0]+wide*.87,sin(turn)*ring[0])
	for k in rings.size()-1:
		for i in sides:
			var a: Vector3 = spot.call(rings[k],i)
			var b: Vector3 = spot.call(rings[k],i+1)
			var c: Vector3 = spot.call(rings[k+1],i)
			var d: Vector3 = spot.call(rings[k+1],i+1)
			if not a.is_equal_approx(b):
				corners.append_array([a,c,b])
			if not c.is_equal_approx(d):
				corners.append_array([b,c,d])
	return facets(corners)


# An uneven lump about one metre across, to be scaled down.
static func stone() -> Array:
	var tips := [Vector3(.52,.16,.07),Vector3(.11,.2,.47),Vector3(-.47,.14,.12),Vector3(-.08,.22,-.5)]
	var top := Vector3(.05,.55,-.04)
	var low := Vector3(0,-.1,0)
	var corners := PackedVector3Array()
	for i in 4:
		corners.append_array([tips[i],tips[(i+1)%4],top,tips[(i+1)%4],tips[i],low])
	return facets(corners)


# A sheet with one fold, lifting at the corners.
static func sheet(wide: float, long: float, lift: float) -> Array:
	var x := wide*.5
	var z := long*.5
	var a := Vector3(-x,lift,-z)
	var b := Vector3(x,lift*.3,-z)
	var c := Vector3(-x,.004,0)
	var d := Vector3(x,.006,.01)
	var e := Vector3(-x*.96,lift*.5,z)
	var f := Vector3(x*.98,lift*.9,z*.95)
	return facets(PackedVector3Array([a,b,c,b,d,c,c,d,e,d,f,e]))


# Loose flat bits in a ragged ring.
static func flakes(count: int, reach: float, size: float) -> Array:
	var corners := PackedVector3Array()
	for i in count:
		var turn := i*2.4
		var at := Vector3(cos(turn),0,sin(turn))*reach*sqrt((i+.5)/count)
		var way := Vector3(cos(turn*1.7),0,sin(turn*1.7))*size
		var side := way.cross(Vector3.UP)*.55
		corners.append_array([at-way+Vector3.UP*.004,at-side+Vector3.UP*.012,at+way+Vector3.UP*.005])
		corners.append_array([at-way+Vector3.UP*.004,at+way+Vector3.UP*.005,at+side+Vector3.UP*.009])
	return facets(corners)
