extends RefCounted
var surface := SurfaceTool.new()
var plat


# The paint is a thin, non-colliding surface on the existing Terrain3D.
# Each strip ends at its neighbour's edge, including the two existing
# forecourt aprons. The narrow ridge path stays between rail and loading bays.
static func build(site: Marker3D, plan) -> void:
	var lane := new()
	lane.plat = plan
	lane.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	lane.paint([[116,14],[119,20],[119,119],[111,119],[111,23]],"786f63")
	lane.rect(65,69.5,46,7,"837767")
	lane.rect(63.5,49.5,47.5,3,"968067")
	lane.rect(63.5,52.5,3,17,"968067")
	lane.rect(63.5,69.5,1.5,7,"968067")
	lane.rect(63.5,76.5,3,14.5,"968067")
	# Discontinuous tyre marks stop at the co-op, not on the SH-130 shoulder.
	for x in [64.05,65.79]:
		for z in [54.,61.,78.,85.]:
			lane.rect(x,z,.19,4.7,"715f4b",.034)
	# Sidewalk stubs to the shift cottages and the two bunk-house doors.
	for x in [77.,90.,103.]:
		lane.rect(x-.65,67,1.3,2.5,"aa9881")
		lane.rect(x-.65,76.5,1.3,2.5,"aa9881")
	for z in [97.,111.]:
		lane.rect(108,z-.65,3,1.3,"aa9881")
	# The broken store apron meets the alley at the till. Turn around the
	# abandoned cart to reach the crossing opposite the overnight queue.
	lane.paint([[84.8,43.2],[86.3,42],[94.7,42],[95.8,44],[111,44],
		[111,46.1],[97.4,46.1],[94.6,49.5],[84.8,49.5]],"998e7a")
	for x in [88.92,90.96]:
		lane.rect(x,47.45,.085,1.68,"cab078",.034)
	for i in 6:
		lane.rect(111.55+1.26*i,44,.52,2.1,"cdb983",.031)
	lane.paint([[77.1,5.61],[77.1,-2.56],[83.1,-5.56],[83.1,-107.1],
		[53,-107.1],[53,-108.9],[84.9,-108.9],[84.9,-4.44],[78.9,-1.44],
		[78.9,5.47]],"977e5c")
	for x in [54.,74.]:
		lane.rect(x-.78,-113,1.56,4.1,"b2a08a")
	lane.publish(site)


func rect(x: float, z: float, width: float, depth: float, tone: String, lift := .019) -> void:
	paint([[x,z],[x+width,z],[x+width,z+depth],[x,z+depth]],tone,lift)


# Clip at the same grid edges and diagonal as the original receiving loop.
# The Plat sampler is shared with the house foundations and walking test.
func paint(points: Array, tone: String, lift := .019) -> void:
	var rim := PackedVector2Array()
	var bounds := Rect2(points[0][0],points[0][1],0,0)
	for pair in points:
		var p := Vector2(pair[0],pair[1])
		rim.append(p)
		bounds = bounds.expand(p)
	var first: Vector2 = ((bounds.position+plat.datum)/8.).floor()*8.-plat.datum
	for x in range(int(first.x),ceili(bounds.end.x),8):
		for z in range(int(first.y),ceili(bounds.end.y),8):
			for k in [Vector2(x+8,z),Vector2(x,z+8)]:
				var tri := PackedVector2Array([Vector2(x,z),k,Vector2(x+8,z+8)])
				for patch in Geometry2D.intersect_polygons(rim,tri):
					for i in Geometry2D.triangulate_polygon(patch):
						var p: Vector2 = patch[i]
						var at: Vector2 = p+plat.datum
						surface.set_color(Color(tone))
						surface.set_uv(at*.16)
						surface.add_vertex(Vector3(at.x,plat.ground(p)+lift,at.y))


func publish(site: Marker3D) -> void:
	surface.generate_normals()
	surface.generate_tangents()
	surface.index()
	var road := MeshInstance3D.new()
	road.name = "TaylorStreets"
	road.mesh = surface.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://rendering/materials/concrete_color.png")
	mat.normal_enabled = true
	mat.normal_scale = .32
	mat.normal_texture = preload("res://rendering/materials/concrete_normal.png")
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .88
	road.material_override = mat
	road.visibility_range_end = 190.
	road.visibility_range_end_margin = 8.
	road.transform = site.global_transform.affine_inverse()
	site.add_child(road)
